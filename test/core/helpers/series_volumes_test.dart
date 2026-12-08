import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/series_volumes.dart';
import 'package:openreads/model/book.dart';

Book _book(String title, {String? subtitle, String? tags}) => Book(
      title: title,
      subtitle: subtitle,
      author: '吾峠呼世晴',
      status: BookStatus.read,
      isbn: '9784088807232',
      tags: tags,
      publisher: '集英社',
      label: 'ジャンプ・コミックス',
      titleReading: 'キメツ ノ ヤイバ',
      hasCover: true,
      readings: [],
      dateAdded: DateTime(2025),
      dateModified: DateTime(2025),
    );

void main() {
  final now = DateTime(2026, 12, 8);
  final series = [
    _book('鬼滅の刃 1', tags: 'マンガ'),
    _book('鬼滅の刃', subtitle: '巻3', tags: 'マンガ|||||完結'),
  ];

  List<Book> add(int from, int to, {bool wanted = false}) => volumesToAdd(
        series,
        from: from,
        to: to,
        status: BookStatus.forLater,
        wanted: wanted,
        now: now,
      );

  test('adds the volumes not in the library', () {
    final books = add(1, 5, wanted: true);

    expect(books.map((e) => e.title), ['鬼滅の刃 2', '鬼滅の刃 4', '鬼滅の刃 5']);
    final book = books.first;
    expect(book.seriesInfo.seriesKey, series.first.seriesInfo.seriesKey);
    expect(book.status, BookStatus.forLater);
    expect(book.tags, 'マンガ|||||ほしい');
    expect(book.isbn, null);
    expect(book.hasCover, false);
    expect(book.publisher, '集英社');
    expect(book.label, 'ジャンプ・コミックス');
    expect(book.titleReading, 'キメツ ノ ヤイバ');
    expect(book.dateAdded, now);
  });

  test('without the tag ほしい', () {
    expect(add(2, 2).single.tags, 'マンガ');
  });

  test('adds at most $maxVolumesAdded volumes', () {
    expect(add(4, 1000).length, maxVolumesAdded);
    expect(add(5, 4), isEmpty);
    expect(add(0, 0), isEmpty);
  });

  test('nextVolumeToAdd', () {
    expect(nextVolumeToAdd(series), 4);
    expect(nextVolumeToAdd([_book('ノルウェイの森 上')]), 1);
  });
}
