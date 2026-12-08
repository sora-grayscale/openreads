import 'package:openreads/core/constants/ja_tags.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/model/book.dart';

/// The books finished in the year and month (1-12), each book once.
/// Without a year, all the books; without a month, the whole year.
List<Book> booksFinishedIn(List<Book> books, {int? year, int? month}) {
  if (year == null && month == null) return books;

  return books
      .where((book) => book.readings.any((reading) {
            final date = reading.finishDate;
            return date != null &&
                (year == null || date.year == year) &&
                (month == null || date.month == month);
          }))
      .toList();
}

/// e.g. the authors read the most, with the number of books of each
List<MapEntry<String, int>> topCounts(
  List<Book> books,
  Iterable<String?> Function(Book book) namesOf, {
  int limit = 10,
  bool exact = false,
}) {
  // the first spelling is shown for names that differ only in width or case
  final names = <String, String>{};
  final counts = <String, int>{};
  for (final book in books) {
    final keys = <String>{};
    for (final name in namesOf(book)) {
      final trimmed = name?.trim();
      if (trimmed == null || trimmed.isEmpty) continue;

      final key = exact ? trimmed : normalizeForSearch(trimmed);
      names.putIfAbsent(key, () => trimmed);
      if (keys.add(key)) counts[key] = (counts[key] ?? 0) + 1;
    }
  }

  final keys = counts.keys.toList()
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  return [
    for (final key in keys.take(limit)) MapEntry(names[key]!, counts[key]!),
  ];
}

/// The number of manga (by the tag マンガ) and of the other books
MapEntry<int, int> mangaCount(List<Book> books) {
  final manga = books.where((e) => hasTag(e, mangaTag)).length;
  return MapEntry(manga, books.length - manga);
}
