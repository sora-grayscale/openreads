import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/helpers/series_parser.dart';

SeriesInfo _parse(String title, {String? subtitle, String author = '著者'}) =>
    parseSeriesInfo(title: title, subtitle: subtitle, author: author);

void main() {
  group('finds the volume', () {
    final cases = <String, List<Object>>{
      // title: [base title, volume]
      'One piece 巻1': ['One piece', 1],
      'ONE PIECE 100': ['ONE PIECE', 100],
      '鬼滅の刃 23': ['鬼滅の刃', 23],
      '鬼滅の刃23': ['鬼滅の刃', 23],
      'ハイキュー!! 10巻': ['ハイキュー!!', 10],
      '銀の匙 第3巻': ['銀の匙', 3],
      '進撃の巨人(1)': ['進撃の巨人', 1],
      '進撃の巨人（１）': ['進撃の巨人', 1],
      '進撃の巨人 (1) (講談社コミックス)': ['進撃の巨人', 1],
      'Monster vol.5': ['Monster', 5],
      '宝石の国 10.5': ['宝石の国', 10.5],
      '三国志 第三巻': ['三国志', 3],
      '3月のライオン 17': ['3月のライオン', 17],
      'ゴルゴ13 2': ['ゴルゴ13', 2],
      'ノルウェイの森 上': ['ノルウェイの森', 1],
      'ノルウェイの森 下': ['ノルウェイの森', 3],
      '1Q84 BOOK1(前編)': ['1Q84 BOOK1', 1],
      '海辺のカフカ 上巻': ['海辺のカフカ', 1],
      '風の谷のナウシカ (下巻)': ['風の谷のナウシカ', 3],
      'ドラゴンボール 完全版 1': ['ドラゴンボール 完全版', 1],
      'ドラゴンボール 1 新装版': ['ドラゴンボール 新装版', 1],
      'ドラゴンボール 1 (限定版)': ['ドラゴンボール', 1],
    };

    cases.forEach((title, expected) {
      test(title, () {
        final info = _parse(title);
        expect(info.baseTitle, expected[0]);
        expect(info.volume, (expected[1] as num).toDouble());
        expect(info.seriesKey, isNotNull);
      });
    });
  });

  group('does not take numbers that are part of the title', () {
    for (final title in [
      '1984',
      '20世紀少年',
      '3月のライオン',
      'ブレードランナー 2049',
      'PS5',
      'Area51',
      '坂の上の雲',
      '天下',
      '本格ミステリの本流',
      '容疑者Xの献身',
      'ガンダム0083',
      '年鑑 (2019)',
      'ドラゴンボール 全42巻',
      '三国志 全三巻',
      '三国志 全十二巻',
      '戦後編',
    ]) {
      test(title, () {
        final info = _parse(title);
        expect(info.volume, null);
        expect(info.seriesKey, null);
        expect(info.baseTitle, title);
      });
    }
  });

  group('reads the volume from the subtitle', () {
    test('as NDL Search adds it', () {
      final info = _parse('One piece', subtitle: '巻1');
      expect(info.baseTitle, 'One piece');
      expect(info.volume, 1);
    });

    test('after the subtitle', () {
      expect(_parse('One piece', subtitle: '東の海編 巻3').volume, 3);
      expect(_parse('One piece', subtitle: '東の海編 3').volume, 3);
    });

    test('at the start of the subtitle', () {
      expect(_parse('One piece', subtitle: '巻1 ROMANCE DAWN').volume, 1);
      expect(_parse('銀の匙', subtitle: '第2巻 夏').volume, 2);
    });

    test('as the whole subtitle', () {
      expect(_parse('ノルウェイの森', subtitle: '上').volume, 1);
      expect(_parse('ノルウェイの森', subtitle: '(2)').volume, 2);
    });

    test('from the title first', () {
      final info = _parse('ONE PIECE 1', subtitle: 'ROMANCE DAWN 2');
      expect(info.baseTitle, 'ONE PIECE');
      expect(info.volume, 1);
    });

    test('but not from other subtitles', () {
      expect(_parse('ブレードランナー', subtitle: '2049').volume, null);
      expect(
        _parse('本格ミステリの本流', subtitle: '本格ミステリ大賞20年を読み解く : 2001-2020').volume,
        null,
      );
      expect(_parse('本', subtitle: '100の方法').volume, null);
    });
  });

  group('series key', () {
    test('is the same for NDL Search and openBD records', () {
      final ndl = _parse('One piece', subtitle: '巻1', author: '尾田栄一郎');
      final openBD = _parse('One piece 巻2', author: '尾田栄一郎');
      expect(ndl.seriesKey, openBD.seriesKey);
    });

    test('ignores width, case, spaces and the other authors', () {
      expect(
        _parse('ＯＮＥ　ＰＩＥＣＥ　１', author: '尾田栄一郎').seriesKey,
        _parse('One Piece 2', author: '尾田栄一郎, 誰か').seriesKey,
      );
    });

    test('tells apart series by different authors', () {
      expect(
        _parse('三国志 1', author: '吉川英治').seriesKey,
        isNot(_parse('三国志 2', author: '横山光輝').seriesKey),
      );
    });
  });

  test('firstAuthor drops the role', () {
    expect(firstAuthor('諫山創 著'), '諫山創');
    expect(firstAuthor('稲垣理一郎 原作, Boichi 作画'), '稲垣理一郎');
    expect(firstAuthor('J・K・ローリング'), 'J・K・ローリング');
    expect(firstAuthor('遠藤周作'), '遠藤周作');
  });
}
