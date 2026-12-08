import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/book_sorting.dart';
import 'package:openreads/model/book.dart';

Book _book(String title, {String? subtitle, String author = '尾田栄一郎'}) => Book(
      title: title,
      subtitle: subtitle,
      author: author,
      status: BookStatus.read,
      readings: [],
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

List<String> _sorted(List<Book> books) {
  final keys = titleSortKeys(books, false);
  books.sort((a, b) => keys[a]!.compareTo(keys[b]!));
  return books
      .map((e) => [e.title, e.subtitle].whereType<String>().join(' '))
      .toList();
}

void main() {
  test('puts the volumes of a series in order', () {
    expect(
      _sorted([
        _book('One piece 巻10'),
        _book('One piece', subtitle: '巻2'),
        _book('One piece 巻1'),
        _book('ONE PIECE FILM RED'),
        _book('One piece'),
      ]),
      [
        'One piece',
        'One piece 巻1',
        'One piece 巻2',
        'One piece 巻10',
        'ONE PIECE FILM RED',
      ],
    );
  });

  test('puts 上 before 下', () {
    expect(
      _sorted([_book('ノルウェイの森 下'), _book('ノルウェイの森 上')]),
      ['ノルウェイの森 上', 'ノルウェイの森 下'],
    );
  });
}
