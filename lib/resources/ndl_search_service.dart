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
    this.searchTimeout = const Duration(seconds: 60),
    this.retryDelay = const Duration(milliseconds: 1500),
  }) : _client = client;

  static const baseUrl = 'https://ndlsearch.ndl.go.jp';

  // the completed national bibliography and the records of new books,
  // which are added there about 4 days after the library receives them
  static const _dataProviders = 'iss-ndl-opac-national iss-ndl-opac-inprocess';

  final Client? _client;

  // the first search of an ISBN can take tens of seconds
  final Duration timeout;

  // keyword searches have no other source to use instead, and NDL Search
  // keeps working on a search that timed out, so trying again at once is
  // limited (e.g. the first search of an author took 50 seconds)
  final Duration searchTimeout;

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
      final response = await _getWithRetry(uri, timeout);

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

  /// Japanese keyword search, [page] starts at 1. Returns null if NDL Search
  /// can't be reached.
  Future<NDLSearchPage?> search({
    required String query,
    required NDLSearchField field,
    required int page,
    required int pageSize,
  }) async {
    final parameter = field == NDLSearchField.title
        ? 'title'
        : field == NDLSearchField.creator
            ? 'creator'
            : 'any';

    final uri = Uri.parse(
      '$baseUrl/api/opensearch?$parameter=${Uri.encodeQueryComponent(query)}'
      '&dpid=${Uri.encodeComponent(_dataProviders)}&mediatype=books'
      '&cnt=$pageSize&idx=${(page - 1) * pageSize + 1}',
    );

    try {
      final response = await _getWithRetry(uri, searchTimeout);
      if (response.statusCode != 200) return null;

      final xmlPage = ndlSearchPageFromXml(utf8.decode(response.bodyBytes));
      final result = NDLSearchPage(
        totalResults: xmlPage.totalResults,
        items: xmlPage.items,
        field: field,
      );

      return field == NDLSearchField.creator
          ? result
          : result.withExactTitlesFirst(query);
    } catch (e) {
      return null;
    }
  }

  /// Books with the title by the author published since [from]
  /// ("2024" or "2024-10"), e.g. the new volumes of a series.
  /// Returns null if NDL Search can't be reached.
  Future<List<NDLSearchResult>?> searchSince({
    required String title,
    required String creator,
    String? from,
    int count = 100,
    int maxPages = 2,
  }) async {
    final items = <NDLSearchResult>[];
    for (var page = 0; page < maxPages; page++) {
      // one request at a time, NDL Search limits simultaneous requests
      final result = await _searchSincePage(
        title: title,
        creator: creator,
        from: from,
        count: count,
        index: page * count + 1,
      );
      if (result == null) return page == 0 ? null : items;

      items.addAll(result.items);
      // sorted by title, so a long series can be on the next page
      if (result.totalResults <= (page + 1) * count) break;
    }
    return items;
  }

  Future<NDLSearchPage?> _searchSincePage({
    required String title,
    required String creator,
    required String? from,
    required int count,
    required int index,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/api/opensearch?title=${Uri.encodeQueryComponent(title)}'
      '&creator=${Uri.encodeQueryComponent(creator)}'
      '${from != null ? '&from=${Uri.encodeQueryComponent(from)}' : ''}'
      '&dpid=${Uri.encodeComponent(_dataProviders)}&mediatype=books'
      '&cnt=$count&idx=$index',
    );

    try {
      final response = await _getWithRetry(uri, searchTimeout);
      if (response.statusCode != 200) return null;

      return ndlSearchPageFromXml(utf8.decode(response.bodyBytes));
    } catch (e) {
      return null;
    }
  }

  /// The first page of the general search. NDL Search sorts by title, so
  /// searching everything at once would show many unrelated books first.
  /// Instead it shows books with that title, or else books by an author of
  /// that name (a title search for an author finds books about them),
  /// or else books whose title has the query, or else books that mention it
  /// anywhere. The next pages use the field of the returned page.
  /// Returns null if NDL Search can't be reached.
  Future<NDLSearchPage?> searchGeneral({
    required String query,
    required int pageSize,
  }) async {
    // one request at a time, NDL Search limits simultaneous requests
    final byTitle = await search(
      query: query,
      field: NDLSearchField.title,
      page: 1,
      pageSize: pageSize,
    );
    if (byTitle == null || byTitle.hasExactTitle(query)) return byTitle;

    final byCreator = await search(
      query: query,
      field: NDLSearchField.creator,
      page: 1,
      pageSize: pageSize,
    );
    if (byCreator != null && byCreator.totalResults > 0) return byCreator;
    if (byTitle.totalResults > 0) return byTitle;
    if (byCreator == null) return null;

    return search(
      query: query,
      field: NDLSearchField.any,
      page: 1,
      pageSize: pageSize,
    );
  }

  /// Whether the text has Japanese characters (kana or kanji),
  /// so it's searched in NDL Search instead of Open Library.
  static bool isJapaneseQuery(String text) =>
      RegExp(r'[\u3040-\u30ff\u3400-\u9fff\uff66-\uff9f]').hasMatch(text);

  Future<Response> _getWithRetry(Uri uri, Duration timeout) async {
    final response = await _get(uri, timeout);

    // limited requests are usually accepted again after a moment
    if (response.statusCode != 429) return response;

    await Future.delayed(retryDelay);
    return _get(uri, timeout);
  }

  Future<Response> _get(Uri uri, Duration timeout) {
    final client = _client;
    return (client != null ? client.get(uri) : get(uri)).timeout(timeout);
  }
}
