import 'package:flutter_test/flutter_test.dart';
import 'package:openreads/core/nostr/event.dart';
import 'package:openreads/core/nostr/keys.dart';
import 'package:openreads/core/nostr/relay.dart';

import 'fake_relay.dart';

void main() {
  late FakeRelay server;

  setUp(() async {
    server = FakeRelay();
    await server.start();
  });
  tearDown(() => server.stop());

  NostrEvent eventFor(String recipient) => NostrEvent.signed(
        privateKey: generatePrivateKey(),
        createdAt: 1,
        kind: 1059,
        tags: [
          ['p', recipient],
        ],
        content: 'x',
      );

  test('publishes and fetches with authentication as the recipient', () async {
    final key = generatePrivateKey();
    final other = generatePrivateKey();
    final relay = Relay(server.url, timeout: const Duration(seconds: 5));
    await relay.connect();

    final mine = eventFor(publicKeyOf(key));
    await relay.publish(mine);
    await relay.publish(eventFor(publicKeyOf(other)));

    final fetched = await relay.fetch({
      'kinds': [1059],
      '#p': [publicKeyOf(key)],
    }, authKeys: {
      publicKeyOf(key): key
    });
    expect(fetched.map((e) => e.id), [mine.id]);

    // two keys, each read after its own authentication
    final both = await relay.fetch({
      'kinds': [1059],
      '#p': [publicKeyOf(key), publicKeyOf(other)],
    }, authKeys: {
      publicKeyOf(key): key,
      publicKeyOf(other): other
    });
    expect(both, hasLength(2));
    await relay.close();
  });

  test('without the key the relay says why', () async {
    final relay = Relay(server.url, timeout: const Duration(seconds: 5));
    await relay.connect();
    await expectLater(
      () => relay.fetch({
        'kinds': [1059],
        '#p': [publicKeyOf(generatePrivateKey())],
      }),
      throwsA(isA<RelayRejected>().having((e) => e.isFinal, 'isFinal', isTrue)),
    );
    await relay.close();
  });

  test('a refused event throws', () async {
    final event = eventFor(publicKeyOf(generatePrivateKey()));
    server.rejected.add(event.id);
    final relay = Relay(server.url, timeout: const Duration(seconds: 5));
    await relay.connect();
    await expectLater(
        () => relay.publish(event), throwsA(isA<RelayRejected>()));
    await relay.close();
  });

  test('a connection closed while fetching fails at once', () async {
    server.dropOnRequest = true;
    final relay = Relay(server.url, timeout: const Duration(seconds: 30));
    await relay.connect();
    final started = DateTime.now();
    await expectLater(
      relay.fetch({
        'kinds': [1059],
      }),
      throwsA(isA<RelayException>()),
    );
    expect(DateTime.now().difference(started).inSeconds, lessThan(5));
    // publishing after it closed throws, with nothing left waiting
    await expectLater(
      () => relay.publish(eventFor(publicKeyOf(generatePrivateKey()))),
      throwsA(isA<RelayException>()),
    );
  });

  test('a relay that is not there', () async {
    final relay =
        Relay('ws://127.0.0.1:1', timeout: const Duration(seconds: 2));
    expect(relay.connect, throwsA(isA<RelayException>()));
  });
}
