import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/book_sorting.dart';
import 'package:openreads/model/book.dart';

Book _book(
  String title, {
  String? subtitle,
  String author = '尾田栄一郎',
  String? reading,
  String? authorReading,
}) =>
    Book(
      title: title,
      subtitle: subtitle,
      author: author,
      titleReading: reading,
      authorReading: authorReading,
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

  test('kanaFold', () {
    expect(kanaFold('トキ ノ ニジ'), 'ときのにじ');
    expect(kanaFold('One Piece'), 'onepiece');
  });

  test('sorts Japanese titles by their reading', () {
    expect(
      _sorted([
        _book('吾輩は猫である', reading: 'ワガハイハネコデアル'),
        _book('坊っちゃん', reading: 'ボッチャン'),
        _book('こころ'),
      ]),
      ['こころ', '坊っちゃん', '吾輩は猫である'],
    );
  });

  test('uses the reading of one volume for the others', () {
    expect(
      _sorted([
        _book('こころ'),
        _book('鬼滅の刃 2', author: '吾峠呼世晴'),
        _book('鬼滅の刃 1', author: '吾峠呼世晴', reading: 'キメツノヤイバ'),
      ]),
      ['鬼滅の刃 1', '鬼滅の刃 2', 'こころ'],
    );
  });

  test('authorSortKeys uses the reading of the author', () {
    final books = [
      _book('a', author: '東野圭吾', authorReading: 'ヒガシノケイゴ'),
      _book('b', author: '東野圭吾'),
      _book('c', author: '芥川龍之介', authorReading: 'アクタガワリュウノスケ'),
    ];
    final keys = authorSortKeys(books);

    expect(keys[books[0]], startsWith('ひがしのけいご'));
    expect(keys[books[1]], keys[books[0]]);
    expect(keys[books[2]]!.compareTo(keys[books[0]]!), lessThan(0));
  });

  test('does not mix authors or titles with the same reading', () {
    final books = [
      _book('a', author: '河合', authorReading: 'カワイ'),
      _book('b', author: '川井', authorReading: 'カワイ'),
      _book('c', author: '河合'),
    ];
    final keys = authorSortKeys(books);
    expect(keys[books[0]], isNot(keys[books[1]]));
    expect(keys[books[2]], keys[books[0]]);

    expect(
      _sorted([
        _book('橋 2', reading: 'ハシ'),
        _book('箸 1', reading: 'ハシ', author: '別人'),
        _book('橋 1'),
        _book('箸 2', author: '別人'),
      ]),
      ['橋 1', '橋 2', '箸 1', '箸 2'],
    );
  });

  test('releaseDateOf uses the date only if it is of the year', () {
    Book book(int? year, String? date) => Book(
          title: 't',
          author: 'a',
          status: BookStatus.read,
          publicationYear: year,
          publicationDate: date,
          readings: [],
          dateAdded: DateTime(2026),
          dateModified: DateTime(2026),
        );

    expect(releaseDateOf(book(2024, '2024-10')), '2024-10');
    // the year was edited
    expect(releaseDateOf(book(2025, '2024-10')), '2025');
    expect(releaseDateOf(book(null, '2024-10')), '');
  });
}
