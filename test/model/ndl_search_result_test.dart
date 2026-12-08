import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/model/ndl_search_result.dart';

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
}
