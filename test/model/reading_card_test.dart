import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';
import 'package:openreads/model/reading_card.dart';

const _id = '0123456789abcdef0123456789abcdef';

Map<String, dynamic> _json(List<Object?> books, {Object? v = 1}) => {
      'format': 'openreads-ja-card',
      'v': v,
      'from': {'id': _id, 'name': 'そら'},
      'updatedAt': '2026-12-09T06:00:00Z',
      'books': books,
    };

void main() {
  test('a book goes on a card and back without notes or tags', () {
    final book = Book(
      title: '鬼滅の刃 3',
      author: '吾峠呼世晴',
      isbn: '9784088807232',
      status: BookStatus.read,
      rating: 45,
      favourite: true,
      pages: 192,
      notes: 'secret',
      myReview: 'secret',
      tags: 'マンガ|||||仕事',
      readings: [
        Reading(
          startDate: DateTime(2026, 1, 1, 10),
          finishDate: DateTime(2026, 1, 3, 22),
        ),
        Reading(
          startDate: DateTime(2026, 11, 1, 10),
          finishDate: DateTime(2026, 11, 5, 22),
        ),
      ],
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

    final card = ReadingCard(
      fromId: _id,
      fromName: 'そら',
      updatedAt: DateTime.utc(2026, 12, 9),
      books: [CardBook.fromBook(book)],
    );
    final text = utf8.decode(card.encode());
    expect(text, isNot(contains('secret')));
    expect(text, isNot(contains('仕事')));

    final decoded = ReadingCard.decode(card.encode());
    expect(decoded.fromName, 'そら');
    expect(decoded.updatedAt, DateTime.utc(2026, 12, 9));
    final back = decoded.books.single;
    expect(back.title, '鬼滅の刃 3');
    expect(back.rating, 45);
    expect(back.favourite, isTrue);
    expect(back.manga, isTrue);
    expect(back.wanted, isFalse);
    expect(back.finishCount, 2);
    // the latest reading, as dates
    expect(back.startDate, DateTime(2026, 11, 1));
    expect(back.finishDate, DateTime(2026, 11, 5));
    expect(back.book.seriesInfo.volume, 3);
  });

  test('the reading not finished is the latest one', () {
    final book = Book(
      title: 'a',
      author: 'b',
      status: BookStatus.inProgress,
      readings: [
        Reading(finishDate: DateTime(2026, 5, 1)),
        Reading(startDate: DateTime(2026, 12, 1)),
      ],
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );
    final cardBook = CardBook.fromBook(book);
    expect(cardBook.startDate, DateTime(2026, 12, 1));
    expect(cardBook.finishDate, isNull);
  });

  test('a gzipped card can be read', () {
    final bytes = gzip.encode(utf8.encode(jsonEncode(_json([
      {'t': 'a', 'a': 'b', 's': 'r'},
    ]))));
    expect(ReadingCard.decode(bytes).books.single.title, 'a');
  });

  test('a small gzipped file that unpacks to a lot is not a card', () {
    final bomb = gzip.encode(List.filled(50 << 20, 0x20));
    expect(bomb.length, lessThan(maxCardBytes));
    expect(() => ReadingCard.decode(bomb), throwsA(isA<CardFormatException>()));
  });

  test('an ISBN that is not one is dropped', () {
    final card = ReadingCard.fromJson(_json([
      {'t': 'a', 's': 'r', 'i': '../?x#'},
      {'t': 'b', 's': 'r', 'i': '4-08-880723-5'},
    ]));
    expect(card.books[0].isbn, isNull);
    expect(card.books[1].isbn, '9784088807232');
  });

  test('other files are not cards', () {
    expect(() => ReadingCard.decode(utf8.encode('hello')),
        throwsA(isA<CardFormatException>()));
    expect(() => ReadingCard.decode(utf8.encode('{"format": "x"}')),
        throwsA(isA<CardFormatException>()));
    final badId = _json([])..['from'] = {'id': '../x', 'name': 'a'};
    expect(
        () => ReadingCard.fromJson(badId), throwsA(isA<CardFormatException>()));
    expect(() => ReadingCard.decode(List.filled(maxCardBytes + 1, 32)),
        throwsA(isA<CardFormatException>()));
  });

  test('a card of a newer version asks for an update', () {
    expect(() => ReadingCard.fromJson(_json([], v: 2)),
        throwsA(isA<CardTooNewException>()));
  });

  test('broken books are skipped and values are checked', () {
    final card = ReadingCard.fromJson(_json([
      'not a book',
      {'t': '', 's': 'r'},
      {'t': 'a', 's': 'x'},
      {
        't': 'x' * 1000,
        'a': 'b',
        's': 'p',
        'r': 99,
        'p': -1,
        'sv': double.infinity,
        'sd': '2026-13-01',
        'fd': '2026-01-02',
        'unknown': 1,
      },
    ]));
    final book = card.books.single;
    expect(book.title.length, 300);
    expect(book.rating, isNull);
    expect(book.pages, isNull);
    expect(book.seriesVolume, isNull);
    expect(book.startDate, isNull);
    expect(book.finishDate, DateTime(2026, 1, 2));
  });

  test('too many books are not a card', () {
    final books = List.generate(maxCardBooks + 1, (_) => {'t': 'a', 's': 'r'});
    expect(() => ReadingCard.fromJson(_json(books)),
        throwsA(isA<CardFormatException>()));
  });
}
