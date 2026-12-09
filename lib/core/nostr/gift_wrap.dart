import 'dart:convert';
import 'dart:math';

import 'package:openreads/core/nostr/event.dart';
import 'package:openreads/core/nostr/keys.dart';
import 'package:openreads/core/nostr/nip44.dart';

/// NIP-59 gift wrap: a rumor sealed (kind 13) by the sender and wrapped
/// (kind 1059) with a key used once, so only the recipient can read it
/// and only they know who sent it

const sealKind = 13;
const giftWrapKind = 1059;

class GiftWrapException implements Exception {
  const GiftWrapException(this.message);
  final String message;

  @override
  String toString() => 'GiftWrapException: $message';
}

// up to two days back, so the time doesn't tell when it was sent
int _tweakedTime(DateTime now) =>
    unixSeconds(now) - Random.secure().nextInt(2 * 24 * 60 * 60);

/// The rumor wrapped for the recipient, sealed with the sender's key
NostrEvent giftWrap({
  required NostrEvent rumor,
  required String senderPrivateKey,
  required String recipientPublicKey,
  required DateTime now,
  List<List<String>> extraTags = const [],
}) {
  if (rumor.pubkey != publicKeyOf(senderPrivateKey) || !rumor.hasValidId) {
    throw const GiftWrapException('the rumor is of another key');
  }
  if (!isValidPublicKey(recipientPublicKey)) {
    throw const GiftWrapException('not a key');
  }
  try {
    return _giftWrap(
        rumor, senderPrivateKey, recipientPublicKey, now, extraTags);
  } on Nip44Exception {
    // a rumor too long
    throw const GiftWrapException('too long');
  }
}

NostrEvent _giftWrap(
  NostrEvent rumor,
  String senderPrivateKey,
  String recipientPublicKey,
  DateTime now,
  List<List<String>> extraTags,
) {
  final rumorJson = rumor.toJson()..remove('sig');
  final seal = NostrEvent.signed(
    privateKey: senderPrivateKey,
    createdAt: _tweakedTime(now),
    kind: sealKind,
    tags: const [],
    content: nip44Encrypt(
      jsonEncode(rumorJson),
      conversationKey(senderPrivateKey, recipientPublicKey),
    ),
  );

  final wrapKey = generatePrivateKey();
  return NostrEvent.signed(
    privateKey: wrapKey,
    createdAt: _tweakedTime(now),
    kind: giftWrapKind,
    tags: [
      ['p', recipientPublicKey],
      ...extraTags,
    ],
    content: nip44Encrypt(
      jsonEncode(seal.toJson()),
      conversationKey(wrapKey, recipientPublicKey),
    ),
  );
}

/// The rumor and the key of who sealed it, after checking the signatures
class Unwrapped {
  const Unwrapped({required this.sender, required this.rumor});

  /// The key that signed the seal, the same as the pubkey of the rumor
  final String sender;
  final NostrEvent rumor;
}

Unwrapped unwrapGift(NostrEvent wrap, String recipientPrivateKey) {
  // the cheap checks before the signature
  final recipient = publicKeyOf(recipientPrivateKey);
  if (wrap.kind != giftWrapKind) {
    throw const GiftWrapException('not a gift wrap');
  }
  if (wrap.tagValue('p') != recipient) {
    throw const GiftWrapException('for someone else');
  }
  if (!wrap.isValid) throw const GiftWrapException('not a valid gift wrap');

  final NostrEvent? seal;
  try {
    seal = NostrEvent.fromJson(jsonDecode(nip44Decrypt(
      wrap.content,
      conversationKey(recipientPrivateKey, wrap.pubkey),
    )));
  } catch (_) {
    throw const GiftWrapException('the wrap can\'t be opened');
  }
  // a seal has no tags, they would be seen by anyone with the wrap
  if (seal == null ||
      seal.kind != sealKind ||
      seal.tags.isNotEmpty ||
      !seal.isValid) {
    throw const GiftWrapException('not a valid seal');
  }

  final Object? rumorJson;
  try {
    rumorJson = jsonDecode(nip44Decrypt(
      seal.content,
      conversationKey(recipientPrivateKey, seal.pubkey),
    ));
  } catch (_) {
    throw const GiftWrapException('the seal can\'t be opened');
  }
  final rumor = NostrEvent.fromJson(rumorJson);
  // a rumor isn't signed, it can't be shown to others as proof
  if (rumor == null ||
      rumor.sig != null ||
      rumor.pubkey != seal.pubkey ||
      !rumor.hasValidId) {
    throw const GiftWrapException('not a valid rumor');
  }
  return Unwrapped(sender: seal.pubkey, rumor: rumor);
}
