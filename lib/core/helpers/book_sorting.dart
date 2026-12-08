import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/model/book.dart';

/// Sorts by title with volumes in order (1, 2, …, 10), e.g. "One piece 巻2"
/// before "One piece 巻10". The keys are made once per book, not once per
/// comparison, because there can be thousands of books.
class TitleSortKey implements Comparable<TitleSortKey> {
  TitleSortKey(Book book, bool ignoreArticles)
      : base = getTitleSortKey(book.seriesInfo.baseTitle, ignoreArticles),
        volume = book.seriesInfo.volume,
        full = getTitleSortKey(book.title, ignoreArticles);

  final String base;
  final double? volume;
  final String full;

  @override
  int compareTo(TitleSortKey other) {
    final byBase = base.compareTo(other.base);
    if (byBase != 0) return byBase;

    // a book without a volume first, e.g. a guide to the series
    final otherVolume = other.volume;
    if (volume != otherVolume) {
      if (volume == null) return -1;
      if (otherVolume == null) return 1;
      return volume!.compareTo(otherVolume);
    }

    return full.compareTo(other.full);
  }
}

Map<Book, TitleSortKey> titleSortKeys(List<Book> books, bool ignoreArticles) {
  final keys = Map<Book, TitleSortKey>.identity();
  for (final book in books) {
    keys[book] = TitleSortKey(book, ignoreArticles);
  }
  return keys;
}
