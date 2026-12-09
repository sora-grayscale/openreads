import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/nostr/event.dart';
import 'package:openreads/core/nostr/gift_wrap.dart';
import 'package:openreads/core/nostr/keys.dart';
import 'package:openreads/core/nostr/nip44.dart';

void main() {
  final alice = generatePrivateKey();
  final bob = generatePrivateKey();
  final eve = generatePrivateKey();
  final now = DateTime.utc(2026, 12, 9);

  NostrEvent rumor(String sender, {String content = '本のカード'}) => NostrEvent(
        pubkey: publicKeyOf(sender),
        createdAt: unixSeconds(now),
        kind: 1759,
        tags: [
          ['p', publicKeyOf(bob)],
        ],
        content: content,
      );

  test('a signed event is valid, a changed one is not', () {
    final event = NostrEvent.signed(
      privateKey: alice,
      createdAt: 1,
      kind: 1,
      tags: const [],
      content: 'こんにちは\n"quoted"',
    );
    expect(event.isValid, isTrue);
    expect(NostrEvent.fromJson(event.toJson())!.isValid, isTrue);

    final changed = event.toJson()..['content'] = 'x';
    expect(NostrEvent.fromJson(changed)!.isValid, isFalse);
  });

  test('the recipient opens the gift and knows the sender', () {
    final wrap = giftWrap(
      rumor: rumor(alice),
      senderPrivateKey: alice,
      recipientPublicKey: publicKeyOf(bob),
      now: now,
    );
    expect(wrap.kind, giftWrapKind);
    expect(wrap.pubkey, isNot(publicKeyOf(alice)));
    expect(wrap.createdAt, lessThanOrEqualTo(unixSeconds(now)));

    final opened = unwrapGift(NostrEvent.fromJson(wrap.toJson())!, bob);
    expect(opened.sender, publicKeyOf(alice));
    expect(opened.rumor.content, '本のカード');
  });

  test('someone else can\'t open it', () {
    final wrap = giftWrap(
      rumor: rumor(alice),
      senderPrivateKey: alice,
      recipientPublicKey: publicKeyOf(bob),
      now: now,
    );
    expect(() => unwrapGift(wrap, eve), throwsA(isA<GiftWrapException>()));
  });

  test('a wrap with a bare p tag is refused, not a crash', () {
    final wrap = NostrEvent.signed(
      privateKey: generatePrivateKey(),
      createdAt: 1,
      kind: giftWrapKind,
      tags: [
        ['p'],
      ],
      content: 'x',
    );
    expect(() => unwrapGift(wrap, bob), throwsA(isA<GiftWrapException>()));
  });

  test('a time too far is not an event', () {
    final event = NostrEvent.signed(
      privateKey: alice,
      createdAt: 1,
      kind: 1,
      tags: const [],
      content: '',
    ).toJson()
      ..['created_at'] = 1 << 40;
    expect(NostrEvent.fromJson(event), isNull);
  });

  test('a key that is not a point can\'t get a gift', () {
    expect(
      () => giftWrap(
        rumor: rumor(alice),
        senderPrivateKey: alice,
        recipientPublicKey: '0' * 64,
        now: now,
      ),
      throwsA(isA<GiftWrapException>()),
    );
  });

  test('a rumor of another key can\'t be sealed', () {
    expect(
      () => giftWrap(
        rumor: rumor(eve),
        senderPrivateKey: alice,
        recipientPublicKey: publicKeyOf(bob),
        now: now,
      ),
      throwsA(isA<GiftWrapException>()),
    );
  });

  test('a seal with a rumor of another key is refused', () {
    // eve seals a rumor that says it's from alice
    final fake = rumor(alice).toJson();
    final seal = NostrEvent.signed(
      privateKey: eve,
      createdAt: 1,
      kind: sealKind,
      tags: const [],
      content: nip44Encrypt(
          jsonEncode(fake), conversationKey(eve, publicKeyOf(bob))),
    );
    final wrapKey = generatePrivateKey();
    final wrap = NostrEvent.signed(
      privateKey: wrapKey,
      createdAt: 1,
      kind: giftWrapKind,
      tags: [
        ['p', publicKeyOf(bob)],
      ],
      content: nip44Encrypt(jsonEncode(seal.toJson()),
          conversationKey(wrapKey, publicKeyOf(bob))),
    );
    expect(() => unwrapGift(wrap, bob), throwsA(isA<GiftWrapException>()));
  });
}
