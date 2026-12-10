import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:openreads/core/nostr/prekeys.dart';
import 'package:openreads/logic/ja/card_sync_engine.dart';

/// The private prekeys in secure storage, like my identity: on this phone
/// only, never in backups (#34)
class SecurePrekeyStore implements PrekeyStore {
  static const _storageKey = 'ja_prekeys';
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
    // on this iPhone only: not in iCloud backups or on a new iPhone
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  @override
  Future<List<Prekey>> load() async {
    final saved = await _storage.read(key: _storageKey);
    if (saved == null) return [];
    final json = jsonDecode(saved);
    if (json is! List) throw const FormatException('not prekeys');
    return json.map(Prekey.fromJson).whereType<Prekey>().toList();
  }

  @override
  Future<void> save(List<Prekey> keys) =>
      _storage.write(key: _storageKey, value: jsonEncode(keys));
}
