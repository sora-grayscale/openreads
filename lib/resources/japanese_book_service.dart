import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart';
import 'package:openreads/model/ndl_search_result.dart';
import 'package:openreads/model/openbd_result.dart';
import 'package:openreads/resources/ndl_search_service.dart';

/// Looks up Japanese books in openBD (https://openbd.jp), which answers
/// almost at once, but has no page counts and only some covers.
class OpenBDService {
  OpenBDService({
    Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client;

  static const baseUrl = 'https://api.openbd.jp';

  /// Covers of Hanmoto (https://www.hanmoto.com), which runs openBD with
  /// Calil and asks publishers to let readers' services use their covers.
  /// Returns 404 if there is no cover.
  static String getHanmotoCoverUrl(String isbn) =>
      'https://www.hanmoto.com/bd/img/${normalizeISBN(isbn) ?? isbn}.jpg';

  final Client? _client;
  final Duration timeout;

  /// Returns null if the book isn't found or openBD can't be reached.
  Future<NDLSearchResult?> getBookByISBN({required String isbn}) async {
    final uri = Uri.parse(
      '$baseUrl/v1/get?isbn=${Uri.encodeQueryComponent(isbn)}',
    );

    try {
      final client = _client;
      final response =
          await (client != null ? client.get(uri) : get(uri)).timeout(timeout);

      if (response.statusCode != 200) return null;

      return openBDResultFromJson(utf8.decode(response.bodyBytes), isbn: isbn);
    } catch (e) {
      return null;
    }
  }
}

/// Looks up a Japanese ISBN in NDL Search and openBD at the same time.
///
/// NDL Search has more details (e.g. page counts), but the first search of
/// an ISBN can take tens of seconds, so openBD is used if NDL Search doesn't
/// answer quickly. Open Library is not used here, because it often has only
/// romanized titles of Japanese books.
class JapaneseBookService {
  JapaneseBookService({
    NDLSearchService? ndlSearch,
    OpenBDService? openBD,
    this.ndlPreferredWithin = const Duration(seconds: 3),
    this.detailsRetryDelay = const Duration(seconds: 5),
    this.openBDWaitedFor = const Duration(seconds: 2),
  })  : _ndlSearch = ndlSearch ?? NDLSearchService(),
        _openBD = openBD ?? OpenBDService();

  final NDLSearchService _ndlSearch;
  final OpenBDService _openBD;

  // how long to wait for NDL Search before using openBD
  final Duration ndlPreferredWithin;

  // NDL Search is asked once more for the details after it failed,
  // e.g. when it limited requests for a moment
  final Duration detailsRetryDelay;

  // how long to wait for openBD after NDL Search found the book
  final Duration openBDWaitedFor;

  Future<BookLookupResult> lookupISBN({required String isbn}) async {
    final ndlFuture = _ndlSearch.lookupISBN(isbn: isbn);
    final openBDFuture = _openBD.getBookByISBN(isbn: isbn);

    BookLookupResult? ndlResult;
    try {
      ndlResult = await ndlFuture.timeout(ndlPreferredWithin);
    } on TimeoutException {
      // NDL Search is still searching, check openBD in the meantime
    }

    final ndlBook = ndlResult?.book;
    if (ndlBook != null) {
      // openBD adds e.g. the description and the cover, it usually has
      // answered by now
      final openBDBook = await openBDFuture.timeout(
        openBDWaitedFor,
        onTimeout: () => null,
      );
      return BookLookupResult.found(
        openBDBook != null ? ndlBook.mergedWith(openBDBook) : ndlBook,
      );
    }

    final openBDBook = await openBDFuture;
    if (openBDBook != null) {
      return BookLookupResult.found(
        openBDBook,
        // openBD often has no page counts, NDL Search may add them later
        // (unless it already answered that it doesn't have the book)
        moreDetails: ndlResult == null || ndlResult.failed
            ? _detailsFromNDL(
                isbn,
                ndlResult != null ? Future.value(ndlResult) : ndlFuture,
              )
            : null,
      );
    }

    return ndlResult ?? await ndlFuture;
  }

  Future<NDLSearchResult?> _detailsFromNDL(
    String isbn,
    Future<BookLookupResult> firstLookup,
  ) async {
    final first = await firstLookup;
    if (!first.failed) return first.book;

    await Future.delayed(detailsRetryDelay);
    return (await _ndlSearch.lookupISBN(isbn: isbn)).book;
  }
}
