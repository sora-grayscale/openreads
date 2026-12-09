import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/sealed_card.dart';
import 'package:openreads/core/nostr/event.dart';
import 'package:openreads/core/nostr/keys.dart';
import 'package:openreads/model/reading_card.dart';

void main() {
  final alice = generatePrivateKey();
  final bob = generatePrivateKey();
  final carol = generatePrivateKey();
  final eve = generatePrivateKey();
  final now = DateTime.utc(2026, 12, 9, 12);

  ReadingCard card({int books = 1, DateTime? updated}) => ReadingCard(
        fromId: '0123456789abcdef0123456789abcdef',
        fromName: 'アリス',
        updatedAt: updated ?? DateTime.utc(2026, 12, 9, 11, 0, 0, 123),
        books: [
          for (var i = 0; i < books; i++)
            CardBook(
              title: '本 $i ${'x' * (i % 50)}',
              author: '著者 ${i * 7919}',
              status: BookStatus.read,
            ),
        ],
      );

  List<NostrEvent> roundTrip(List<NostrEvent> events) =>
      sealedEvents(sealedFile(events))!;

  test('each friend opens their copy and knows it is from me', () {
    final events = sealCard(
      card(),
      privateKey: alice,
      recipients: [publicKeyOf(bob), publicKeyOf(carol)],
      now: now,
    );
    final file = roundTrip(events);

    for (final friend in [bob, carol]) {
      final opened = openSealedCard(file, friend);
      expect(opened.sender, publicKeyOf(alice));
      expect(opened.card.fromName, 'アリス');
      expect(opened.card.books.single.title, startsWith('本 0'));
    }
    expect(
      () => openSealedCard(file, eve),
      throwsA(isA<SealedCardException>()
          .having((e) => e.reason, 'reason', SealedCardProblem.notForMe)),
    );
  });

  test('a big card goes in parts, and a missing part breaks it', () {
    // books that don't compress well
    final random = Random(1);
    final big = ReadingCard(
      fromId: '0123456789abcdef0123456789abcdef',
      fromName: 'アリス',
      updatedAt: DateTime.utc(2026, 12, 9),
      books: [
        for (var i = 0; i < 1500; i++)
          CardBook(
            title: base64.encode(List.generate(30, (_) => random.nextInt(256))),
            author: 'a',
            status: BookStatus.read,
          ),
      ],
    );
    final events = sealCard(
      big,
      privateKey: alice,
      recipients: [publicKeyOf(bob)],
      now: now,
    );
    expect(events.length, greaterThan(1));
    for (final event in events) {
      expect(utf8.encode(jsonEncode(event.toJson())).length, lessThan(65536));
    }
    expect(openSealedCard(events, bob).card.books, hasLength(1500));
    expect(
      () => openSealedCard(events.sublist(1), bob),
      throwsA(isA<SealedCardException>()
          .having((e) => e.reason, 'reason', SealedCardProblem.broken)),
    );
  });

  test('parts of a card that is not whole are opened again later', () {
    final random = Random(2);
    final big = ReadingCard(
      fromId: '0123456789abcdef0123456789abcdef',
      fromName: 'アリス',
      updatedAt: DateTime.utc(2026, 12, 9),
      books: [
        for (var i = 0; i < 1500; i++)
          CardBook(
            title: base64.encode(List.generate(30, (_) => random.nextInt(256))),
            author: 'a',
            status: BookStatus.read,
          ),
      ],
    );
    final events = sealCard(
      big,
      privateKey: alice,
      recipients: [publicKeyOf(bob)],
      now: now,
    );
    final stranger = sealCard(
      card(),
      privateKey: eve,
      recipients: [publicKeyOf(bob)],
      now: now,
    );
    final partial = collectSealedCards(
      [...events.sublist(1), ...stranger],
      identityPrivateKey: bob,
      allowedSenders: {publicKeyOf(alice)},
    );
    expect(partial.cards, isEmpty);
    // the stranger's is done, the parts wait for the missing one
    expect(partial.done, stranger.map((e) => e.id).toSet());

    final whole = collectSealedCards(
      events,
      identityPrivateKey: bob,
      allowedSenders: {publicKeyOf(alice)},
    );
    expect(whole.cards, hasLength(1));
    expect(whole.done, events.map((e) => e.id).toSet());
  });

  test('a sealed file is opened by its bytes', () {
    final bytes = sealedFile(sealCard(
      card(),
      privateKey: alice,
      recipients: [publicKeyOf(bob)],
      now: now,
    ));
    expect(looksSealed(bytes), isTrue);
    expect(looksSealed(card().encode()), isFalse);
    final opened = openSealedFile(bytes, bob);
    expect(opened.single.sender, publicKeyOf(alice));
  });

  test('other files are not sealed', () {
    expect(
        sealedEvents(utf8.encode('{"format": "openreads-ja-card"}')), isNull);
    expect(sealedEvents(utf8.encode('hello')), isNull);
  });
}
