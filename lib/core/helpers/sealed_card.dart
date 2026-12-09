import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:openreads/core/nostr/event.dart';
import 'package:openreads/core/nostr/gift_wrap.dart';
import 'package:openreads/core/nostr/hex.dart';
import 'package:openreads/core/nostr/nip44.dart';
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

/// A friend to seal a card for: their identity in the card, and the key
/// it's wrapped to, the same in a file, their prekey on a relay (#34)
class SealRecipient {
  const SealRecipient(this.identityKey, [String? wrapKey])
      : wrapKey = wrapKey ?? identityKey;
  final String identityKey;
  final String wrapKey;
}

/// The events of my card for the friends with these keys
List<NostrEvent> sealCard(
  ReadingCard card, {
  required String privateKey,
  required List<String> recipients,
  required DateTime now,
}) =>
    sealCardFor(
      card,
      privateKey: privateKey,
      recipients: [for (final key in recipients) SealRecipient(key)],
      now: now,
    );

/// The events of my card for the friends, with an expiration on relays
List<NostrEvent> sealCardFor(
  ReadingCard card, {
  required String privateKey,
  required List<SealRecipient> recipients,
  required DateTime now,
  DateTime? expiration,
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
              ['p', recipient.identityKey],
              ['v', '1'],
              ['part', '$i', '${parts.length}', hash],
            ],
            content: base64.encode(parts[i]),
          ),
          senderPrivateKey: privateKey,
          recipientPublicKey: recipient.wrapKey,
          now: now,
          extraTags: [
            if (expiration != null)
              ['expiration', '${unixSeconds(expiration)}'],
          ],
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
  final wraps = <String>[];
}

/// The newest whole card for me in the events
OpenedCard openSealedCard(List<NostrEvent> events, String privateKey) {
  final cards = openSealedCards(events, privateKey);
  cards.sort((a, b) => b.card.updatedAt.compareTo(a.card.updatedAt));
  return cards.first;
}

/// The newest whole card of each sender for me in the events
List<OpenedCard> openSealedCards(List<NostrEvent> events, String privateKey) {
  final collected = collectSealedCards(
    events,
    identityPrivateKey: privateKey,
    maxWraps: 2 * maxCardParts,
  );
  if (collected.forMe == 0) {
    throw const SealedCardException(SealedCardProblem.notForMe);
  }
  if (collected.cards.isEmpty) {
    if (collected.tooNew.isNotEmpty) throw CardTooNewException();
    throw const SealedCardException(SealedCardProblem.broken);
  }
  return collected.cards;
}

/// What was found in the events, without throwing, e.g. for many friends
/// on a relay where one card can't be read
class CollectedCards {
  const CollectedCards(this.cards, this.tooNew, this.forMe,
      [this.done = const {}]);

  /// The newest whole card of each sender
  final List<OpenedCard> cards;

  /// Senders with a card for a newer version of the app
  final Set<String> tooNew;

  /// Wraps for me
  final int forMe;

  /// Ids of the wraps that needn't be opened again: not a part of a card
  /// of a friend, or of a card that was whole. Parts of a card that isn't
  /// whole yet and cards for a newer app are opened again.
  final Set<String> done;
}

/// The cards in the events wrapped to one of [wrapKeys] (by public key,
/// my identity key by default) for my identity. Only [maxWraps] are
/// opened, in the order of [events].
CollectedCards collectSealedCards(
  List<NostrEvent> events, {
  required String identityPrivateKey,
  Map<String, String>? wrapKeys,
  Set<String>? allowedSenders,
  int maxWraps = 10000,
}) {
  final me = publicKeyOf(identityPrivateKey);
  final keys = wrapKeys ?? {me: identityPrivateKey};
  final cards = <String, _Parts>{};
  final done = <String>{};
  var forMe = 0;

  for (final wrap in events) {
    final wrapKey = keys[wrap.tagValue('p')];
    if (wrap.kind != giftWrapKind || wrapKey == null) continue;
    // not minutes of keys for events made to be slow
    if (++forMe > maxWraps) break;
    // the ones not kept for later are done
    done.add(wrap.id);
    if (wrap.content.length > maxNip44Payload) continue;

    final Unwrapped opened;
    try {
      opened = unwrapGift(wrap, wrapKey);
    } on GiftWrapException {
      continue;
    }
    if (allowedSenders != null && !allowedSenders.contains(opened.sender)) {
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
    parts.wraps.add(wrap.id);
    done.remove(wrap.id);
  }

  final newest = <String, OpenedCard>{};
  final tooNew = <String>{};
  for (final entry in cards.entries) {
    final parts = entry.value;
    if (parts.parts.length != parts.count) continue;
    done.addAll(parts.wraps);

    final gzipped = [
      for (var i = 0; i < parts.count; i++) ...parts.parts[i]!,
    ];
    final fields = entry.key.split(':');
    if (sha256.convert(gzipped).toString() != fields[1]) continue;

    final ReadingCard card;
    try {
      card = ReadingCard.decode(gzipped);
    } on CardTooNewException {
      tooNew.add(fields[0]);
      // read again after an update of the app
      done.removeAll(parts.wraps);
      continue;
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
  return CollectedCards(newest.values.toList(), tooNew, forMe, done);
}
