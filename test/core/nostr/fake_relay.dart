import 'dart:convert';
import 'dart:io';

import 'package:openreads/core/nostr/event.dart';
import 'package:openreads/core/nostr/relay.dart';

/// A relay on this machine that keeps events and, like yabu.me, asks for
/// NIP-42 authentication as the key in the #p filter
class FakeRelay {
  late HttpServer _server;
  final events = <Map<String, dynamic>>[];
  final rejected = <String>{};

  /// Every event is refused, as by a relay that doesn't want them
  var refuseAll = false;

  /// The connection is closed when events are asked for
  var dropOnRequest = false;

  String get url => 'ws://127.0.0.1:${_server.port}';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.transform(WebSocketTransformer()).listen(_serve);
  }

  Future<void> stop() => _server.close(force: true);

  void _serve(WebSocket socket) {
    const challenge = 'challenge-1';
    final authed = <String>{};
    socket.add(jsonEncode(['AUTH', challenge]));
    socket.listen((data) {
      final message = jsonDecode(data as String) as List;
      switch (message[0]) {
        case 'EVENT':
          final event = NostrEvent.fromJson(message[1])!;
          if (refuseAll || rejected.contains(event.id) || !event.isValid) {
            socket.add(jsonEncode(['OK', event.id, false, 'blocked: no']));
          } else {
            events.add(event.toJson());
            socket.add(jsonEncode(['OK', event.id, true, '']));
          }
          break;
        case 'AUTH':
          final event = NostrEvent.fromJson(message[1])!;
          final ok = event.isValid &&
              event.kind == authKind &&
              event.tagValue('challenge') == challenge;
          if (ok) authed.add(event.pubkey);
          socket.add(jsonEncode(['OK', event.id, ok, ok ? '' : 'invalid']));
          break;
        case 'REQ':
          if (dropOnRequest) {
            socket.close();
            return;
          }
          final id = message[1];
          final filter = message[2] as Map;
          final ps = (filter['#p'] as List?)?.cast<String>() ?? [];
          if (ps.any((p) => !authed.contains(p))) {
            socket.add(jsonEncode([
              'CLOSED',
              id,
              'auth-required: requested filter requires authentication'
            ]));
            return;
          }
          for (final event in events) {
            final p = (event['tags'] as List)
                .firstWhere((t) => t[0] == 'p', orElse: () => ['p', ''])[1];
            if (ps.isEmpty || ps.contains(p)) {
              socket.add(jsonEncode(['EVENT', id, event]));
            }
          }
          socket.add(jsonEncode(['EOSE', id]));
          break;
      }
    });
  }
}
