import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/helpers/series_parser.dart';
import 'package:openreads/model/book.dart';

/// Katakana to hiragana, lowercase, without spaces, so "トキノニジ",
/// "ときのにじ" and "トキ ノ ニジ" are the same
String kanaFold(String text) {
  final buffer = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    if (rune >= 0x30A1 && rune <= 0x30F6) {
      buffer.writeCharCode(rune - 0x60);
    } else if (rune != 0x20 && rune != 0x3000 && rune != 0x09) {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// Sorts by title with volumes in order (1, 2, …, 10), e.g. "One piece 巻2"
/// before "One piece 巻10", and by the reading of Japanese titles
/// (五十音順). The keys are made once per book, not once per comparison,
/// because there can be thousands of books.
class TitleSortKey implements Comparable<TitleSortKey> {
  TitleSortKey(Book book, bool ignoreArticles, {String? reading})
      : base = kanaFold(
          getTitleSortKey(reading ?? book.seriesInfo.baseTitle, ignoreArticles),
        ),
        title = kanaFold(
          getTitleSortKey(book.seriesInfo.baseTitle, ignoreArticles),
        ),
        volume = book.seriesInfo.volume,
        full = getTitleSortKey(book.title, ignoreArticles);

  final String base;
  // different titles with the same reading aren't mixed
  final String title;
  final double? volume;
  final String full;

  @override
  int compareTo(TitleSortKey other) {
    final byBase = base.compareTo(other.base);
    if (byBase != 0) return byBase;

    final byTitle = title.compareTo(other.title);
    if (byTitle != 0) return byTitle;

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

// the reading is of the title, which can be another one than the series
// set by hand
bool _readingIsOfSeries(Book book) {
  if (book.seriesName == null) return true;

  final parsed = parseSeriesInfo(
    title: book.title,
    subtitle: book.subtitle,
    author: book.author,
  );
  return seriesKeyOf(parsed.baseTitle, book.author) ==
      book.seriesInfo.seriesKey;
}

Map<Book, TitleSortKey> titleSortKeys(List<Book> books, bool ignoreArticles) {
  final groups = Map<Book, String>.identity();
  final normalized = <String, String>{};
  for (final book in books) {
    groups[book] = book.seriesInfo.seriesKey ??
        normalized.putIfAbsent(
            book.title, () => normalizeForSearch(book.title));
  }

  // a reading of one volume is used for the volumes added without one,
  // so they stay together
  final readings = <String, String>{};
  for (final book in books) {
    final reading = book.titleReading;
    if (reading != null && reading.isNotEmpty && _readingIsOfSeries(book)) {
      readings.putIfAbsent(groups[book]!, () => reading);
    }
  }

  final keys = Map<Book, TitleSortKey>.identity();
  for (final book in books) {
    keys[book] = TitleSortKey(
      book,
      ignoreArticles,
      reading: readings[groups[book]!],
    );
  }
  return keys;
}

/// The reading of the author, or the author, e.g. for "東野圭吾" (with or
/// without a reading) "ひがしのけいご"
Map<Book, String> authorSortKeys(List<Book> books) {
  final normalized = <String, String>{};
  String normalize(String author) =>
      normalized.putIfAbsent(author, () => normalizeForSearch(author));

  final readings = <String, String>{};
  for (final book in books) {
    final reading = book.authorReading;
    if (reading != null && reading.isNotEmpty) {
      readings.putIfAbsent(normalize(book.author), () => reading);
    }
  }

  final keys = Map<Book, String>.identity();
  for (final book in books) {
    final author = normalize(book.author);
    // authors with the same reading (e.g. 河合 and 川井) aren't mixed
    keys[book] = '${kanaFold(readings[author] ?? author)}\u0000$author';
  }
  return keys;
}

/// The release date ("2024-10-15", "2024-10") if it's of the publication
/// year, which can be edited, or else the year ("2024")
String releaseDateOf(Book book) {
  final year = book.publicationYear?.toString() ?? '';
  final date = book.publicationDate;
  return date != null && year.isNotEmpty && date.startsWith(year) ? date : year;
}
