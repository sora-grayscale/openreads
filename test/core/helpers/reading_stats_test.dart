import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/reading_stats.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/reading.dart';

Book _book(
  String title, {
  String author = '著者',
  String? publisher,
  String? tags,
  List<DateTime> finished = const [],
}) =>
    Book(
      title: title,
      author: author,
      publisher: publisher,
      tags: tags,
      status: BookStatus.read,
      readings: [for (final date in finished) Reading(finishDate: date)],
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

void main() {
  final books = [
    _book('a', author: '尾田栄一郎', finished: [DateTime(2025, 3, 1)]),
    _book('b', author: '尾田栄一郎', finished: [
      DateTime(2025, 3, 5),
      DateTime(2026, 3, 1),
    ]),
    _book('c', author: 'ＡＢＣ', tags: 'マンガ|||||好き', finished: [
      DateTime(2026, 4, 1),
    ]),
    _book('d', author: 'abc', publisher: '集英社'),
  ];

  test('booksFinishedIn', () {
    String titles(List<Book> books) => books.map((e) => e.title).join();

    expect(titles(booksFinishedIn(books)), 'abcd');
    expect(titles(booksFinishedIn(books, year: 2025)), 'ab');
    expect(titles(booksFinishedIn(books, year: 2026, month: 3)), 'b');
    // March of any year, each book once
    expect(titles(booksFinishedIn(books, month: 3)), 'ab');
  });

  test('topCounts', () {
    expect(
      topCounts(books, (e) => [e.author]).map((e) => '${e.key}:${e.value}'),
      ['ＡＢＣ:2', '尾田栄一郎:2'],
    );
    expect(topCounts(books, (e) => [e.author], limit: 1).length, 1);
    expect(
      topCounts(books, (e) => [e.publisher]).map((e) => e.key),
      ['集英社'],
    );
    expect(
      topCounts(books, (e) => e.tags?.split('|||||') ?? const [])
          .map((e) => e.key),
      ['マンガ', '好き'],
    );
    expect(
      topCounts([
        _book('x', tags: 'C++'),
        _book('y', tags: 'C'),
      ], (e) => [e.tags], exact: true)
          .map((e) => e.key),
      ['C', 'C++'],
    );
  });

  test('mangaCount', () {
    final count = mangaCount(books);
    expect(count.key, 1);
    expect(count.value, 3);
  });

  test('BookPile', () {
    final pile = BookPile([
      Book(
        title: 'a',
        author: 'a',
        status: BookStatus.forLater,
        pages: 400,
        readings: [],
        dateAdded: DateTime(2026),
        dateModified: DateTime(2026),
      ),
      _book('b'),
    ]);
    expect(pile.count, 2);
    expect(pile.pages, 400);
    // (400 + 200) * 0.05 mm + 2 covers
    expect(pile.heightCm, closeTo(3.2, 0.001));
  });

  test('daysToRead', () {
    final now = DateTime(2026, 12, 1);
    final finished = [
      for (var i = 0; i < 9; i++)
        _book('f$i', finished: [now.subtract(Duration(days: i * 10))]),
    ];
    // 9 books in 90 days, 0.1 a day
    expect(daysToRead([_book('x'), _book('y')], finished, now: now), 20);
    expect(daysToRead([_book('x')], const [], now: now), null);
    expect(daysToRead(const [], finished, now: now), null);
  });

  test('readingProgress', () {
    Book book(int? pages, int? page) => Book(
          title: 't',
          author: 'a',
          status: BookStatus.inProgress,
          pages: pages,
          currentPage: page,
          readings: [],
          dateAdded: DateTime(2026),
          dateModified: DateTime(2026),
        );

    expect(readingProgress(book(200, 50)), 0.25);
    expect(readingProgress(book(200, 300)), 1);
    expect(readingProgress(book(null, 50)), null);
    expect(readingProgress(book(200, null)), null);
    expect(Book.fromJSON(book(200, 50).toJSON()).currentPage, 50);
  });
}
