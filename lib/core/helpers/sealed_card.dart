import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:openreads/core/nostr/event.dart';
import 'package:openreads/core/nostr/gift_wrap.dart';
import 'package:openreads/core/nostr/hex.dart';
import 'package:openreads/core/nostr/keys.dart';
import 'package:openreads/model/reading_card.dart';

/// A reading card signed and encrypted for each friend with a key (#33):
/// the gzipped card in parts, each part a rumor (kind 1759) gift-wrapped
/// (NIP-59) to the friend. The same events go to relays later (#34).

const sealedFormat = 'openreads-ja-sealed';
const cardKind = 1759;

/// Bytes of the gzipped card in one event, so a wrap stays under 64 KB
const cardPartSize = 20000;
const maxCardParts = 53;

/// A sealed file has the parts for every friend
const maxSealedBytes = 8 * 1024 * 1024;

class SealedCardException implements Exception {
  const SealedCardException(this.reason);
  final SealedCardProblem reason;
}

enum SealedCardProblem {
  /// None of the parts are for me
  notForMe,

  /// Parts are missing or don't fit together
  broken,

  /// The card is too big to send
  tooBig,
}

/// The events of my card for the friends with these keys
List<NostrEvent> sealCard(
  ReadingCard card, {
  required String privateKey,
  required List<String> recipients,
  required DateTime now,
}) {
  // friends keep it as plain JSON, it has to be read again
  final json = card.encode();
  final gzipped = gzip.encode(json);
  if (json.length > maxCardBytes || gzipped.length > maxCardBytes) {
    throw const SealedCardException(SealedCardProblem.tooBig);
  }
  final hash = sha256.convert(gzipped).toString();
  final parts = [
    for (var start = 0; start < gzipped.length; start += cardPartSize)
      gzipped.sublist(
          start,
          start + cardPartSize < gzipped.length
              ? start + cardPartSize
              : gzipped.length),
  ];
  final pubkey = publicKeyOf(privateKey);

  return [
    for (final recipient in recipients)
      for (var i = 0; i < parts.length; i++)
        giftWrap(
          rumor: NostrEvent(
            pubkey: pubkey,
            createdAt: unixSeconds(card.updatedAt),
            kind: cardKind,
            tags: [
              ['p', recipient],
              ['v', '1'],
              ['part', '$i', '${parts.length}', hash],
            ],
            content: base64.encode(parts[i]),
          ),
          senderPrivateKey: privateKey,
          recipientPublicKey: recipient,
          now: now,
        ),
  ];
}

/// A sealed file of the events
Uint8List sealedFile(List<NostrEvent> events) {
  final bytes = utf8.encode(jsonEncode({
    'format': sealedFormat,
    'v': 1,
    'events': [for (final event in events) event.toJson()],
  }));
  if (bytes.length > maxSealedBytes) {
    throw const SealedCardException(SealedCardProblem.tooBig);
  }
  return Uint8List.fromList(bytes);
}

/// The events of a sealed file, null for another file
List<NostrEvent>? sealedEvents(List<int> bytes) {
  if (bytes.length > maxSealedBytes || bytes.isEmpty || bytes[0] != 0x7b) {
    return null;
  }
  final Object? json;
  try {
    json = jsonDecode(utf8.decode(bytes));
  } catch (_) {
    return null;
  }
  if (json is! Map || json['format'] != sealedFormat) return null;
  if (json['v'] != 1) throw CardTooNewException();
  final events = json['events'];
  if (events is! List) {
    throw const SealedCardException(SealedCardProblem.broken);
  }
  return events.map(NostrEvent.fromJson).whereType<NostrEvent>().toList();
}

/// The cards in a sealed file, the newest one of each sender, read in
/// the background as the keys take a while
List<OpenedCard> openSealedFile(List<int> bytes, String privateKey) {
  final events = sealedEvents(bytes);
  if (events == null) {
    throw const SealedCardException(SealedCardProblem.broken);
  }
  return openSealedCards(events, privateKey);
}

/// A sealed file, by the start of it
bool looksSealed(List<int> bytes) {
  const start = '{"format":"$sealedFormat"';
  if (bytes.length < start.length) return false;
  for (var i = 0; i < start.length; i++) {
    if (bytes[i] != start.codeUnitAt(i)) return false;
  }
  return true;
}

/// A card that was signed by [sender]
class OpenedCard {
  const OpenedCard({required this.sender, required this.card});

  /// The key of the friend
  final String sender;
  final ReadingCard card;
}

class _Parts {
  _Parts(this.count, this.createdAt);
  final int count;
  final int createdAt;
  final parts = <int, List<int>>{};
}

/// The newest whole card for me in the events
OpenedCard openSealedCard(List<NostrEvent> events, String privateKey) {
  final cards = openSealedCards(events, privateKey);
  cards.sort((a, b) => b.card.updatedAt.compareTo(a.card.updatedAt));
  return cards.first;
}

/// The newest whole card of each sender for me in the events
List<OpenedCard> openSealedCards(List<NostrEvent> events, String privateKey) {
  final me = publicKeyOf(privateKey);
  final cards = <String, _Parts>{};
  var forMe = 0;

  for (final wrap in events) {
    if (wrap.kind != giftWrapKind || wrap.tagValue('p') != me) continue;
    // not minutes of keys for a file made to be slow
    if (++forMe > 2 * maxCardParts) break;

    final Unwrapped opened;
    try {
      opened = unwrapGift(wrap, privateKey);
    } on GiftWrapException {
      continue;
    }
    final rumor = opened.rumor;
    final part = rumor.tag('part');
    if (rumor.kind != cardKind ||
        rumor.tagValue('p') != me ||
        rumor.tagValue('v') != '1' ||
        part == null ||
        part.length < 3 ||
        !isHex32(part[2])) {
      continue;
    }
    final index = int.tryParse(part[0]);
    final count = int.tryParse(part[1]);
    if (index == null ||
        count == null ||
        count < 1 ||
        count > maxCardParts ||
        index < 0 ||
        index >= count) {
      continue;
    }

    final List<int> bytes;
    try {
      bytes = base64.decode(rumor.content);
    } on FormatException {
      continue;
    }
    if (bytes.length > cardPartSize) continue;

    // the parts of one card have the same sender, hash, count and time
    final key = '${opened.sender}:${part[2]}:$count:${rumor.createdAt}';
    final parts = cards.putIfAbsent(key, () => _Parts(count, rumor.createdAt));
    parts.parts[index] = bytes;
  }

  if (forMe == 0) {
    throw const SealedCardException(SealedCardProblem.notForMe);
  }

  final newest = <String, OpenedCard>{};
  for (final entry in cards.entries) {
    final parts = entry.value;
    if (parts.parts.length != parts.count) continue;

    final gzipped = [
      for (var i = 0; i < parts.count; i++) ...parts.parts[i]!,
    ];
    final fields = entry.key.split(':');
    if (sha256.convert(gzipped).toString() != fields[1]) continue;

    final ReadingCard card;
    try {
      card = ReadingCard.decode(gzipped);
    } on CardTooNewException {
      rethrow;
    } catch (_) {
      continue;
    }
    // the time signed in the seal is the time of the card
    if (unixSeconds(card.updatedAt) != parts.createdAt) continue;

    final current = newest[fields[0]];
    if (current == null || card.updatedAt.isAfter(current.card.updatedAt)) {
      newest[fields[0]] = OpenedCard(sender: fields[0], card: card);
    }
  }
  if (newest.isEmpty) {
    throw const SealedCardException(SealedCardProblem.broken);
  }
  return newest.values.toList();
}
