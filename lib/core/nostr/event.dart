import 'dart:convert';

import 'package:bip340/bip340.dart' as bip340;
import 'package:crypto/crypto.dart';
import 'package:openreads/core/nostr/hex.dart';
import 'package:openreads/core/nostr/keys.dart';

/// A Nostr event (NIP-01). A rumor (NIP-59) has no signature.
class NostrEvent {
  NostrEvent({
    required this.pubkey,
    required this.createdAt,
    required this.kind,
    required this.tags,
    required this.content,
    String? id,
    this.sig,
  }) : id = id ?? _computeId(pubkey, createdAt, kind, tags, content);

  final String pubkey;

  /// Seconds since 1970
  final int createdAt;
  final int kind;
  final List<List<String>> tags;
  final String content;
  final String id;
  final String? sig;

  static String _computeId(
    String pubkey,
    int createdAt,
    int kind,
    List<List<String>> tags,
    String content,
  ) {
    final serialized = jsonEncode([0, pubkey, createdAt, kind, tags, content]);
    return sha256.convert(utf8.encode(serialized)).toString();
  }

  /// An event signed with the private key
  factory NostrEvent.signed({
    required String privateKey,
    required int createdAt,
    required int kind,
    required List<List<String>> tags,
    required String content,
  }) {
    final unsigned = NostrEvent(
      pubkey: publicKeyOf(privateKey),
      createdAt: createdAt,
      kind: kind,
      tags: tags,
      content: content,
    );
    return NostrEvent(
      pubkey: unsigned.pubkey,
      createdAt: createdAt,
      kind: kind,
      tags: tags,
      content: content,
      id: unsigned.id,
      sig: bip340.sign(privateKey, unsigned.id, randomHex32()),
    );
  }

  /// The id is the hash of the event, e.g. for a rumor without signature
  bool get hasValidId =>
      id == _computeId(pubkey, createdAt, kind, tags, content);

  /// The id is of the content and the signature is of the pubkey
  bool get isValid {
    if (!hasValidId) return false;
    final sig = this.sig;
    if (!isHex64(sig)) return false;
    try {
      return bip340.verify(pubkey, id, sig!);
    } catch (_) {
      return false;
    }
  }

  /// The first value of the first tag with the name, null for none
  String? tagValue(String name) {
    final values = tag(name);
    return values != null && values.isNotEmpty ? values.first : null;
  }

  /// The values of the first tag with the name, without the name
  List<String>? tag(String name) {
    for (final tag in tags) {
      if (tag.isNotEmpty && tag.first == name) return tag.sublist(1);
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'pubkey': pubkey,
        'created_at': createdAt,
        'kind': kind,
        'tags': tags,
        'content': content,
        if (sig != null) 'sig': sig,
      };

  /// null for anything that isn't an event, the signature isn't checked
  static NostrEvent? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final pubkey = json['pubkey'];
    final createdAt = json['created_at'];
    final kind = json['kind'];
    final tags = json['tags'];
    final content = json['content'];
    final sig = json['sig'];
    if (!isHex32(id) ||
        !isHex32(pubkey) ||
        createdAt is! int ||
        createdAt < 0 ||
        // seconds in 32 bits, more would overflow as milliseconds
        createdAt > 0xFFFFFFFF ||
        kind is! int ||
        kind < 0 ||
        kind > 65535 ||
        tags is! List ||
        content is! String ||
        (sig != null && !isHex64(sig))) {
      return null;
    }
    final parsedTags = <List<String>>[];
    for (final tag in tags) {
      if (tag is! List || tag.any((e) => e is! String)) return null;
      parsedTags.add(tag.cast<String>().toList());
    }
    final event = NostrEvent(
      pubkey: pubkey,
      createdAt: createdAt,
      kind: kind,
      tags: parsedTags,
      content: content,
      id: id,
      sig: sig,
    );
    return event;
  }
}

int unixSeconds(DateTime time) => time.millisecondsSinceEpoch ~/ 1000;
