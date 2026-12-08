import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/model/openbd_result.dart';

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

void main() {
  group('mergedWith', () {
    test('fills only what is missing', () {
      final openBD = NDLSearchResult(
        title: '時間の虹',
        authors: ['吉永南央'],
        publisher: '文藝春秋',
      );
      final ndl = NDLSearchResult(
        title: '時間の虹',
        authors: ['別の表記'],
        publisher: '別の出版社',
        publicationYear: 2024,
        pages: 229,
        series: '紅雲町珈琲屋こよみ',
      );

      final merged = openBD.mergedWith(ndl);
      expect(merged.authors, ['吉永南央']);
      expect(merged.publisher, '文藝春秋');
      expect(merged.publicationYear, 2024);
      expect(merged.pages, 229);
      expect(merged.series, '紅雲町珈琲屋こよみ');
    });

    test('does not add a volume that is already in the title', () {
      final openBD = NDLSearchResult(title: 'One piece 巻1', authors: []);
      final ndl =
          NDLSearchResult(title: 'One piece', subtitle: '巻1', authors: []);

      expect(openBD.mergedWith(ndl).subtitle, null);
    });
  });

  group('readings and dates', () {
    test('formatTitleReading', () {
      expect(formatTitleReading('トキ ノ ニジ'), 'トキ ノ ニジ');
      expect(formatTitleReading('ジカン　ノ　ニジ'), 'ジカン ノ ニジ');
      expect(formatTitleReading('ホンカク ミステリ : サブ'), 'ホンカク ミステリ');
      expect(formatTitleReading('The Road'), 'The Road');
      expect(formatTitleReading(' '), null);
    });

    test('formatAuthorReading', () {
      expect(formatAuthorReading('オダ, エイイチロウ, 1975-'), 'オダエイイチロウ');
      expect(formatAuthorReading('ヨシナガ，ナオ'), 'ヨシナガナオ');
    });

    test('formatPublicationDate', () {
      expect(formatPublicationDate('2024.10'), '2024-10');
      expect(formatPublicationDate('2024.1.5'), '2024-01-05');
      expect(formatPublicationDate('199712'), '1997-12');
      expect(formatPublicationDate('20260415'), '2026-04-15');
      expect(formatPublicationDate('2026'), '2026');
      expect(formatPublicationDate(''), null);
      expect(formatPublicationDate('2001.12-2002.3'), '2001-12');
      expect(formatPublicationDate('20241000'), '2024-10');
      expect(formatLabel('文春文庫 ; よ-31-1'), '文春文庫');
    });

    test('are read from NDL Search', () {
      final book = ndlSearchResultFromXml(
        _fixture('ndl_isbn13_record.xml'),
        isbn: '9784163919072',
      )!;

      expect(book.titleReading, 'トキ ノ ニジ');
      expect(book.authorReading, 'ヨシナガナオ');
      expect(book.publicationDate, '2024-10');
      expect(book.series, '紅雲町珈琲屋こよみ');
    });

    test('are read from openBD', () {
      final json = _fixture('openbd.json');

      final novel = openBDResultFromJson(json, isbn: '9784163919072')!;
      expect(novel.titleReading, 'ジカン ノ ニジ');
      expect(novel.authorReading, 'ヨシナガナオ');
      expect(novel.series, '紅雲町珈琲屋こよみ');
      expect(novel.publicationDate, null);

      final manga = openBDResultFromJson(json, isbn: '4-08-872509-3')!;
      expect(manga.series, 'ジャンプ・コミックス');
      expect(manga.publicationDate, '1997-12');
      // the only text is the table of contents
      expect(manga.description, null);
    });

    test('mergedWith keeps the more exact date', () {
      final month = NDLSearchResult(
        title: 't',
        authors: [],
        publicationDate: '2026-04',
      );
      final day = NDLSearchResult(
        title: 't',
        authors: [],
        publicationDate: '2026-04-15',
      );
      expect(month.mergedWith(day).publicationDate, '2026-04-15');
      expect(day.mergedWith(month).publicationDate, '2026-04-15');
    });
  });

  test('finds manga in NDL Search', () {
    expect(
      ndlSearchResultFromXml(_fixture('ndl_volume.xml'), isbn: '4088725093')!
          .isManga,
      true,
    );
    expect(
      ndlSearchResultFromXml(
        _fixture('ndl_isbn13_record.xml'),
        isbn: '9784163919072',
      )!
          .isManga,
      false,
    );
  });
}
