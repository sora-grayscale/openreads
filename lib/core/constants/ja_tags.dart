import 'package:openreads/model/book.dart';

// Tags with a meaning in Openreads JA. They are kept as tags, so they are
// in backups and CSV files of Openreads and can be filtered like any tag.

/// A book that is wanted but not owned yet (with the status "for later")
const wantTag = 'ほしい';

/// A series that is complete, on any of its volumes
const completedTag = '完結';

/// A manga, added when NDL Search says so
const mangaTag = 'マンガ';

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
String? newBookTags(List<String> defaultTags, {required bool isManga}) {
  final tags = [
    ...defaultTags,
    if (isManga && !defaultTags.contains(mangaTag)) mangaTag,
  ];
  return tags.isNotEmpty ? tags.join(_separator) : null;
}
