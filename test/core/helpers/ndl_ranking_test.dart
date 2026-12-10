import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/helpers/ndl_ranking.dart';
import 'package:openreads/core/helpers/search_text.dart';
import 'package:openreads/model/ndl_search_result.dart';

// The order the ranking gives, not its numbers

NDLSearchResult _book(
  String title, {
  String? reading,
  List<String> creators = const ['著者'],
  String? volume,
  String? edition,
  String? series,
  bool isbn = true,
  bool subtitle = false,
  int year = 2020,
  bool manga = false,
}) =>
    NDLSearchResult(
      title: title,
      authors: creators,
      titleReading: reading,
      creatorKeys: creators,
      creatorSurname: creators.isEmpty ? null : creators.first,
      volume: volume,
      edition: edition,
      series: series,
      hasSubtitle: subtitle,
      isbn: isbn ? '978${title.hashCode.abs() % 10000000000}' : null,
      publicationYear: year,
      isManga: manga,
    );

List<String> _order(List<NDLSearchResult> books, String query) =>
    rankNDLResults(books, SearchQuery.parse(query))
        .map((s) => [s.result.title, s.result.volume, s.result.edition]
            .whereType<String>()
            .join(' '))
        .toList();

void main() {
  test('the exact title before titles that have it', () {
    expect(
      _order([
        _book('イカ・フネ釣り', reading: 'イカ フネズリ'),
        _book('カフネの話'),
        _book('カフネ', reading: 'カフネ'),
      ], 'カフネ')
          .first,
      'カフネ',
    );
  });

  test('the volume asked for before the others', () {
    expect(
      _order([
        _book('薬屋のひとりごと', volume: '2'),
        _book('薬屋のひとりごと', volume: '1'),
        _book('薬屋のひとりごと', volume: '10'),
      ], '薬屋のひとりごと 10')
          .first,
      '薬屋のひとりごと 10',
    );
  });

  test('volumes in order, 上 before 下', () {
    expect(
      _order([
        _book('ノルウェイの森', volume: '下', creators: ['村上春樹']),
        _book('ノルウェイの森', volume: '上', creators: ['村上春樹']),
      ], 'ノルウェイの森'),
      ['ノルウェイの森 上', 'ノルウェイの森 下'],
    );
  });

  test('large print and audio after the usual edition', () {
    expect(
      _order([
        _book('こころ', edition: '大活字版', creators: ['夏目漱石']),
        _book('こころ', series: '朗読CD', creators: ['夏目漱石'], year: 2023),
        _book('こころ', creators: ['夏目漱石'], year: 1990),
      ], 'こころ')
          .first,
      'こころ',
    );
  });

  test('a book with stickers after the regular one', () {
    expect(
      _order([
        _book('葬送のフリーレン', volume: 'Vol. 13', edition: 'ステッカー付き特装版'),
        _book('葬送のフリーレン', volume: 'Vol. 13'),
      ], '葬送のフリーレン 13')
          .first,
      '葬送のフリーレン Vol. 13',
    );
  });

  test('an author search finds books by the author, not about them', () {
    final ranked = rankNDLResults([
      _book('村上春樹を読み解く', creators: ['研究会']),
      _book('一人称単数', creators: ['村上春樹']),
    ], SearchQuery.parse('村上春樹'));
    expect(ranked.first.result.title, '一人称単数');
    expect(ranked.first.kind, NDLMatchKind.creator);
    // a name in the middle of a creator is not the author
    expect(
      scoreNDLResult(
              _book('本', creators: ['村上春樹研究会']), SearchQuery.parse('村上春樹'))
          .kind,
      isNot(NDLMatchKind.creator),
    );
  });

  test('a book about an author after the author\'s own books', () {
    final books = [
      _book('宮部みゆき', creators: ['鼎書房']),
      for (var i = 0; i < 10; i++) _book('作品$i', creators: ['宮部みゆき']),
    ];
    expect(_order(books, '宮部みゆき').first, isNot('宮部みゆき'));
  });

  test('a story named after a person before the person\'s own books', () {
    final books = [
      for (final v in ['1', '2', '3', '4'])
        _book('宮本武蔵', creators: ['吉川英治'], volume: v),
      _book('宮本武蔵', creators: ['司馬遼太郎']),
      for (var i = 0; i < 4; i++) _book('五輪書$i', creators: ['宮本武蔵']),
    ];
    expect(_order(books, '宮本武蔵').first, startsWith('宮本武蔵'));
  });

  test('title and author together', () {
    expect(
      _order([
        _book('こころの処方箋', creators: ['河合隼雄']),
        _book('こころ', creators: ['夏目漱石']),
        _book('こころ', creators: ['姜尚中'], year: 2023),
      ], 'こころ 夏目漱石')
          .first,
      'こころ',
    );
    final ranked = rankNDLResults([
      _book('こころ', creators: ['姜尚中'], year: 2023),
      _book('こころ', creators: ['夏目漱石']),
    ], SearchQuery.parse('夏目漱石 こころ'));
    expect(ranked.first.result.creatorKeys, ['夏目漱石']);
  });

  test('a number in the title stays exact', () {
    final ranked = rankNDLResults([
      _book('アポロ13号', volume: null),
      _book('アポロ13', volume: null),
    ], SearchQuery.parse('アポロ 13'));
    expect(ranked.first.result.title, 'アポロ13');
    expect(hasStrongMatch(ranked, SearchQuery.parse('アポロ 13')), isTrue);
  });

  test('kana for a title in kanji', () {
    expect(
      _order([
        _book('沈黙の艦隊', reading: 'チンモク ノ カンタイ'),
        _book('沈黙の春', reading: 'チンモク ノ ハル'),
      ], 'ちんもくのはる')
          .first,
      '沈黙の春',
    );
  });

  test('books without an ISBN after books with one', () {
    final ranked = rankNDLResults([
      _book('嫌われる勇気', isbn: false),
      _book('嫌われる勇気'),
    ], SearchQuery.parse('嫌われる勇気'));
    expect(ranked.first.result.isbn, isNotNull);
  });

  test('a large print edition is not a strong match', () {
    final ranked = rankNDLResults([
      _book('こころ', edition: '大活字版'),
    ], SearchQuery.parse('こころ'));
    expect(hasStrongMatch(ranked, SearchQuery.parse('こころ')), isFalse);
  });

  test('the order does not depend on the order of the results', () {
    final books = [
      for (var i = 0; i < 12; i++)
        _book(i.isEven ? 'カフネ' : 'カフネの話',
            volume: '${i % 4}', year: 2000 + i % 5),
    ];
    final a = _order(books, 'カフネ');
    final b = _order(books.reversed.toList(), 'カフネ');
    expect(a, b);
  });

  test('the novel before its manga of the same title', () {
    expect(
      _order([
        _book('舟を編む',
            volume: '上巻', creators: ['雲田はるこ'], manga: true, year: 2017),
        _book('舟を編む',
            volume: '下巻', creators: ['雲田はるこ'], manga: true, year: 2017),
        _book('舟を編む', creators: ['三浦しをん'], year: 2011),
      ], '舟を編む')
          .first,
      '舟を編む',
    );
  });
}
