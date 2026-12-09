import 'dart:math';
import 'dart:typed_data';

import 'package:bip340/bip340.dart' as bip340;
import 'package:openreads/core/nostr/hex.dart';
import 'package:pointycastle/ecc/api.dart';
import 'package:pointycastle/ecc/curves/secp256k1.dart';

final _curve = ECCurve_secp256k1();

/// A new secp256k1 private key in hex
String generatePrivateKey() {
  final random = Random.secure();
  while (true) {
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    final key = BigInt.parse(toHex(bytes), radix: 16);
    if (key > BigInt.zero && key < _curve.n) return toHex(bytes);
  }
}

/// The x-only public key (BIP-340) of a private key, in hex
String publicKeyOf(String privateKey) {
  final cached = _publicKeys[privateKey];
  if (cached != null) return cached;
  _checkPrivateKey(privateKey);
  if (_publicKeys.length > 64) _publicKeys.clear();
  return _publicKeys[privateKey] = bip340.getPublicKey(privateKey);
}

/// 32 random bytes in hex, e.g. the aux of a signature or a nonce
String randomHex32() {
  final random = Random.secure();
  return toHex(List<int>.generate(32, (_) => random.nextInt(256)));
}

BigInt _checkPrivateKey(String privateKey) {
  if (!isHex32(privateKey)) throw ArgumentError('not a private key');
  final key = BigInt.parse(privateKey, radix: 16);
  if (key == BigInt.zero || key >= _curve.n) {
    throw ArgumentError('private key out of range');
  }
  return key;
}

/// An x-only key of a point on the curve, half of all 32 bytes aren't
bool isValidPublicKey(Object? key) {
  if (!isHex32(key)) return false;
  try {
    return _point(key as String) != null;
  } catch (_) {
    return false;
  }
}

ECPoint? _point(String publicKey) {
  // the even point for the x-only key, the x of a product is the same
  final point = _curve.curve.decodePoint([2, ...fromHex(publicKey)]);
  return point == null || point.isInfinity ? null : point;
}

// the same keys again for each part of a card
final _publicKeys = <String, String>{};
final _shared = <String, Uint8List>{};

/// The x coordinate of the shared point, as in NIP-44 (not hashed)
Uint8List sharedX(String privateKey, String publicKey) {
  final cacheKey = '$privateKey:$publicKey';
  final cached = _shared[cacheKey];
  if (cached != null) return cached;

  final key = _checkPrivateKey(privateKey);
  if (!isHex32(publicKey)) throw ArgumentError('not a public key');
  final ECPoint? point;
  try {
    point = _point(publicKey);
  } catch (_) {
    throw ArgumentError('not a point');
  }
  if (point == null) throw ArgumentError('not a point');
  final shared = point * key;
  if (shared == null || shared.isInfinity) throw ArgumentError('no point');
  final x = shared.x!.toBigInteger()!;
  if (_shared.length > 64) _shared.clear();
  return _shared[cacheKey] = fromHex(x.toRadixString(16).padLeft(64, '0'));
}
