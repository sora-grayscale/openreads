import 'package:openreads/core/constants/ja_tags.dart';
import 'package:openreads/core/helpers/series_grouping.dart';
import 'package:openreads/core/helpers/series_parser.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ndl_search_result.dart';

/// A series whose next volume can be looked for
class SeriesToCheck {
  SeriesToCheck({
    required this.seriesKey,
    required this.title,
    required this.author,
    required this.latestVolume,
    required this.volumesInLibrary,
    this.from,
  });

  final String seriesKey;
  final String title;

  // the first author, as NDL Search finds books by one name
  final String author;
  final double latestVolume;

  // wanted volumes too, they don't need to be found
  final Set<double> volumesInLibrary;

  // the release month of the latest volume, e.g. "2024-10"
  final String? from;
}

/// The series that aren't complete, with numbered volumes that are owned,
/// the most recently added first
List<SeriesToCheck> seriesToCheck(Iterable<Book> library) {
  final result = <MapEntry<DateTime, SeriesToCheck>>[];

  for (final group in findSeries(library).values) {
    if (SeriesProgress(group.books).completed) continue;

    final owned = group.books
        .where((e) =>
            !hasTag(e, wantTag) &&
            e.seriesInfo.kind == VolumeKind.number &&
            e.seriesInfo.volume != null)
        .toList();
    if (owned.isEmpty) continue;

    owned.sort((a, b) => a.seriesInfo.volume!.compareTo(b.seriesInfo.volume!));
    final latest = owned.last;
    final date = latest.publicationDate;

    result.add(MapEntry(
      group.books
          .map((e) => e.dateAdded)
          .reduce((a, b) => a.isAfter(b) ? a : b),
      SeriesToCheck(
        seriesKey: group.key,
        title: group.title,
        author: firstAuthor(latest.author),
        latestVolume: latest.seriesInfo.volume!,
        volumesInLibrary: group.books
            .map((e) => e.seriesInfo.volume)
            .whereType<double>()
            .toSet(),
        from: date != null && date.length >= 7 ? date.substring(0, 7) : date,
      ),
    ));
  }

  result.sort((a, b) => b.key.compareTo(a.key));
  return result.map((e) => e.value).toList();
}

/// The first volume after the latest one in the library that isn't in it,
/// from the books found
NDLSearchResult? findNextVolume(
  SeriesToCheck series,
  List<NDLSearchResult> found,
) {
  NDLSearchResult? next;
  double? nextVolume;

  for (final result in found) {
    final info = parseSeriesInfo(
      title: result.title,
      subtitle: result.subtitle,
      author: result.authors.join(', '),
    );
    final volume = info.volume;
    if (info.seriesKey != series.seriesKey ||
        info.kind != VolumeKind.number ||
        volume == null ||
        volume <= series.latestVolume ||
        series.volumesInLibrary.contains(volume)) {
      continue;
    }

    if (nextVolume == null || volume < nextVolume) {
      next = result;
      nextVolume = volume;
    }
  }

  return next;
}
