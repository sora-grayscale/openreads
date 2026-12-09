import 'package:flutter/foundation.dart';
import 'package:openreads/core/helpers/new_volumes.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/resources/ndl_search_service.dart';

/// Looks for the next volumes of the series that aren't complete.
/// It lives as long as the app, so a check goes on when the page is left,
/// and only one check runs at a time (NDL Search limits simultaneous
/// requests).
class NewVolumesChecker extends ChangeNotifier {
  NewVolumesChecker._();

  static final instance = NewVolumesChecker._();

  // NDL Search can take long for each series
  static const maxSeries = 30;

  bool checking = false;
  bool checked = false;
  bool failed = false;
  int done = 0;
  int total = 0;
  final found = <MapEntry<SeriesToCheck, NDLSearchResult>>[];

  Future<void> check(Future<List<Book>> library) async {
    if (checking) return;
    checking = true;
    checked = false;
    failed = false;
    done = 0;
    total = 0;
    found.clear();
    notifyListeners();

    try {
      final series = seriesToCheck(await library).take(maxSeries).toList();
      total = series.length;
      notifyListeners();

      final service = NDLSearchService();
      for (final item in series) {
        final results = await service.searchSince(
          title: item.title,
          creator: item.author,
          from: item.from,
        );
        // e.g. offline or too many requests, the next ones would fail too
        if (results == null) {
          failed = true;
          break;
        }

        final next = findNextVolume(item, results);
        if (next != null) found.add(MapEntry(item, next));
        done++;
        notifyListeners();
      }
    } finally {
      checking = false;
      checked = true;
      notifyListeners();
    }
  }

  /// After the book was added from a result
  void remove(MapEntry<SeriesToCheck, NDLSearchResult> entry) {
    found.remove(entry);
    notifyListeners();
  }
}
