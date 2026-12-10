import 'dart:async';

import 'package:http/http.dart';
import 'package:openreads/core/helpers/shared_book_text.dart';

/// Where an Amazon short link (amzn.asia, amzn.to, a.co) leads, to read
/// the ASIN of the book from the address. Amazon's pages themselves are
/// never fetched: one request to the short link, without cookies, and only
/// the address it redirects to is read.
class AmazonLinkService {
  AmazonLinkService(
      {Client? client, this.timeout = const Duration(seconds: 10)})
      : _client = client;

  final Client? _client;
  final Duration timeout;

  /// The Amazon page [link] redirects to, or null
  Future<Uri?> resolve(Uri link) async {
    if (!isAmazonShortLink(link)) return null;

    final client = _client ?? Client();
    try {
      final request = Request('GET', link)
        ..followRedirects = false
        ..headers['User-Agent'] = 'Mozilla/5.0 (Android)';
      final response = await client.send(request).timeout(timeout);
      // the page isn't read
      unawaited(response.stream.listen(null).cancel());

      if (!const {301, 302, 303, 307, 308}.contains(response.statusCode)) {
        return null;
      }
      final location = response.headers['location'];
      if (location == null) return null;
      final page = link.resolve(location);
      return isAmazonPage(page) ? page : null;
    } catch (e) {
      return null;
    } finally {
      if (_client == null) client.close();
    }
  }
}
