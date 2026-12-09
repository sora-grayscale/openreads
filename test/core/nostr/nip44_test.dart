import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/nostr/hex.dart';
import 'package:openreads/core/nostr/keys.dart';
import 'package:openreads/core/nostr/nip44.dart';

import 'nip44_vectors.dart';

void main() {
  test('conversation keys', () {
    for (final vector in conversationKeys) {
      expect(
        toHex(conversationKey(vector['sec1']!, vector['pub2']!)),
        vector['conversation_key'],
      );
    }
  });

  test('message keys', () {
    for (final vector in messageKeyVectors) {
      final keys =
          messageKeys(fromHex(messageKeysOf), fromHex(vector['nonce']!));
      expect(toHex(keys.chachaKey), vector['chacha_key']);
      expect(toHex(keys.chachaNonce), vector['chacha_nonce']);
      expect(toHex(keys.hmacKey), vector['hmac_key']);
    }
  });

  test('padded lengths', () {
    for (final vector in paddedLengths) {
      expect(calcPaddedLength(vector[0]), vector[1]);
    }
  });

  test('encrypt and decrypt', () {
    for (final vector in encryptDecrypt) {
      final key = conversationKey(
        vector['sec1']!,
        publicKeyOf(vector['sec2']!),
      );
      expect(toHex(key), vector['conversation_key']);
      expect(
        nip44Encrypt(vector['plaintext']!, key,
            nonce: fromHex(vector['nonce']!)),
        vector['payload'],
      );
      expect(nip44Decrypt(vector['payload']!, key), vector['plaintext']);
    }
  });

  test('long messages', () {
    for (final vector in longMessages) {
      final plaintext =
          (vector['pattern'] as String) * (vector['repeat'] as int);
      expect(sha256.convert(utf8.encode(plaintext)).toString(),
          vector['plaintext_sha256']);
      final key = fromHex(vector['conversation_key'] as String);
      final payload = nip44Encrypt(plaintext, key,
          nonce: fromHex(vector['nonce'] as String));
      expect(sha256.convert(utf8.encode(payload)).toString(),
          vector['payload_sha256']);
      expect(nip44Decrypt(payload, key), plaintext);
    }
  });

  test('invalid conversation keys', () {
    for (final vector in invalidConversationKeys) {
      expect(
        () => conversationKey(vector['sec1']!, vector['pub2']!),
        throwsA(anything),
        reason: vector['note'],
      );
    }
  });

  test('invalid payloads', () {
    for (final vector in invalidDecrypt) {
      expect(
        () => nip44Decrypt(
            vector['payload']!, fromHex(vector['conversation_key']!)),
        throwsA(isA<Nip44Exception>()),
        reason: vector['note'],
      );
    }
  });

  test('the URL-safe alphabet is not taken', () {
    final key = fromHex(messageKeysOf);
    final payload = nip44Encrypt('?>?>?>?>' * 40, key);
    final changed = payload.replaceAll('+', '-').replaceAll('/', '_');
    if (changed != payload) {
      expect(() => nip44Decrypt(changed, key), throwsA(isA<Nip44Exception>()));
    }
    expect(nip44Decrypt(payload, key), '?>?>?>?>' * 40);
  });

  test('invalid lengths', () {
    final key = fromHex(messageKeysOf);
    for (final length in invalidLengths) {
      expect(() => nip44Encrypt('a' * length, key),
          throwsA(isA<Nip44Exception>()));
    }
  });
}
