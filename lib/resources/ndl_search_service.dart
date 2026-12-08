import 'dart:convert';

import 'package:http/http.dart';
import 'package:openreads/model/ndl_search_result.dart';

/// Result of a lookup that tells "not found" apart from "can't be reached".
class BookLookupResult {
  const BookLookupResult.found(NDLSearchResult this.book, {this.moreDetails})
      : failed = false;
  const BookLookupResult.notFound()
      : book = null,
        moreDetails = null,
        failed = false;
  const BookLookupResult.failed()
      : book = null,
        moreDetails = null,
        failed = true;

  final NDLSearchResult? book;

  // a slower source that may still add e.g. the number of pages to the book
  final Future<NDLSearchResult?>? moreDetails;

  // timeout, no connection, limited requests or an unexpected response
  final bool failed;
}

/// Looks up Japanese books in NDL Search (National Diet Library, Japan),
/// which has much better coverage of them than Open Library.
/// https://ndlsearch.ndl.go.jp/help/api
class NDLSearchService {
  NDLSearchService({
    Client? client,
    this.timeout = const Duration(seconds: 20),
    this.retryDelay = const Duration(milliseconds: 1500),
  }) : _client = client;

  static const baseUrl = 'https://ndlsearch.ndl.go.jp';

  // the completed national bibliography and the records of new books,
  // which are added there about 4 days after the library receives them
  static const _dataProviders = 'iss-ndl-opac-national iss-ndl-opac-inprocess';

  final Client? _client;

  // the first search of an ISBN can take tens of seconds
  final Duration timeout;

  // NDL Search answers 429 when there are too many requests at once
  final Duration retryDelay;

  /// ISBNs with the Japanese registration group (978-4 or 4)
  static bool isJapaneseISBN(String isbn) =>
      normalizeISBN(isbn)?.startsWith('9784') ?? false;

  /// Returns null if the book isn't found or NDL Search can't be reached,
  /// so the caller can fall back to Open Library.
  Future<NDLSearchResult?> getBookByISBN({required String isbn}) async =>
      (await lookupISBN(isbn: isbn)).book;

  Future<BookLookupResult> lookupISBN({required String isbn}) async {
    final uri = Uri.parse(
      '$baseUrl/api/opensearch?isbn=${Uri.encodeQueryComponent(isbn)}'
      '&dpid=${Uri.encodeComponent(_dataProviders)}&cnt=10',
    );

    try {
      var response = await _get(uri);

      // limited requests are usually accepted again after a moment
      if (response.statusCode == 429) {
        await Future.delayed(retryDelay);
        response = await _get(uri);
      }

      if (response.statusCode != 200) return const BookLookupResult.failed();

      // the body is UTF-8, even if the response doesn't say so
      final book = ndlSearchResultFromXml(
        utf8.decode(response.bodyBytes),
        isbn: isbn,
      );

      return book != null
          ? BookLookupResult.found(book)
          : const BookLookupResult.notFound();
    } catch (e) {
      return const BookLookupResult.failed();
    }
  }

  Future<Response> _get(Uri uri) {
    final client = _client;
    return (client != null ? client.get(uri) : get(uri)).timeout(timeout);
  }
}
