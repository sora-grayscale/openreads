import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/new_volumes.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ndl_search_result.dart';

Book _book(String title, {String? tags, String? date, int day = 1}) => Book(
      title: title,
      author: '吾峠呼世晴 著',
      status: BookStatus.read,
      tags: tags,
      publicationDate: date,
      readings: [],
      dateAdded: DateTime(2026, 1, day),
      dateModified: DateTime(2026),
    );

NDLSearchResult _found(
  String title,
  String? subtitle, {
  List<String> authors = const ['吾峠呼世晴'],
  String? isbn,
}) =>
    NDLSearchResult(
      title: title,
      subtitle: subtitle,
      authors: authors,
      isbn: isbn,
    );

void main() {
  test('seriesToCheck', () {
    final library = [
      _book('鬼滅の刃 1'),
      _book('鬼滅の刃 2', date: '2016-08-04'),
      _book('鬼滅の刃 3', tags: 'ほしい'),
      _book('完結した 1', day: 5),
      _book('完結した 2', tags: '完結', day: 5),
      _book('ノルウェイの森 上'),
      _book('ノルウェイの森 下'),
    ];

    final series = seriesToCheck(library);
    expect(series.length, 1);
    expect(series.single.title, '鬼滅の刃');
    expect(series.single.author, '吾峠呼世晴');
    expect(series.single.latestVolume, 2);
    expect(series.single.volumesInLibrary, {1, 2, 3});
    expect(series.single.from, '2016');
  });

  test('findNextVolume', () {
    final series = seriesToCheck([
      _book('鬼滅の刃 1'),
      _book('鬼滅の刃 2'),
      _book('鬼滅の刃 3', tags: 'ほしい'),
    ]).single;

    final next = findNextVolume(series, [
      _found('鬼滅の刃', '巻5'),
      _found('鬼滅の刃塗絵帳', null),
      _found('鬼滅の刃', '巻3'),
      _found('鬼滅の刃', '巻4'),
      _found('鬼滅の刃', '巻2'),
    ]);
    expect(next?.subtitle, '巻4');

    expect(findNextVolume(series, [_found('鬼滅の刃', '巻2')]), null);
  });

  test('findNextVolume matches other authors and series named by hand', () {
    final series = seriesToCheck([
      Book(
        title: '葬送のフリーレン 1',
        author: '山田鐘人',
        status: BookStatus.read,
        seriesName: 'フリーレン',
        readings: [],
        dateAdded: DateTime(2026),
        dateModified: DateTime(2026),
      ),
      Book(
        title: '葬送のフリーレン 2',
        author: '山田鐘人',
        status: BookStatus.read,
        seriesName: 'フリーレン',
        readings: [],
        dateAdded: DateTime(2026),
        dateModified: DateTime(2026),
      ),
    ]).single;
    expect(series.title, '葬送のフリーレン');

    final next = findNextVolume(series, [
      _found('葬送のフリーレン', '巻3', authors: ['アベツカサ', '山田鐘人']),
    ]);
    expect(next?.subtitle, '巻3');
    // without authors, by the title
    expect(
      findNextVolume(series, [_found('葬送のフリーレン', '巻3', authors: [])]),
      isNotNull,
    );
  });

  test('findNextVolume prefers a volume with an ISBN', () {
    final series = seriesToCheck([_book('鬼滅の刃 1'), _book('鬼滅の刃 2')]).single;
    final next = findNextVolume(series, [
      _found('鬼滅の刃', '巻3'),
      _found('鬼滅の刃', '巻3', isbn: '9784088807232'),
    ]);
    expect(next?.isbn, '9784088807232');
  });
}
