import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:openreads/model/openbd_result.dart';
import 'package:openreads/resources/japanese_book_service.dart';
import 'package:openreads/resources/ndl_search_service.dart';

String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

http.Response _ok(String body) => http.Response.bytes(utf8.encode(body), 200);

MockClient _respondAfter(Duration delay, http.Response Function() response) =>
    MockClient((_) => Future.delayed(delay, response));

NDLSearchService _ndl(MockClient client) => NDLSearchService(
      client: client,
      backoff: const [Duration(milliseconds: 10)],
      minSpacing: Duration.zero,
    );

OpenBDService _openBD(MockClient client) => OpenBDService(client: client);

const _fast = Duration(milliseconds: 5);
const _slow = Duration(milliseconds: 300);

void main() {
  setUp(NDLSearchService.resetForTesting);

  group('openBDResultFromJson', () {
    final json = _fixture('openbd.json');

    test('maps a record from NDL data', () {
      final result = openBDResultFromJson(json, isbn: '9784163919072')!;

      expect(result.title, '時間の虹');
      expect(result.subtitle, null);
      // the family and given names are separated with "／"
      expect(result.authors, ['吉永南央']);
      expect(result.publisher, '文藝春秋');
      expect(result.publicationYear, null);
      expect(result.pages, null);
      expect(result.coverUrl, null);
    });

    test('keeps the volume that is part of the title', () {
      final result = openBDResultFromJson(json, isbn: '4-08-872509-3')!;

      expect(result.title, 'One piece 巻1');
      expect(result.authors, ['尾田栄一郎']);
      expect(result.publicationYear, 1997);
    });

    test('maps the subtitle, pages and cover of publisher data', () {
      final result = openBDResultFromJson(json, isbn: '9784000000001')!;

      expect(result.title, 'テストの本');
      expect(result.subtitle, '副題です');
      expect(result.authors, ['山田 太郎', 'John Smith']);
      expect(result.publisher, 'テスト出版');
      expect(result.publicationYear, 2026);
      expect(result.pages, 352);
      expect(result.coverUrl, 'https://cover.openbd.jp/9784000000001.jpg');
    });

    test('returns null for ISBNs that are not found', () {
      expect(openBDResultFromJson('[null]', isbn: '9784999999999'), null);
      expect(openBDResultFromJson(json, isbn: '9784999999999'), null);
    });
  });

  group('NDLSearchService.lookupISBN', () {
    test('tries again once when requests are limited', () async {
      var requests = 0;
      final service = _ndl(MockClient((_) async {
        requests++;
        return requests == 1
            ? http.Response('', 429)
            : _ok(_fixture('ndl_isbn13_record.xml'));
      }));

      final result = await service.lookupISBN(isbn: '9784163919072');

      expect(result.book?.title, '時間の虹');
      expect(requests, 2);
    });

    test('fails when requests are still limited', () async {
      final service = _ndl(MockClient((_) async => http.Response('', 429)));

      final result = await service.lookupISBN(isbn: '9784163919072');

      expect(result.book, null);
      expect(result.failed, true);
    });

    test('tells not found apart from failures', () async {
      final service =
          _ndl(MockClient((_) async => _ok(_fixture('ndl_no_results.xml'))));

      final result = await service.lookupISBN(isbn: '9784999999999');

      expect(result.book, null);
      expect(result.failed, false);
    });
  });

  group('JapaneseBookService', () {
    JapaneseBookService service({
      required MockClient ndl,
      required MockClient openBD,
    }) =>
        JapaneseBookService(
          ndlSearch: _ndl(ndl),
          openBD: _openBD(openBD),
          ndlPreferredWithin: const Duration(milliseconds: 100),
          detailsRetryDelay: const Duration(milliseconds: 10),
        );

    http.Response ndlFound() => _ok(_fixture('ndl_isbn13_record.xml'));
    http.Response ndlNotFound() => _ok(_fixture('ndl_no_results.xml'));
    http.Response openBDFound() => _ok(_fixture('openbd.json'));
    http.Response openBDNotFound() => _ok('[null]');

    test('prefers NDL Search when it answers quickly', () async {
      final result = await service(
        ndl: _respondAfter(_fast, ndlFound),
        openBD: _respondAfter(_fast, openBDFound),
      ).lookupISBN(isbn: '9784163919072');

      // the NDL record has the publication year, openBD's doesn't
      expect(result.book?.publicationYear, 2024);
      expect(result.book?.titleReading, 'トキ ノ ニジ');
    });

    test('adds openBD details to the NDL Search record', () async {
      final result = await service(
        ndl: _respondAfter(_fast, ndlFound),
        openBD: _respondAfter(
          _fast,
          () => _ok(jsonEncode([
            for (final record in jsonDecode(_fixture('openbd.json')))
              if (record?['summary']?['isbn'] == '9784163919072')
                {
                  ...record,
                  'summary': {
                    ...record['summary'],
                    'cover': 'https://cover.openbd.jp/9784163919072.jpg',
                  },
                },
          ])),
        ),
      ).lookupISBN(isbn: '9784163919072');

      expect(result.book?.pages, 229);
      expect(
        result.book?.coverUrl,
        'https://cover.openbd.jp/9784163919072.jpg',
      );
    });

    test('uses openBD when NDL Search is slow', () async {
      final stopwatch = Stopwatch()..start();
      final result = await service(
        ndl: _respondAfter(_slow, ndlFound),
        openBD: _respondAfter(_fast, openBDFound),
      ).lookupISBN(isbn: '9784163919072');

      expect(result.book?.title, '時間の虹');
      expect(result.book?.publicationYear, null);
      expect(stopwatch.elapsed, lessThan(_slow));

      // NDL Search still adds the details openBD doesn't have
      final details = await result.moreDetails;
      expect(details?.pages, 229);
      expect(details?.publicationYear, 2024);
    });

    test('asks NDL Search again for details after it failed', () async {
      var ndlRequests = 0;
      final result = await service(
        ndl: MockClient((_) async {
          ndlRequests++;
          // the first lookup and its retry are limited, the next one works
          return ndlRequests <= 2 ? http.Response('', 429) : ndlFound();
        }),
        openBD: _respondAfter(_fast, openBDFound),
      ).lookupISBN(isbn: '9784163919072');

      expect(result.book?.pages, null);
      expect((await result.moreDetails)?.pages, 229);
      expect(ndlRequests, 3);
    });

    test('has no more details when NDL Search answered quickly', () async {
      final result = await service(
        ndl: _respondAfter(_fast, ndlNotFound),
        openBD: _respondAfter(_fast, openBDFound),
      ).lookupISBN(isbn: '9784163919072');

      expect(result.book?.title, '時間の虹');
      expect(result.moreDetails, null);
    });

    test('waits for NDL Search when openBD has no book', () async {
      final result = await service(
        ndl: _respondAfter(_slow, ndlFound),
        openBD: _respondAfter(_fast, openBDNotFound),
      ).lookupISBN(isbn: '9784163919072');

      expect(result.book?.publicationYear, 2024);
    });

    test('uses openBD when NDL Search has no book', () async {
      final result = await service(
        ndl: _respondAfter(_fast, ndlNotFound),
        openBD: _respondAfter(_fast, openBDFound),
      ).lookupISBN(isbn: '9784163919072');

      expect(result.book?.title, '時間の虹');
    });

    test('is not found when neither has the book', () async {
      final result = await service(
        ndl: _respondAfter(_fast, ndlNotFound),
        openBD: _respondAfter(_fast, openBDNotFound),
      ).lookupISBN(isbn: '9784163919072');

      expect(result.book, null);
      expect(result.failed, false);
    });

    test('fails when NDL Search fails and openBD has no book', () async {
      final result = await service(
        ndl: MockClient((_) async => throw http.ClientException('offline')),
        openBD: MockClient((_) async => throw http.ClientException('offline')),
      ).lookupISBN(isbn: '9784163919072');

      expect(result.book, null);
      expect(result.failed, true);
    });
  });
}
