import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/book_sorting.dart';
import 'package:openreads/core/helpers/library_lookup.dart';
import 'package:openreads/core/helpers/series_merge.dart';
import 'package:openreads/core/helpers/series_grouping.dart';
import 'package:openreads/core/helpers/series_parser.dart';
import 'package:openreads/core/helpers/series_volumes.dart';
import 'package:openreads/model/book.dart';

Book _book(
  String title, {
  int id = 0,
  String author = '川原礫',
  String? seriesName,
  double? seriesVolume,
  String? reading,
}) =>
    Book(
      id: id,
      title: title,
      author: author,
      status: BookStatus.read,
      seriesName: seriesName,
      seriesVolume: seriesVolume,
      titleReading: reading,
      readings: [],
      dateAdded: DateTime(2026, 1, id + 1),
      dateModified: DateTime(2026),
    );

void main() {
  test('a series named by hand joins the series of the titles', () {
    final auto = _book('ソードアート・オンライン 1', id: 1);
    final stray = _book('SAO アインクラッド',
        id: 2, seriesName: 'ソードアート・オンライン', seriesVolume: 2);

    expect(stray.seriesInfo.seriesKey, auto.seriesInfo.seriesKey);
    expect(stray.seriesInfo.volume, 2);
    expect(stray.seriesInfo.kind, VolumeKind.number);

    final series = findSeries([auto, stray]);
    expect(series.length, 1);
    expect(series.values.single.title, 'ソードアート・オンライン');
  });

  test('a name without a volume groups books too', () {
    final a = _book('外伝 A', id: 1, seriesName: '外伝集');
    final b = _book('外伝 B', id: 2, seriesName: '外伝集');

    expect(a.seriesInfo.seriesKey, isNotNull);
    expect(a.seriesInfo.volume, null);
    // not duplicates of each other without volumes
    expect(findDuplicates(a, [b]), isEmpty);
    // the order they were added
    expect(findSeries([b, a]).values.single.latest.id, 2);
  });

  test('withSeries sets and clears the series', () {
    final book = _book('x').withSeries(name: ' 名前 ', volume: 3);
    expect(book.seriesName, '名前');
    expect(book.seriesInfo.volume, 3);

    final cleared = book.withSeries(name: '', volume: null);
    expect(cleared.seriesName, null);
    expect(cleared.seriesVolume, null);
    expect(cleared.seriesInfo.seriesKey, null);
  });

  test('the reading of another title is not of the series', () {
    final books = [
      _book('ソードアート・オンライン 1', id: 1),
      _book('SAO アインクラッド',
          id: 2, seriesName: 'ソードアート・オンライン', reading: 'エスエーオー'),
      _book('あ', id: 3),
    ];
    final keys = titleSortKeys(books, false);
    // sorted by the title of the series, not by エスエーオー
    expect(keys[books[1]]!.base, keys[books[0]]!.base);
  });

  test('volumes are added to a series named by hand', () {
    final series = [
      _book('ゴルゴ 第1部', id: 1, seriesName: '名作 第2部', seriesVolume: 1),
    ];
    final added = volumesToAdd(
      series,
      from: 2,
      to: 3,
      status: BookStatus.forLater,
      wanted: false,
      now: DateTime(2026),
    );

    expect(added.length, 2);
    expect(added.first.seriesInfo.seriesKey, series.first.seriesInfo.seriesKey);
    expect(added.first.seriesInfo.volume, 2);
  });

  test('grouping books into a series', () {
    final library = [
      _book('ソードアート・オンライン 1', id: 1),
      _book('ソードアート・オンライン 2', id: 2),
      _book('SAO 3', id: 3, author: '川原 礫 著'),
      _book('SAO 4', id: 4, author: 'かわはら'),
    ];

    expect(suggestedSeriesName([library[2], library[3]]), 'SAO');
    expect(seriesNames(library), ['ソードアート・オンライン']);

    // the role and spaces don't matter
    expect(
      authorToAlign('ソードアート・オンライン', [library[2]], library),
      null,
    );
    expect(
      authorToAlign('ソードアート・オンライン', [library[3]], library),
      '川原礫',
    );

    final grouped = groupedIntoSeries(
      'ソードアート・オンライン',
      [library[3]],
      author: '川原礫',
      now: DateTime(2026, 12),
    );
    expect(grouped.single.author, '川原礫');
    expect(
        grouped.single.seriesInfo.seriesKey, library[0].seriesInfo.seriesKey);
    expect(grouped.single.seriesInfo.volume, 4);
    expect(findSeries([...library.take(2), grouped.single]).length, 1);
  });

  test('pinnedFirst keeps the order and pins series', () {
    final a = _book('a', id: 1);
    final b = _book('b', id: 2)..pinned = true;
    final c = _book('c', id: 3);
    final d = _book('d', id: 4)..pinned = true;
    expect(pinnedFirst([a, b, c, d], {}).map((e) => e.title),
        ['b', 'd', 'a', 'c']);

    // the series of c has a pinned book
    final group = SeriesGroup('k', [c, _book('c 2', id: 5)..pinned = true]);
    expect(pinnedFirst([a, c], {3: group}).map((e) => e.title), ['c', 'a']);

    expect(Book.fromJSON(b.toJSON()).pinned, true);
    expect(Book.fromJSON(a.toJSON()).pinned, false);
  });
}
