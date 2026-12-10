import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:openreads/resources/amazon_link_service.dart';

void main() {
  test('reads where a short link leads without following it', () async {
    final requested = <http.BaseRequest>[];
    final service = AmazonLinkService(
      client: MockClient((request) async {
        requested.add(request);
        return http.Response('', 301, headers: {
          'location': 'https://www.amazon.co.jp/dp/4309418007?ref=share',
        });
      }),
    );
    final page = await service.resolve(Uri.parse('https://amzn.asia/d/abc'));
    expect(page?.path, '/dp/4309418007');
    expect(requested.single.followRedirects, isFalse);
    expect(requested.single.headers.containsKey('cookie'), isFalse);
  });

  test('ignores a redirect away from Amazon', () async {
    final service = AmazonLinkService(
      client: MockClient((_) async => http.Response('', 302,
          headers: {'location': 'https://evil.example/dp/4309418007'})),
    );
    expect(await service.resolve(Uri.parse('https://amzn.to/x')), isNull);
  });

  test('asks nothing of other hosts', () async {
    var calls = 0;
    final service = AmazonLinkService(
      client: MockClient((_) async {
        calls++;
        return http.Response('', 301);
      }),
    );
    expect(await service.resolve(Uri.parse('https://example.com/d/x')), isNull);
    expect(await service.resolve(Uri.parse('http://amzn.asia/d/x')), isNull);
    expect(calls, 0);
  });

  test('null when the link can not be reached', () async {
    final service = AmazonLinkService(
      client: MockClient((_) async => throw Exception('offline')),
    );
    expect(await service.resolve(Uri.parse('https://amzn.asia/d/x')), isNull);
  });
}
