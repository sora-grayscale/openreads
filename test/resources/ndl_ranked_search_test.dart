import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:openreads/core/helpers/search_text.dart';
import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/resources/ndl_search_service.dart';

// Searches answered with NDL Search responses recorded in December 2026
// (test/fixtures/ndl_search, most of them the first 20 results). A request
// that wasn't recorded fails the test, which also pins how many requests
// each search makes.

const _dir = 'test/fixtures/ndl_search';

class _Recorded {
  _Recorded(this.params, this.file);
  final Map<String, String> params;
  final String file;
}

final _recorded = [
  for (final e
      in jsonDecode(File('$_dir/requests.json').readAsStringSync()) as List)
    _Recorded(
        Map<String, String>.from(e['params'] as Map), e['file'] as String),
];

String _norm(String text) => foldWidth(text).trim();

class _Fixtures {
  final requested = <Map<String, String>>[];
  final missing = <Map<String, String>>[];

  late final client = MockClient((request) async {
    final params = {
      for (final key in const ['title', 'creator', 'any'])
        if (request.url.queryParameters[key] != null)
          key: _norm(request.url.queryParameters[key]!),
    };
    requested.add(params);
    _allRequested.add(jsonEncode(params));
    for (final recorded in _recorded) {
      final same = recorded.params.length == params.length &&
          recorded.params.entries.every((e) => params[e.key] == _norm(e.value));
      if (same) {
        final body =
            gzip.decode(File('$_dir/${recorded.file}').readAsBytesSync());
        return http.Response.bytes(body, 200);
      }
    }
    missing.add(params);
    return http.Response('not recorded', 404);
  });

  NDLSearchService get service => NDLSearchService(
        client: client,
        minSpacing: Duration.zero,
        delay: (_) async {},
      );
}

// every request the tests made, to record them again
final _allRequested = <String>{};

String _fold(String? text) => foldTitle(text ?? '');

class _Case {
  const _Case(
    this.query, {
    this.title,
    this.titleIs,
    this.creator,
    this.volume,
    this.requests,
  });

  final String query;
  // the title has this, or is this
  final String? title;
  final String? titleIs;
  final String? creator;
  final int? volume;
  final int? requests;

  bool matches(NDLSearchResult r) {
    if (titleIs != null && _fold(r.title) != _fold(titleIs)) return false;
    if (title != null && !_fold(r.title).contains(_fold(title))) return false;
    if (creator != null &&
        !r.creatorKeys.any((c) => _fold(c).contains(_fold(creator)))) {
      return false;
    }
    if (volume != null &&
        !RegExp('(^|\\D)$volume(\\D|\$)').hasMatch(foldWidth(r.volume ?? ''))) {
      return false;
    }
    return true;
  }
}

const _cases = [
  _Case('葬送のフリーレン 13',
      titleIs: '葬送のフリーレン', creator: '山田', volume: 13, requests: 1),
  _Case('葬送のフリーレン 13巻',
      titleIs: '葬送のフリーレン', creator: '山田', volume: 13, requests: 1),
  _Case('成瀬は天下を取りにいく', titleIs: '成瀬は天下を取りにいく', requests: 1),
  // okurigana typed differently
  _Case('成瀬は天下を取りに行く', titleIs: '成瀬は天下を取りにいく'),
  _Case('推し、燃ゆ', titleIs: '推し、燃ゆ', requests: 1),
  _Case('推し燃ゆ', titleIs: '推し、燃ゆ', requests: 1),
  _Case('ノルウェイの森', titleIs: 'ノルウェイの森', creator: '村上', requests: 1),
  _Case('君たちはどう生きるか', titleIs: '君たちはどう生きるか', creator: '吉野', requests: 1),
  _Case('嫌われる勇気', titleIs: '嫌われる勇気', creator: '岸見', requests: 1),
  // title and author in one box
  _Case('こころ 夏目漱石', titleIs: 'こころ', creator: '夏目', requests: 1),
  // 齋藤 in the catalogue
  _Case('斎藤孝 声に出して読みたい日本語', title: '声に出して読みたい日本語', creator: '藤孝'),
  _Case('村上春樹', creator: '村上春樹'),
  // kana for a title in kanji
  _Case('ちんもくのはる', titleIs: '沈黙の春', requests: 1),
  _Case('かがみのこじょう', titleIs: 'かがみの孤城', creator: '辻村', requests: 1),
  _Case('ハリーポッター 賢者の石', title: '賢者の石', requests: 1),
  _Case('５２ヘルツのクジラたち', titleIs: '52ヘルツのクジラたち', creator: '町田', requests: 1),
  // the beginning of a title
  _Case('君の膵臓', titleIs: '君の膵臓をたべたい', creator: '住野', requests: 1),
  _Case('Re:ゼロから始める異世界生活 1', title: 'ゼロから始める異世界生活', volume: 1, requests: 1),
  _Case('薬屋のひとりごと 1', titleIs: '薬屋のひとりごと', volume: 1, requests: 1),
  _Case('カフネ', titleIs: 'カフネ', creator: '阿部', requests: 1),
  _Case('イン・ザ・メガチャーチ', titleIs: 'イン・ザ・メガチャーチ', creator: '朝井', requests: 1),
];

