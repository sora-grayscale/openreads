import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/nostr/event.dart';
import 'package:openreads/core/nostr/keys.dart';
import 'package:openreads/core/nostr/prekeys.dart';

void main() {
  final start = DateTime.utc(2026, 12, 1);

  test('a key the first time, a new one each week, old ones deleted', () {
    var keys = rotatePrekeys([], start);
    expect(keys, hasLength(1));
    final first = keys.single;

    keys = rotatePrekeys(keys, start.add(const Duration(days: 3)));
    expect(keys.single.publicKey, first.publicKey);

    keys = rotatePrekeys(keys, start.add(const Duration(days: 7)));
    expect(keys, hasLength(2));
    expect(keys.last.replaced, isNull);
    expect(keys.first.replaced, isNotNull);

    // the replaced one is kept a week for cards sent to it
    keys = rotatePrekeys(keys, start.add(const Duration(days: 13)));
    expect(keys.map((e) => e.publicKey), contains(first.publicKey));
    keys = rotatePrekeys(keys, start.add(const Duration(days: 14)));
    expect(keys.map((e) => e.publicKey), isNot(contains(first.publicKey)));
  });

  test('a key made while the clock was ahead is replaced', () {
    final ahead = rotatePrekeys([], start.add(const Duration(days: 365)));
    final keys = rotatePrekeys(ahead, start);
    expect(keys, hasLength(2));
    expect(keys.last.created, start);
  });

  test('pruning deletes old keys without making new ones', () {
    var keys = rotatePrekeys([], start);
    keys = rotatePrekeys(keys, start.add(const Duration(days: 7)));
    expect(
        prunePrekeys(keys, start.add(const Duration(days: 8))), hasLength(2));
    expect(
        prunePrekeys(keys, start.add(const Duration(days: 14))), hasLength(1));
    expect(prunePrekeys(keys, start.add(const Duration(days: 60))), isEmpty);
  });

  test('a retraction is told from a prekey', () {
    final identity = generatePrivateKey();
    final retraction =
        prekeyRetraction(identityPrivateKey: identity, now: start);
    final friend = publicKeyOf(identity);
    expect(
        isPrekeyRetraction(retraction, friendKey: friend, now: start), isTrue);
    expect(validPrekey(retraction, friendKey: friend, now: start), isNull);
    final prekey = prekeyEvent(
        identityPrivateKey: identity, prekey: Prekey.generate(start));
    expect(isPrekeyRetraction(prekey, friendKey: friend, now: start), isFalse);
    expect(
        isPrekeyRetraction(retraction,
            friendKey: publicKeyOf(generatePrivateKey()), now: start),
        isFalse);
  });

  test('keys survive JSON', () {
    final key = Prekey.generate(start).replacedAt(start);
    final back = Prekey.fromJson(key.toJson())!;
    expect(back.privateKey, key.privateKey);
    expect(back.replaced, start);
  });

  group('validPrekey', () {
    final identity = generatePrivateKey();
    final friendKey = publicKeyOf(identity);
    final prekey = Prekey.generate(start);
    final event = prekeyEvent(identityPrivateKey: identity, prekey: prekey);
    final now = start.add(const Duration(days: 1));

    test('the prekey of the friend', () {
      expect(
          validPrekey(event, friendKey: friendKey, now: now), prekey.publicKey);
    });

    test('not from another key, expired, or rolled back', () {
      expect(
          validPrekey(event,
              friendKey: publicKeyOf(generatePrivateKey()), now: now),
          isNull);
      expect(
          validPrekey(event,
              friendKey: friendKey, now: start.add(const Duration(days: 31))),
          isNull);
      expect(
          validPrekey(event,
              friendKey: friendKey, now: now, newestSeen: event.createdAt + 1),
          isNull);
    });

    test('not changed', () {
      final changed = event.toJson()
        ..['tags'] = [
          ['d', prekeyTag],
          ['prekey', publicKeyOf(generatePrivateKey())],
          ['v', '1'],
          ['expiration', '${event.createdAt + 100}'],
        ];
      expect(
          validPrekey(NostrEvent.fromJson(changed)!,
              friendKey: friendKey, now: now),
          isNull);
    });
  });
}
