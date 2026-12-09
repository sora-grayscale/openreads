import 'package:openreads/core/nostr/event.dart';
import 'package:openreads/core/nostr/hex.dart';
import 'package:openreads/core/nostr/keys.dart';

/// Keys to receive cards with (#34). A new one every week, and an old one
/// is deleted a week after it was replaced, so a stolen phone can't open
/// the cards sent before that (forward secrecy, a week at a time).

const prekeyKind = 30759;
const prekeyTag = 'openreads-ja/prekey';
const prekeyRotation = Duration(days: 7);
const prekeyLifetime = Duration(days: 30);

class Prekey {
  const Prekey({
    required this.privateKey,
    required this.publicKey,
    required this.created,
    this.replaced,
  });

  final String privateKey;
  final String publicKey;
  final DateTime created;

  /// When a newer key took its place
  final DateTime? replaced;

  factory Prekey.generate(DateTime now) {
    final key = generatePrivateKey();
    return Prekey(privateKey: key, publicKey: publicKeyOf(key), created: now);
  }

  Prekey replacedAt(DateTime time) => Prekey(
        privateKey: privateKey,
        publicKey: publicKey,
        created: created,
        replaced: time,
      );

  Map<String, dynamic> toJson() => {
        'priv': privateKey,
        'pub': publicKey,
        'created': created.toUtc().toIso8601String(),
        if (replaced != null) 'replaced': replaced!.toUtc().toIso8601String(),
      };

  static Prekey? fromJson(Object? json) {
    if (json is! Map) return null;
    final priv = json['priv'];
    final pub = json['pub'];
    final created = DateTime.tryParse('${json['created']}');
    if (!isHex32(priv) || !isHex32(pub) || created == null) return null;
    final replaced = json['replaced'];
    return Prekey(
      privateKey: priv,
      publicKey: pub,
      created: created,
      replaced: replaced is String ? DateTime.tryParse(replaced) : null,
    );
  }
}

/// The keys after a rotation: a new current key if it's a week old, and
/// without the keys replaced over a week ago or past their lifetime. The
/// current key is the last one.
List<Prekey> rotatePrekeys(List<Prekey> keys, DateTime now) {
  var result = prunePrekeys(keys, now);

  final current = result.where((e) => e.replaced == null).toList();
  final latest = current.isEmpty
      ? null
      : current.reduce((a, b) => a.created.isAfter(b.created) ? a : b);
  if (latest == null ||
      now.difference(latest.created) >= prekeyRotation ||
      // made while the clock was ahead, friends don't take it
      latest.created.isAfter(now.add(const Duration(minutes: 10)))) {
    result = [
      for (final key in result)
        key.replaced == null ? key.replacedAt(now) : key,
      Prekey.generate(now),
    ];
  }
  return result;
}

/// The keys without the ones replaced over a week ago or past their
/// lifetime, also while the exchange is off
List<Prekey> prunePrekeys(List<Prekey> keys, DateTime now) => keys
    .where((e) =>
        (e.replaced == null || now.difference(e.replaced!) < prekeyRotation) &&
        now.difference(e.created) < prekeyLifetime + const Duration(days: 3))
    .toList();

/// The event that tells friends my current prekey, signed with my identity
NostrEvent prekeyEvent({
  required String identityPrivateKey,
  required Prekey prekey,
}) {
  final created = unixSeconds(prekey.created);
  return NostrEvent.signed(
    privateKey: identityPrivateKey,
    createdAt: created,
    kind: prekeyKind,
    tags: [
      ['d', prekeyTag],
      ['prekey', prekey.publicKey],
      ['v', '1'],
      ['expiration', '${created + prekeyLifetime.inSeconds}'],
    ],
    content: '',
  );
}

/// The prekey of a friend from their event, null if it can't be used: a
/// bad signature, not their key, expired, too long, from the future, or
/// older than one seen before (rolled back by a relay)
String? validPrekey(
  NostrEvent event, {
  required String friendKey,
  required DateTime now,
  int? newestSeen,
}) {
  if (event.kind != prekeyKind ||
      event.pubkey != friendKey ||
      event.tagValue('d') != prekeyTag ||
      event.tagValue('v') != '1' ||
      !event.isValid) {
    return null;
  }
  final key = event.tagValue('prekey');
  final expiration = int.tryParse(event.tagValue('expiration') ?? '');
  final nowSeconds = unixSeconds(now);
  if (!isValidPublicKey(key) || expiration == null) return null;
  if (expiration <= nowSeconds ||
      expiration - event.createdAt > prekeyLifetime.inSeconds ||
      event.createdAt > nowSeconds + 15 * 60 ||
      (newestSeen != null && event.createdAt < newestSeen)) {
    return null;
  }
  return key;
}

/// The event that replaces my prekey when I turned the exchange off, so
/// friends stop sending cards nobody fetches
NostrEvent prekeyRetraction({
  required String identityPrivateKey,
  required DateTime now,
}) {
  final created = unixSeconds(now);
  return NostrEvent.signed(
    privateKey: identityPrivateKey,
    createdAt: created,
    kind: prekeyKind,
    tags: [
      ['d', prekeyTag],
      ['v', '1'],
      ['expiration', '${created + prekeyLifetime.inSeconds}'],
    ],
    content: '',
  );
}

/// Whether the event of a friend says they turned the exchange off
bool isPrekeyRetraction(
  NostrEvent event, {
  required String friendKey,
  required DateTime now,
}) =>
    event.kind == prekeyKind &&
    event.pubkey == friendKey &&
    event.tagValue('d') == prekeyTag &&
    event.tagValue('v') == '1' &&
    event.tag('prekey') == null &&
    event.createdAt <= unixSeconds(now) + 15 * 60 &&
    event.isValid;
