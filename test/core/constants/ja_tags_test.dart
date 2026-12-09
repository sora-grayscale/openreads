import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/constants/enums/enums.dart';
import 'package:openreads/core/constants/ja_tags.dart';
import 'package:openreads/model/book.dart';

Book _book(String? tags) => Book(
      title: 't',
      author: 'a',
      tags: tags,
      status: BookStatus.forLater,
      readings: [],
      dateAdded: DateTime(2026),
      dateModified: DateTime(2026),
    );

void main() {
  test('tagsWith adds and removes a tag', () {
    expect(tagsWith(_book(null), wantTag, added: true), 'ほしい');
    expect(tagsWith(_book('a|||||ほしい'), wantTag, added: false), 'a');
    expect(tagsWith(_book('ほしい'), wantTag, added: false), null);
    expect(tagsWith(_book('ほしい'), wantTag, added: true), 'ほしい');
  });

  test('hasTag', () {
    expect(hasTag(_book('a|||||マンガ'), mangaTag), true);
    expect(hasTag(_book(null), mangaTag), false);
    expect(hasTag(_book(''), mangaTag), false);
  });

  test('newBookTags adds the manga tag', () {
    expect(newBookTags(['a'], isManga: true), 'a|||||マンガ');
    expect(newBookTags([], isManga: false), null);
    expect(newBookTags(['マンガ'], isManga: true), 'マンガ');
    expect(newBookTags([], isManga: true, wanted: true), 'マンガ|||||ほしい');
  });

  test('withDefaultTags keeps the tags of the book', () {
    expect(withDefaultTags('マンガ', ['a', 'マンガ']), 'マンガ|||||a');
    expect(withDefaultTags(null, []), null);
  });

  test('a wanted book that is being read is not wanted', () {
    Book book(BookStatus status) => Book(
          title: 't',
          author: 'a',
          status: status,
          tags: 'マンガ|||||ほしい',
          readings: [],
          dateAdded: DateTime(2026),
          dateModified: DateTime(2026),
        );

    expect(withoutWantIfNotForLater(book(BookStatus.inProgress)).tags, 'マンガ');
    expect(
      withoutWantIfNotForLater(book(BookStatus.forLater)).tags,
      'マンガ|||||ほしい',
    );
  });
}
