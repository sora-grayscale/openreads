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
}
