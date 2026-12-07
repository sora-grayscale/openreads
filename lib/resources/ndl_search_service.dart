import 'dart:convert';

import 'package:http/http.dart';
import 'package:openreads/model/ndl_search_result.dart';

/// Looks up Japanese books in NDL Search (National Diet Library, Japan),
/// which has much better coverage of them than Open Library.
/// https://ndlsearch.ndl.go.jp/help/api
class NDLSearchService {
  NDLSearchService({
    Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client;

  static const baseUrl = 'https://ndlsearch.ndl.go.jp';

  // the completed national bibliography and the records of new books,
  // which are added there about 4 days after the library receives them
  static const _dataProviders = 'iss-ndl-opac-national iss-ndl-opac-inprocess';

  final Client? _client;

  // the first search of an ISBN can take tens of seconds
  final Duration timeout;

  /// ISBNs with the Japanese registration group (978-4 or 4)
  static bool isJapaneseISBN(String isbn) =>
      normalizeISBN(isbn)?.startsWith('9784') ?? false;

  /// Returns null if the book isn't found or NDL Search can't be reached,
  /// so the caller can fall back to Open Library.
  Future<NDLSearchResult?> getBookByISBN({required String isbn}) async {
    final uri = Uri.parse(
      '$baseUrl/api/opensearch?isbn=${Uri.encodeQueryComponent(isbn)}'
      '&dpid=${Uri.encodeComponent(_dataProviders)}&cnt=10',
    );

    try {
      final client = _client;
      final response =
          await (client != null ? client.get(uri) : get(uri)).timeout(timeout);

      // e.g. 429 when NDL Search limits the number of requests
      if (response.statusCode != 200) return null;

      // the body is UTF-8, even if the response doesn't say so
      return ndlSearchResultFromXml(
        utf8.decode(response.bodyBytes),
        isbn: isbn,
      );
    } catch (e) {
      return null;
    }
  }
}
