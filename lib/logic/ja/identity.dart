import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:openreads/core/nostr/hex.dart';
import 'package:openreads/core/nostr/keys.dart';

/// My key for the reading cards sent to friends (#33), made on this phone
/// and never in backups. After a new install friends add me again.
class Identity {
  Identity._(this.privateKey) : publicKey = publicKeyOf(privateKey);

  static const _storageKey = 'ja_identity_private_key';
  static Future<Identity>? _loading;

  final String privateKey;
  final String publicKey;

  static Future<Identity> load() => _loading ??= _load().catchError(
        (Object error) {
          // tried again next time
          _loading = null;
          throw error;
        },
      );

  static Future<Identity> _load() async {
    // not wiped on an error, friends would have to add me again
    const storage = FlutterSecureStorage(
      aOptions: AndroidOptions(resetOnError: false),
      // on this iPhone only: not in iCloud backups or on a new iPhone
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    );
    // an error is thrown, a new key is made only if there is none
    final saved = await storage.read(key: _storageKey);
    if (saved != null) {
      if (!isHex32(saved)) throw const FormatException('not a key');
      return Identity._(saved);
    }
    final privateKey = generatePrivateKey();
    await storage.write(key: _storageKey, value: privateKey);
    return Identity._(privateKey);
  }
}
