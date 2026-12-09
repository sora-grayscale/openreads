import 'package:openreads/model/book.dart';
import 'package:openreads/core/constants/enums/book_status.dart';

// Tags with a meaning in Openreads JA. They are kept as tags, so they are
// in backups and CSV files of Openreads and can be filtered like any tag.

/// A book that is wanted but not owned yet (with the status "for later")
const wantTag = 'ほしい';

/// A series that is complete, on any of its volumes
const completedTag = '完結';

/// A manga, added when NDL Search says so
const mangaTag = 'マンガ';

/// A book never put on the reading card shared with friends
const privateTag = '非公開';

const _separator = '|||||';

List<String> tagsOf(Book book) {
  final tags = book.tags;
  if (tags == null || tags.isEmpty) return const [];
  return tags.split(_separator);
}

bool hasTag(Book book, String tag) => tagsOf(book).contains(tag);

/// The tags of the book with the tag added or removed, null for no tags
String? tagsWith(Book book, String tag, {required bool added}) {
  final tags = tagsOf(book).where((e) => e != tag).toList();
  if (added) tags.add(tag);
  return joinTags(tags);
}

/// The tags as kept in the database, null for no tags
String? joinTags(List<String> tags) =>
    tags.isNotEmpty ? tags.join(_separator) : null;

/// Default tags of a new book, with [mangaTag] for a manga
/// and [wantTag] for a wanted book
String? newBookTags(
  List<String> defaultTags, {
  required bool isManga,
  bool wanted = false,
}) {
  final tags = [
    ...defaultTags,
    if (isManga && !defaultTags.contains(mangaTag)) mangaTag,
    if (wanted && !defaultTags.contains(wantTag)) wantTag,
  ];
  return joinTags(tags);
}

/// The tags of a book with the default tags added, e.g. to keep マンガ
String? withDefaultTags(String? tags, List<String> defaultTags) {
  final list =
      tags != null && tags.isNotEmpty ? tags.split(_separator) : <String>[];
  return joinTags([
    ...list,
    ...defaultTags.where((e) => !list.contains(e)),
  ]);
}

/// The book without [wantTag] if it isn't to read later any more,
/// e.g. it's being read, so it was bought
Book withoutWantIfNotForLater(Book book) {
  if (book.status == BookStatus.forLater || !hasTag(book, wantTag)) {
    return book;
  }
  final changed = book.copyWith();
  changed.tags = tagsWith(book, wantTag, added: false);
  return changed;
}

/// A wanted book that has been bought, it's to be read now (積読)
Book boughtBook(Book book, DateTime now) {
  final bought = book.copyWith(dateModified: now);
  bought.tags = tagsWith(book, wantTag, added: false);
  return bought;
}
