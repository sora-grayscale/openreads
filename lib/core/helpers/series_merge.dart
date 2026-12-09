import 'package:openreads/core/helpers/series_grouping.dart';
import 'package:openreads/core/helpers/series_parser.dart';
import 'package:openreads/model/book.dart';

/// The names of the series in the library, for suggestions
List<String> seriesNames(Iterable<Book> library) {
  final names = <String>{
    for (final group in findSeries(library).values) group.title,
    for (final book in library)
      if (book.seriesName != null) book.seriesName!,
  };
  return names.toList()..sort();
}

/// The series name to suggest for the books, e.g. of the series most of
/// them are in
String suggestedSeriesName(List<Book> books) {
  final counts = <String, int>{};
  for (final book in books) {
    final name = book.seriesName ?? book.seriesInfo.baseTitle;
    counts[name] = (counts[name] ?? 0) + 1;
  }
  final names = counts.keys.toList()
    ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
  return names.isNotEmpty ? names.first : '';
}

/// The author the books need to be in the series [name] with the books of
/// the library already in it, null if their authors are already the same
String? authorToAlign(String name, List<Book> books, Iterable<Book> library) {
  final ids = books.map((e) => e.id).toSet();

  // the books already in the series come first
  final inSeries = library
      .where((e) =>
          !ids.contains(e.id) &&
          e.seriesInfo.seriesKey == seriesKeyOf(name, e.author) &&
          _keyOfName(e.seriesInfo.baseTitle) == _keyOfName(name))
      .toList();
  final candidates = [...inSeries, ...books];
  if (candidates.isEmpty) return null;

  final counts = <String, int>{};
  for (final book in inSeries.isNotEmpty ? inSeries : books) {
    counts[book.author] = (counts[book.author] ?? 0) + 1;
  }
  final author = (counts.keys.toList()
        ..sort((a, b) => counts[b]!.compareTo(counts[a]!)))
      .first;

  final key = seriesKeyOf(name, author);
  final differ = candidates.any((e) => seriesKeyOf(name, e.author) != key);
  return differ ? author : null;
}

/// The books with the series name set, and the author changed if given
List<Book> groupedIntoSeries(
  String name,
  List<Book> books, {
  String? author,
  required DateTime now,
}) {
  return [
    for (final book in books)
      _withAuthor(book, author, now).withSeries(
        name: name,
        volume: book.seriesVolume,
      ),
  ];
}

Book _withAuthor(Book book, String? author, DateTime now) {
  final changed = book.copyWith(dateModified: now);
  if (author != null && author != book.author) {
    changed.author = author;
    // the reading is of the old author
    changed.authorReading = null;
  }
  return changed;
}

// the series part of the key, without the author
String _keyOfName(String name) => seriesKeyOf(name, '');
