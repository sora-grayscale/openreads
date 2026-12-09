import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:openreads/core/nostr/hex.dart';
import 'package:openreads/core/nostr/keys.dart';
import 'package:pointycastle/api.dart' show KeyParameter, ParametersWithIV;
import 'package:pointycastle/stream/chacha7539.dart';

/// NIP-44 v2 encryption, https://github.com/nostr-protocol/nips/blob/master/44.md
/// The longest base64 payload of a plaintext of 65535 bytes
const maxNip44Payload = 87472;

/// Only plaintexts up to 65535 bytes, the longer ones of the 2026 change
/// aren't needed as cards are sent in parts.

class Nip44Exception implements Exception {
  const Nip44Exception(this.message);
  final String message;

  @override
  String toString() => 'Nip44Exception: $message';
}

const _salt = 'nip44-v2';

/// The key of two people, the same both ways
Uint8List conversationKey(String privateKey, String publicKey) {
  final shared = sharedX(privateKey, publicKey);
  return Uint8List.fromList(
    Hmac(sha256, utf8.encode(_salt)).convert(shared).bytes,
  );
}

/// The ChaCha20 key and nonce and the HMAC key of a message
class MessageKeys {
  const MessageKeys(this.chachaKey, this.chachaNonce, this.hmacKey);
  final Uint8List chachaKey;
  final Uint8List chachaNonce;
  final Uint8List hmacKey;
}

MessageKeys messageKeys(List<int> conversationKey, List<int> nonce) {
  if (conversationKey.length != 32) {
    throw const Nip44Exception('invalid conversation key');
  }
  if (nonce.length != 32) throw const Nip44Exception('invalid nonce');
  final keys = _hkdfExpand(conversationKey, nonce, 76);
  return MessageKeys(
    keys.sublist(0, 32),
    keys.sublist(32, 44),
    keys.sublist(44, 76),
  );
}

Uint8List _hkdfExpand(List<int> prk, List<int> info, int length) {
  final hmac = Hmac(sha256, prk);
  final out = BytesBuilder();
  var previous = <int>[];
  for (var i = 1; out.length < length; i++) {
    previous = hmac.convert([...previous, ...info, i]).bytes;
    out.add(previous);
  }
  return out.takeBytes().sublist(0, length);
}

int calcPaddedLength(int length) {
  if (length < 1) throw const Nip44Exception('expected positive length');
  if (length <= 32) return 32;
  final nextPower = 1 << ((length - 1).bitLength);
  final chunk = nextPower <= 256 ? 32 : nextPower ~/ 8;
  return chunk * ((length - 1) ~/ chunk + 1);
}

Uint8List _pad(String plaintext) {
  final unpadded = utf8.encode(plaintext);
  final length = unpadded.length;
  if (length < 1 || length > 65535) {
    throw const Nip44Exception('invalid plaintext length');
  }
  final padded = Uint8List(2 + calcPaddedLength(length));
  padded[0] = length >> 8;
  padded[1] = length & 0xff;
  padded.setRange(2, 2 + length, unpadded);
  return padded;
}

String _unpad(Uint8List padded) {
  if (padded.length < 2) throw const Nip44Exception('invalid padding');
  final length = (padded[0] << 8) | padded[1];
  if (length == 0 ||
      2 + length > padded.length ||
      padded.length != 2 + calcPaddedLength(length)) {
    throw const Nip44Exception('invalid padding');
  }
  // utf8.decode drops a byte order mark, the text wouldn't be the same
  if (length >= 3 &&
      padded[2] == 0xef &&
      padded[3] == 0xbb &&
      padded[4] == 0xbf) {
    throw const Nip44Exception('byte order mark');
  }
  try {
    return utf8.decode(padded.sublist(2, 2 + length));
  } on FormatException {
    throw const Nip44Exception('invalid utf-8');
  }
}

Uint8List _chacha(List<int> key, List<int> nonce, Uint8List data) {
  final engine = ChaCha7539Engine()
    ..init(
      true,
      ParametersWithIV(
        KeyParameter(Uint8List.fromList(key)),
        Uint8List.fromList(nonce),
      ),
    );
  return engine.process(data);
}

Uint8List _mac(List<int> key, List<int> nonce, List<int> ciphertext) =>
    Uint8List.fromList(
        Hmac(sha256, key).convert([...nonce, ...ciphertext]).bytes);

/// [nonce] is for tests only, a new random one is used otherwise
String nip44Encrypt(
  String plaintext,
  List<int> conversationKey, {
  List<int>? nonce,
}) {
  final usedNonce = nonce ?? fromHex(randomHex32());
  final keys = messageKeys(conversationKey, usedNonce);
  final ciphertext = _chacha(keys.chachaKey, keys.chachaNonce, _pad(plaintext));
  final mac = _mac(keys.hmacKey, usedNonce, ciphertext);
  return base64.encode([2, ...usedNonce, ...ciphertext, ...mac]);
}

String nip44Decrypt(String payload, List<int> conversationKey) {
  if (payload.isEmpty || payload[0] == '#') {
    throw const Nip44Exception('unknown version');
  }
  if (payload.length < 132 || payload.length > maxNip44Payload) {
    throw const Nip44Exception('invalid payload size');
  }
  final Uint8List data;
  try {
    data = base64.decode(payload);
  } on FormatException {
    throw const Nip44Exception('invalid base64');
  }
  // the URL-safe alphabet and other forms decode too
  if (base64.encode(data) != payload) {
    throw const Nip44Exception('invalid base64');
  }
  if (data.length < 99 || data.length > 65603) {
    throw const Nip44Exception('invalid data size');
  }
  if (data[0] != 2) throw const Nip44Exception('unknown version');

  final nonce = data.sublist(1, 33);
  final ciphertext = data.sublist(33, data.length - 32);
  final mac = data.sublist(data.length - 32);
  final keys = messageKeys(conversationKey, nonce);
  if (!_equal(_mac(keys.hmacKey, nonce, ciphertext), mac)) {
    throw const Nip44Exception('invalid MAC');
  }
  return _unpad(_chacha(keys.chachaKey, keys.chachaNonce, ciphertext));
}

// in constant time
bool _equal(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}
