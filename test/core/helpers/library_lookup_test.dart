import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/helpers/library_lookup.dart';
import 'package:openreads/model/book.dart';

Book _book(int? id, String title, {String? isbn, String author = '尾田栄一郎'}) =>
    Book(
      id: id,
      title: title,
      author: author,
      isbn: isbn,
      status: BookStatus.read,
      readings: [],
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

void main() {
  final library = [
    _book(1, 'One piece 巻1', isbn: '9784088725093'),
    _book(2, 'One piece 巻2'),
    _book(3, '容疑者Xの献身', author: '東野圭吾', isbn: '4-16-323860-X'),
  ];

  group('findDuplicates', () {
    test('finds the same ISBN written differently', () {
      expect(
        findDuplicates(
                _book(null, 'ONE PIECE 1', isbn: '4-08-872509-3'), library)
            .map((e) => e.id),
        [1],
      );
    });

    test('finds the same volume of a series', () {
      expect(
        findDuplicates(_book(null, 'One piece', isbn: null), library),
        isEmpty,
      );
      expect(
        findDuplicates(_book(null, 'ONE PIECE 2'), library).map((e) => e.id),
        [2],
      );
    });

    test('does not find the book itself or other volumes', () {
      expect(findDuplicates(library[0], library), isEmpty);
      expect(findDuplicates(_book(null, 'One piece 巻3'), library), isEmpty);
    });
  });

  test('findByISBN', () {
    expect(findByISBN('9784163238609', library).map((e) => e.id), [3]);
    expect(findByISBN('9784000000000', library), isEmpty);
    expect(findByISBN('', library), isEmpty);
  });
}
