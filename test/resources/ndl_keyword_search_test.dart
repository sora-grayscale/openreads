import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/resources/ndl_search_service.dart';

// a response of title=容疑者Xの献身, without rdfs:seeAlso, with a copy of the
// paperback and a copy of the hardcover without its ISBN added for the tests
String _fixture() =>
    File('test/fixtures/ndl_keyword_search.xml').readAsStringSync();

void main() {
  group('ndlSearchPageFromXml', () {
    final page = ndlSearchPageFromXml(_fixture());

    test('reads the total number of results', () {
      expect(page.totalResults, 3);
    });

    test('shows every ISBN once and books without an ISBN last', () {
      expect(page.items.map((e) => e.isbn), [
        '9784523266006',
        '9784163238609',
        '9784167110123',
        null,
      ]);
    });

    test('tells editions apart by the series', () {
      final hardcover = page.items[1];
      final paperback = page.items[2];

      expect(hardcover.title, '容疑者Xの献身');
      expect(hardcover.series, null);
      expect(hardcover.publicationYear, 2005);

      expect(paperback.title, '容疑者Xの献身');
      expect(paperback.series, '文春文庫');
      expect(paperback.publicationYear, 2008);
      expect(paperback.authors, ['東野圭吾']);
      expect(paperback.publisher, '文藝春秋');
    });

    test('splits the subtitle at the first separator', () {
      expect(page.items[0].title, '本格ミステリの本流');
      expect(page.items[0].subtitle, '本格ミステリ大賞20年を読み解く : 2001-2020');
    });
  });

  group('NDLSearchService.search', () {
    test('sends the query, field and page', () async {
      final requested = <Uri>[];
      final service = NDLSearchService(
        client: MockClient((request) async {
          requested.add(request.url);
          return http.Response.bytes(utf8.encode(_fixture()), 200);
        }),
      );

      for (final field in NDLSearchField.values) {
        await service.search(
          query: '容疑者X',
          field: field,
          page: 3,
          pageSize: 20,
        );
      }

      expect(requested.map((e) => e.queryParameters['any']), [
        '容疑者X',
        null,
        null,
      ]);
      expect(requested[1].queryParameters['title'], '容疑者X');
      expect(requested[2].queryParameters['creator'], '容疑者X');
      expect(requested[0].queryParameters['idx'], '41');
      expect(requested[0].queryParameters['cnt'], '20');
      expect(requested[0].queryParameters['mediatype'], 'books');
    });

    test('returns null when NDL Search can not be reached', () async {
      final limited = NDLSearchService(
        client: MockClient((_) async => http.Response('', 429)),
        retryDelay: const Duration(milliseconds: 10),
      );
      final offline = NDLSearchService(
        client: MockClient(
          (_) async => throw http.ClientException('offline'),
        ),
      );

      for (final service in [limited, offline]) {
        expect(
          await service.search(
            query: '容疑者X',
            field: NDLSearchField.any,
            page: 1,
            pageSize: 20,
          ),
          null,
        );
      }
    });
  });

  test('withExactTitlesFirst moves books with the same title up', () {
    final page =
        ndlSearchPageFromXml(_fixture()).withExactTitlesFirst('容疑者X の献身');

    expect(page.items.map((e) => e.isbn), [
      '9784163238609',
      '9784167110123',
      // the title of the copy without an ISBN was changed for the tests
      '9784523266006',
      null,
    ]);
    expect(page.totalResults, 3);
  });

  group('NDLSearchService.searchGeneral', () {
    String noResults() =>
        File('test/fixtures/ndl_no_results.xml').readAsStringSync();

    NDLSearchService service(
      List<Uri> requested,
      String Function(Uri) respond,
    ) =>
        NDLSearchService(
          client: MockClient((request) async {
            requested.add(request.url);
            return http.Response.bytes(
              utf8.encode(respond(request.url)),
              200,
            );
          }),
        );

    test('searches the title first', () async {
      final requested = <Uri>[];
      final page = await service(requested, (_) => _fixture())
          .searchGeneral(query: '容疑者Xの献身', pageSize: 20);

      expect(page?.field, NDLSearchField.title);
      expect(page?.items.first.title, '容疑者Xの献身');
      expect(requested.length, 1);
      expect(requested.single.queryParameters['title'], '容疑者Xの献身');
    });

    test('searches the author when no book has that title', () async {
      final requested = <Uri>[];
      // a title search for an author finds books about them
      final byCreator = await service(requested, (_) => _fixture())
          .searchGeneral(query: '東野圭吾', pageSize: 20);

      expect(byCreator?.field, NDLSearchField.creator);
      expect(requested.length, 2);
    });

    test('shows titles that have the query if no author has that name',
        () async {
      final byTitle = await service(
        [],
        (url) =>
            url.queryParameters.containsKey('title') ? _fixture() : noResults(),
      ).searchGeneral(query: '容疑者X', pageSize: 20);

      expect(byTitle?.field, NDLSearchField.title);
      expect(byTitle?.totalResults, 3);
    });

    test('searches everything when nothing else has results', () async {
      final requested = <Uri>[];
      final anywhere = await service(requested, (_) => noResults())
          .searchGeneral(query: '東野圭吾', pageSize: 20);

      expect(anywhere?.field, NDLSearchField.any);
      expect(anywhere?.totalResults, 0);
      expect(requested.map((e) => e.queryParameters.keys.first), [
        'title',
        'creator',
        'any',
      ]);
    });

    test('returns null when NDL Search can not be reached', () async {
      final service = NDLSearchService(
        client: MockClient(
          (_) async => throw http.ClientException('offline'),
        ),
      );

      expect(await service.searchGeneral(query: '容疑者X', pageSize: 20), null);
    });

    test('shows the titles found when the author search fails', () async {
      final page = await NDLSearchService(
        client: MockClient((request) async {
          if (request.url.queryParameters.containsKey('creator')) {
            throw http.ClientException('offline');
          }
          return http.Response.bytes(utf8.encode(_fixture()), 200);
        }),
      ).searchGeneral(query: '容疑者X', pageSize: 20);

      expect(page?.field, NDLSearchField.title);
    });
  });

  test('isJapaneseQuery finds kana and kanji', () {
    expect(NDLSearchService.isJapaneseQuery('容疑者Xの献身'), true);
    expect(NDLSearchService.isJapaneseQuery('ノルウェイ'), true);
    expect(NDLSearchService.isJapaneseQuery('ﾉﾙｳｪｲ'), true);
    expect(NDLSearchService.isJapaneseQuery('Norwegian Wood'), false);
    expect(NDLSearchService.isJapaneseQuery('Murakami 1Q84'), false);
  });
}
