import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/helpers/shared_book_text.dart';

void main() {
  group('parseSharedText', () {
    test('an Amazon page with the ISBN-10 as ASIN', () {
      final book = parseSharedText(
        'https://www.amazon.co.jp/%E6%8E%A8%E3%81%97%E3%80%81%E7%87%83%E3%82%86-%E6%B2%B3%E5%87%BA%E6%96%87%E5%BA%AB-%E5%AE%87%E4%BD%90%E8%A6%8B%E3%82%8A%E3%82%93/dp/4309418007/ref=sr_1_1',
      );
      expect(book.isbn, '9784309418001');
      expect(book.title, '推し、燃ゆ 河出文庫 宇佐見りん');
      expect(book.shortLink, null);
    });

    test('the title of the Amazon app share text', () {
      final book = parseSharedText(
        'Amazon.co.jp: 推し、燃ゆ (河出文庫) : 宇佐見りん: 本 https://amzn.asia/d/abcDEF1',
      );
      expect(book.title, '推し、燃ゆ');
      expect(book.shortLink, Uri.parse('https://amzn.asia/d/abcDEF1'));
      expect(book.isbn, null);
    });

    test('a page title from a browser', () {
      final book = parseSharedText(
        'https://www.amazon.co.jp/dp/B08XYZ1234',
        subject: '推し、燃ゆ (河出文庫) | 宇佐見 りん |本 | 通販 | Amazon',
      );
      expect(book.title, '推し、燃ゆ');
      expect(book.isbn, null);
    });

    test('「…」をAmazonでチェック', () {
      final book = parseSharedText(
        '「かがみの孤城 上 (ポプラ文庫)」をAmazonでチェック！ https://amzn.asia/d/0aBcDeF',
      );
      expect(book.title, 'かがみの孤城 上');
    });

    test('the description of an Amazon page', () {
      final book = parseSharedText(
        'Amazonで宇佐見りんの推し、燃ゆ (河出文庫)。アマゾンならポイント還元本が多数。',
      );
      expect(book.title, '推し、燃ゆ 宇佐見りん');
    });

    test('a Kindle book', () {
      final book = parseSharedText(
        '推し、燃ゆ (河出文庫) eBook : 宇佐見りん : Kindleストア https://amzn.asia/d/xyz',
      );
      expect(book.title, '推し、燃ゆ');
      expect(book.isbn, null);
    });

    test('an ISBN-13 in the text, with hyphens or full-width', () {
      expect(parseSharedText('ISBN978-4-309-41800-1').isbn, '9784309418001');
      expect(parseSharedText('９７８４３０９４１８００１').isbn, '9784309418001');
      // a wrong check digit isn't an ISBN
      expect(parseSharedText('9784309418002 ').isbn, null);
    });

    test('just a title', () {
      expect(parseSharedText('  舟を編む  ').title, '舟を編む');
    });

    test('nothing about a book', () {
      expect(parseSharedText('   ').isEmpty, isTrue);
      expect(parseSharedText('https://example.com/').isEmpty, isTrue);
    });

    test('Re: in a title is not where the title ends', () {
      expect(parseSharedText('Re:ゼロから始める異世界生活 1').title, 'Re:ゼロから始める異世界生活 1');
    });

    test('words shared with a link are not a title', () {
      expect(parseSharedText('Amazonでこの商品をチェック！ https://amzn.asia/d/abc').title,
          isNull);
      expect(
          parseSharedText('Check this out! https://a.co/d/abc').title, isNull);
      expect(
        parseSharedText('https://amzn.asia/d/abc', subject: 'Amazon.co.jp')
            .title,
        isNull,
      );
    });

    test('a title the store shared comes before the one in the address', () {
      final book = parseSharedText(
        'https://www.amazon.co.jp/%E6%8E%A8%E3%81%97%E3%80%81%E7%87%83%E3%82%86-%E5%AE%87%E4%BD%90%E8%A6%8B-%E3%82%8A%E3%82%93/dp/4309418007',
        subject: '推し、燃ゆ (河出文庫) | 宇佐見 りん |本 | 通販 | Amazon',
      );
      expect(book.title, '推し、燃ゆ');
      expect(book.isbn, '9784309418001');
      // and stays after a short link is resolved
      final resolved = withAmazonPage(
        parseSharedText(
          'Amazon.co.jp: 推し、燃ゆ (河出文庫): 宇佐見りん: 本 https://amzn.asia/d/x',
        ),
        Uri.parse('https://www.amazon.co.jp/%E3%81%82-%E3%81%84/dp/4309418007'),
      );
      expect(resolved.title, '推し、燃ゆ');
      expect(resolved.isbn, '9784309418001');
    });

    test('Amazon.co.jp: without a space before the colon', () {
      expect(
        parseSharedText('Amazon.co.jp: 推し、燃ゆ (河出文庫): 宇佐見りん: 本').title,
        '推し、燃ゆ',
      );
      expect(
        parseSharedText('Amazon.co.jp: Re:ゼロから始める異世界生活 1 (MF文庫J) : 長月達平: 本')
            .title,
        'Re:ゼロから始める異世界生活 1',
      );
    });

    test('a page title that starts with Amazon', () {
      expect(
        parseSharedText('Amazon | 推し、燃ゆ (河出文庫) | 宇佐見 りん | 本 | 通販').title,
        '推し、燃ゆ',
      );
    });

    test('an ISBN in the address of another store', () {
      final book = parseSharedText(
        '推し、燃ゆ / 宇佐見 りん【著】 - 紀伊國屋書店ウェブストア '
        'https://www.kinokuniya.co.jp/f/dsg-01-9784309418001',
      );
      expect(book.isbn, '9784309418001');
      expect(book.title, '推し、燃ゆ');
    });

    test('a long text is cut', () {
      final book = parseSharedText('あ' * 5000);
      expect(book.title, isNull);
    });
  });

  group('Amazon addresses', () {
    test('short links only over https on Amazon hosts', () {
      expect(isAmazonShortLink(Uri.parse('https://amzn.asia/d/abc')), isTrue);
      expect(isAmazonShortLink(Uri.parse('https://amzn.to/abc')), isTrue);
      expect(isAmazonShortLink(Uri.parse('http://amzn.asia/d/abc')), isFalse);
      expect(isAmazonShortLink(Uri.parse('https://amzn.asia.evil.example/d/a')),
          isFalse);
    });

    test('the ISBN of the pages a short link leads to', () {
      expect(
        isbnOfAmazonPage(Uri.parse('https://www.amazon.co.jp/dp/4309418007')),
        '9784309418001',
      );
      expect(
        isbnOfAmazonPage(
            Uri.parse('https://www.amazon.co.jp/gp/product/4309418007?psc=1')),
        '9784309418001',
      );
      expect(
        isbnOfAmazonPage(Uri.parse('https://www.amazon.co.jp/dp/B08XYZ1234')),
        null,
      );
      expect(
        isbnOfAmazonPage(
            Uri.parse('https://amazon.co.jp.evil.example/dp/4309418007')),
        null,
      );
    });

    test('withAmazonPage adds the ISBN and the title', () {
      final book = withAmazonPage(
        const SharedBook(title: 'これ読みたい'),
        Uri.parse(
            'https://www.amazon.co.jp/%E8%88%9F%E3%82%92%E7%B7%A8%E3%82%80-%E5%85%89%E6%96%87%E7%A4%BE%E6%96%87%E5%BA%AB/dp/4334768806'),
      );
      expect(book.isbn, '9784334768805');
      expect(book.title, '舟を編む 光文社文庫');
    });
  });
}