void main() {
  setUp(NDLSearchService.resetForTesting);

  final table = <String>[];
  tearDownAll(() {
    // ignore: avoid_print
    print(table.join('\n'));
    if (Platform.environment['NDL_PRINT_REQUESTS'] != null) {
      // ignore: avoid_print
      print('REQUESTS ${jsonEncode(_allRequested.toList())}');
    }
  });

  for (final c in _cases) {
    test('finds the book for ${c.query}', () async {
      final fixtures = _Fixtures();
      final search = await fixtures.service.searchBooks(query: c.query);

      expect(fixtures.missing, isEmpty,
          reason: 'requests that were not recorded');
      expect(search, isNotNull);
      final rank = search!.items.indexWhere((s) => c.matches(s.result)) + 1;
      table.add('${c.query}\t${rank == 0 ? '-' : rank}\t'
          '${fixtures.requested.length} requests\t'
          '${search.items.take(3).map((s) => '${s.result.title} ${s.result.volume ?? ''} ${s.score.round()}').join(' | ')}');

      expect(rank, isNot(0), reason: 'not found');
      expect(rank, 1);
      if (c.requests != null) {
        expect(fixtures.requested.length, c.requests);
      }
    });
  }

  test('a title too common to rank asks for the author or the volume',
      () async {
    final fixtures = _Fixtures();
    final search = await fixtures.service.searchBooks(query: '国宝');

    expect(fixtures.missing, isEmpty);
    expect(search!.truncated, isTrue);
    // no guess at an author called 国宝 (鎌倉国宝館)
    expect(fixtures.requested, [
      {'title': '国宝'},
    ]);
  });

  test('a typo the parts of the title can find', () async {
    final fixtures = _Fixtures();
    final search = await fixtures.service.searchBooks(query: 'ノルウェーの森');

    // ノルウェーの森の猫 starts the same: the user searches loosely from the
    // end of the list
    expect(fixtures.missing, isEmpty);
    expect(search!.items, isNotEmpty);

    final loosely = await _Fixtures()
        .service
        .searchBooks(query: 'ノルウェーの森', mode: NDLSearchMode.fuzzy);
    expect(
      loosely!.items.take(5).map((s) => s.result.title),
      contains('ノルウェイの森'),
    );
  });

  test('the title chip searches titles only', () async {
    final fixtures = _Fixtures();
    await fixtures.service
        .searchBooks(query: '村上春樹', mode: NDLSearchMode.title);
    expect(fixtures.requested.every((p) => p.keys.single == 'title'), isTrue);
  });

  test('the author chip searches authors only', () async {
    final fixtures = _Fixtures();
    final search = await fixtures.service
        .searchBooks(query: '村上春樹', mode: NDLSearchMode.author);
    expect(fixtures.requested, [
      {'creator': '村上春樹'},
    ]);
    expect(search!.next?.creator, '村上春樹');
  });

  test('scrolling down asks for the next 100 of the same request', () async {
    final requested = <Uri>[];
    final service = NDLSearchService(
      client: MockClient((request) async {
        requested.add(request.url);
        return http.Response.bytes(
          gzip.decode(File('$_dir/r00.xml.gz').readAsBytesSync()),
          200,
        );
      }),
      minSpacing: Duration.zero,
    );
    await service.searchMore(
      query: 'カフネ',
      params: const NDLSearchParams(title: 'カフネ'),
      block: 3,
    );
    expect(requested.single.queryParameters['idx'], '201');
    expect(requested.single.queryParameters['cnt'], '100');
    expect(requested.single.queryParameters['title'], 'カフネ');
  });
}
