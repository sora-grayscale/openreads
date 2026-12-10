import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/resources/ndl_search_service.dart';

// responses of https://ndlsearch.ndl.go.jp/api/opensearch, without rdfs:seeAlso
String _fixture(String name) => File('test/fixtures/$name').readAsStringSync();

NDLSearchService _serviceReturning(String body, {int statusCode = 200}) {
  return NDLSearchService(
    minSpacing: Duration.zero,
    delay: (_) async {},
    client: MockClient(
      (_) async => http.Response.bytes(utf8.encode(body), statusCode),
    ),
  );
}

void main() {
  setUp(NDLSearchService.resetForTesting);

  group('isJapaneseISBN', () {
    test('accepts ISBN-13 and ISBN-10 of the Japanese group', () {
      expect(NDLSearchService.isJapaneseISBN('9784101010014'), true);
      expect(NDLSearchService.isJapaneseISBN('978-4-10-101001-4'), true);
      expect(NDLSearchService.isJapaneseISBN('4101010013'), true);
    });

    test('rejects other ISBNs', () {
      expect(NDLSearchService.isJapaneseISBN('9780450000898'), false);
      expect(NDLSearchService.isJapaneseISBN('9791032705049'), false);
      expect(NDLSearchService.isJapaneseISBN('0450000892'), false);
      expect(NDLSearchService.isJapaneseISBN('978410101'), false);
      expect(NDLSearchService.isJapaneseISBN(''), false);
    });
  });

  test('isISBN checks the check digit', () {
    expect(isISBN('9784163919072'), true);
    expect(isISBN('978-4-16-391907-2'), true);
    expect(isISBN('978 4 16 391907 2'), true);
    expect(isISBN('4101010013'), true);
    // typed with a Japanese keyboard
    expect(isISBN('９７８－４－１６－３９１９０７－２'), true);
    expect(isISBN('978ー4ー16ー391907ー2'), true);
    expect(isISBN('080442957X'), true);

    expect(isISBN('9784163919073'), false); // wrong check digit
    expect(isISBN('1234567890123'), false); // not 978 or 979
    expect(isISBN('4101010014'), false);
    expect(isISBN('夏目漱石'), false);
    expect(isISBN('1984'), false);
  });

  test('normalizeISBN converts ISBN-10 to ISBN-13', () {
    expect(normalizeISBN('4-10-101001-3'), '9784101010014');
    expect(normalizeISBN('080442957X'), '9780804429573');
    expect(normalizeISBN('978-4-16-391907-2'), '9784163919072');
    expect(normalizeISBN('12345'), null);
    expect(normalizeISBN('４１０１０１００１３'), '9784101010014');
  });

  group('formatNDLCreator', () {
    test('joins Japanese names without a space and drops the years', () {
      expect(formatNDLCreator('夏目, 漱石, 1867-1916'), '夏目漱石');
      expect(formatNDLCreator('尾田, 栄一郎, 1975-'), '尾田栄一郎');
    });

    test('puts the given name first in Latin names', () {
      expect(formatNDLCreator('Smith, John, 1950-'), 'John Smith');
    });

    test('keeps names that are not inverted', () {
      expect(formatNDLCreator('でぃぷろえんじにあ'), 'でぃぷろえんじにあ');
    });
  });

  group('ndlSearchResultFromXml', () {
    test('maps a record that has an ISBN-10', () {
      final result = ndlSearchResultFromXml(
        _fixture('ndl_isbn10_record.xml'),
        isbn: '9784101010014',
      )!;

      expect(result.title, '吾輩は猫である');
      expect(result.subtitle, null);
      expect(result.authors, ['夏目漱石']);
      expect(result.publisher, '新潮社');
      expect(result.publicationYear, 2003);
      expect(result.pages, 610);
    });

    test('maps a record that has an ISBN-13', () {
      final result = ndlSearchResultFromXml(
        _fixture('ndl_isbn13_record.xml'),
        isbn: '9784163919072',
      )!;

      expect(result.title, '時間の虹');
      expect(result.authors, ['吉永南央']);
      expect(result.publisher, '文藝春秋');
      expect(result.publicationYear, 2024);
      expect(result.pages, 229);
    });

    test('puts the volume in the subtitle', () {
      final result = ndlSearchResultFromXml(
        _fixture('ndl_volume.xml'),
        isbn: '4-08-872509-3',
      )!;

      expect(result.title, 'One piece');
      expect(result.subtitle, '巻1');
      expect(result.authors, ['尾田栄一郎']);
    });

    test('ignores records that only have the ISBN as a misprint', () {
      final xml = _fixture('ndl_error_isbn.xml');

      // all 3 records have it as dcndl:ErrorISBN
      expect(ndlSearchResultFromXml(xml, isbn: '9784000000000'), null);

      // the third record really has this one
      final result = ndlSearchResultFromXml(xml, isbn: '9784931078031')!;
      expect(result.title, '伝承真桑文楽');
      expect(result.subtitle, '写真集');
      expect(result.authors, ['八木正司']);
      expect(result.publisher, '八木正司');
    });

    test('returns null when nothing is found', () {
      expect(
        ndlSearchResultFromXml(
          _fixture('ndl_no_results.xml'),
          isbn: '9784999999999',
        ),
        null,
      );
    });
  });

  group('getBookByISBN', () {
    test('sends the ISBN and the data providers', () async {
      late Uri requested;
      final service = NDLSearchService(
        minSpacing: Duration.zero,
        client: MockClient((request) async {
          requested = request.url;
          return http.Response.bytes(
            utf8.encode(_fixture('ndl_isbn13_record.xml')),
            200,
          );
        }),
      );

      final result = await service.getBookByISBN(isbn: '9784163919072');

      expect(result?.title, '時間の虹');
      expect(requested.host, 'ndlsearch.ndl.go.jp');
      expect(requested.path, '/api/opensearch');
      expect(requested.queryParameters['isbn'], '9784163919072');
      expect(
        requested.queryParameters['dpid'],
        'iss-ndl-opac-national iss-ndl-opac-inprocess',
      );
    });

    test('decodes the body as UTF-8 without a charset', () async {
      final result = await _serviceReturning(_fixture('ndl_isbn10_record.xml'))
          .getBookByISBN(isbn: '9784101010014');

      expect(result?.title, '吾輩は猫である');
    });

    test('returns null when nothing is found', () async {
      final result = await _serviceReturning(_fixture('ndl_no_results.xml'))
          .getBookByISBN(isbn: '9784999999999');

      expect(result, null);
    });

    test('returns null when requests are limited', () async {
      const body = '<?xml version="1.0" encoding="UTF-8"?>'
          '<error><code>429</code><message>Too Many Requests</message></error>';

      final result = await _serviceReturning(body, statusCode: 429)
          .getBookByISBN(isbn: '9784101010014');

      expect(result, null);
    });

    test('returns null when the response is not XML', () async {
      final result = await _serviceReturning('<html>')
          .getBookByISBN(isbn: '9784101010014');

      expect(result, null);
    });

    test('returns null when there is no connection', () async {
      final service = NDLSearchService(
        minSpacing: Duration.zero,
        client: MockClient(
          (_) async => throw http.ClientException('Connection failed'),
        ),
      );

      expect(await service.getBookByISBN(isbn: '9784101010014'), null);
    });

    test('returns null when the request times out', () async {
      final service = NDLSearchService(
        minSpacing: Duration.zero,
        client: MockClient((_) => Completer<http.Response>().future),
        timeout: const Duration(milliseconds: 10),
      );

      expect(await service.getBookByISBN(isbn: '9784101010014'), null);
    });
  });
}
