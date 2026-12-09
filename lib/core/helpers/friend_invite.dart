import 'dart:convert';

import 'package:openreads/core/nostr/keys.dart';

/// What my QR code tells a friend: the id on my cards, my key and my
/// name (#33)
class FriendInvite {
  const FriendInvite({
    required this.cardId,
    required this.publicKey,
    required this.name,
  });

  static const _type = 'openreads-ja-friend';

  final String cardId;
  final String publicKey;
  final String name;

  String encode() => jsonEncode({
        't': _type,
        'v': 1,
        'id': cardId,
        'pk': publicKey,
        'n': name,
      });

  /// null for another QR code
  static FriendInvite? parse(String text) {
    if (text.length > 1000) return null;
    final Object? json;
    try {
      json = jsonDecode(text);
    } catch (_) {
      return null;
    }
    if (json is! Map || json['t'] != _type || json['v'] != 1) return null;

    final id = json['id'];
    final key = json['pk'];
    final name = json['n'];
    if (id is! String ||
        !RegExp(r'^[0-9a-f]{32}$').hasMatch(id) ||
        !isValidPublicKey(key) ||
        name is! String) {
      return null;
    }
    final trimmed = name.trim();
    return FriendInvite(
      cardId: id,
      publicKey: key as String,
      name: trimmed.isEmpty
          ? '?'
          : trimmed.length > 50
              ? trimmed.substring(0, 50)
              : trimmed,
    );
  }
}
