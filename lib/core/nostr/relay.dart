import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:openreads/core/nostr/event.dart';

/// A relay that can't be reached or doesn't answer
class RelayException implements Exception {
  const RelayException(this.message);
  final String message;

  @override
  String toString() => 'RelayException: $message';
}

/// A relay that said no, e.g. "rate-limited: slow down" or "blocked: ..."
class RelayRejected implements Exception {
  const RelayRejected(this.message);
  final String message;

  /// The relay isn't tried again for a while
  bool get isFinal =>
      message.startsWith('blocked:') ||
      message.startsWith('restricted:') ||
      message.startsWith('rate-limited:') ||
      message.startsWith('auth-required:') ||
      message.startsWith('pow:');

  @override
  String toString() => 'RelayRejected: $message';
}

/// The kind of a NIP-42 authentication
const authKind = 22242;

/// A connection to one Nostr relay (NIP-01), with NIP-42 authentication
class Relay {
  Relay(this.url, {this.timeout = const Duration(seconds: 20)});

  final String url;
  final Duration timeout;

  // messages bigger than any event of ours are dropped
  static const _maxMessage = 256 * 1024;
  static const _maxEvents = 2000;
  static const _maxFetchBytes = 8 * 1024 * 1024;

  WebSocket? _socket;
  final _messages = StreamController<List<dynamic>>.broadcast();
  String? _challenge;
  final _authenticated = <String>{};
  var _subscriptions = 0;

  Future<void> connect() async {
    try {
      final connecting = WebSocket.connect(url);
      final socket = await connecting.timeout(timeout, onTimeout: () {
        // not left open if it connects later
        connecting.then((socket) => socket.close(), onError: (_) {});
        throw TimeoutException(null);
      });
      _socket = socket;
      socket.listen(
        (data) {
          if (data is! String || data.length > _maxMessage) return;
          try {
            final message = jsonDecode(data);
            if (message is! List || message.isEmpty) return;
            if (message[0] == 'AUTH' && message.length > 1) {
              final challenge = message[1];
              if (challenge is String && challenge.length <= 256) {
                _challenge = challenge;
                _authenticated.clear();
              }
            }
            _messages.add(message);
          } catch (_) {}
        },
        // whoever waits for an answer learns it's closed
        onDone: _closed,
        onError: (_) => _closed(),
        cancelOnError: true,
      );
    } on TimeoutException {
      throw RelayException('$url: no answer');
    } catch (error) {
      throw RelayException('$url: $error');
    }
  }

  void _closed() {
    _socket = null;
    if (!_messages.isClosed) _messages.close();
  }

  Future<void> close() async {
    final socket = _socket;
    _closed();
    await socket?.close();
  }

  void _send(List<dynamic> message) {
    final socket = _socket;
    if (socket == null) throw RelayException('$url: not connected');
    socket.add(jsonEncode(message));
  }

  Future<List<dynamic>> _next(bool Function(List<dynamic>) test) async {
    try {
      return await _messages.stream.firstWhere(test).timeout(timeout);
    } on TimeoutException {
      throw RelayException('$url: no answer');
    } on StateError {
      throw RelayException('$url: closed');
    }
  }

  /// Sends the message and waits for the answer that passes [test]
  Future<List<dynamic>> _ask(
      List<dynamic> message, bool Function(List<dynamic>) test) {
    if (_socket == null) throw RelayException('$url: not connected');
    final answer = _next(test);
    try {
      _send(message);
    } catch (_) {
      // nobody waits for it
      answer.ignore();
      rethrow;
    }
    return answer;
  }

  /// Sends the event, throws [RelayRejected] if the relay refuses it
  Future<void> publish(NostrEvent event) async {
    final answer = await _ask(['EVENT', event.toJson()],
        (m) => m[0] == 'OK' && m.length >= 3 && m[1] == event.id);
    if (answer[2] != true) {
      throw RelayRejected(answer.length > 3 ? '${answer[3]}' : '');
    }
  }

  /// Authenticates as each key (NIP-42) for the challenge of the relay
  Future<void> authenticate(List<String> privateKeys) async {
    final challenge = _challenge;
    if (challenge == null) return;
    for (final key in privateKeys) {
      if (_authenticated.contains(key)) continue;
      final auth = NostrEvent.signed(
        privateKey: key,
        createdAt: unixSeconds(DateTime.now()),
        kind: authKind,
        tags: [
          ['relay', url],
          ['challenge', challenge],
        ],
        content: '',
      );
      final answer = await _ask(['AUTH', auth.toJson()],
          (m) => m[0] == 'OK' && m.length >= 3 && m[1] == auth.id);
      if (answer[2] != true) {
        throw RelayRejected(answer.length > 3 ? '${answer[3]}' : '');
      }
      _authenticated.add(key);
    }
  }

  /// The stored events for the filter. If the relay asks for NIP-42
  /// authentication, it's asked again for each key in `#p` of the filter,
  /// right after authenticating as that key, which works whether the relay
  /// keeps one key or all of them.
  Future<List<NostrEvent>> fetch(
    Map<String, dynamic> filter, {
    Map<String, String> authKeys = const {},
  }) async {
    final result = await _fetch(filter);
    if (result.closed == null) return result.events;
    if (!result.closed!.startsWith('auth-required:') || authKeys.isEmpty) {
      throw RelayRejected(result.closed!);
    }

    // the challenge may come with the CLOSED, or before it
    if (_challenge == null) {
      try {
        await _messages.stream
            .firstWhere((m) => m[0] == 'AUTH')
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        throw RelayRejected(result.closed!);
      }
    }
    final keys = (filter['#p'] as List?)?.cast<String>() ?? const <String>[];
    final events = <NostrEvent>[];
    for (final key in keys) {
      final privateKey = authKeys[key];
      if (privateKey == null) continue;
      _authenticated.remove(privateKey);
      await authenticate([privateKey]);
      final again = await _fetch({
        ...filter,
        '#p': [key],
      });
      if (again.closed != null) throw RelayRejected(again.closed!);
      events.addAll(again.events);
    }
    return events;
  }

  Future<_Fetched> _fetch(Map<String, dynamic> filter) async {
    final id = 'or${_subscriptions++}';
    final events = <NostrEvent>[];
    final seen = <String>{};
    var bytes = 0;
    final done = Completer<String?>();
    if (_socket == null) throw RelayException('$url: not connected');
    final subscription = _messages.stream.listen((m) {
      if (m.length < 2 || m[1] != id) return;
      if (m[0] == 'EVENT' &&
          m.length >= 3 &&
          events.length < _maxEvents &&
          bytes < _maxFetchBytes) {
        final event = NostrEvent.fromJson(m[2]);
        // the relay isn't trusted to filter
        if (event != null && _matches(event, filter) && seen.add(event.id)) {
          events.add(event);
          bytes += event.content.length;
        }
      } else if (m[0] == 'EOSE' && !done.isCompleted) {
        done.complete(null);
      } else if (m[0] == 'CLOSED' && !done.isCompleted) {
        done.complete(m.length > 2 ? '${m[2]}' : '');
      }
    }, onDone: () {
      if (!done.isCompleted) {
        done.completeError(RelayException('$url: closed'));
      }
    });
    try {
      _send(['REQ', id, filter]);
      final closed = await done.future.timeout(timeout);
      if (closed == null) _send(['CLOSE', id]);
      return _Fetched(events, closed);
    } on TimeoutException {
      throw RelayException('$url: no answer');
    } finally {
      await subscription.cancel();
    }
  }
}

bool _matches(NostrEvent event, Map<String, dynamic> filter) {
  final kinds = filter['kinds'];
  if (kinds is List && !kinds.contains(event.kind)) return false;
  final authors = filter['authors'];
  if (authors is List && !authors.contains(event.pubkey)) return false;
  final ps = filter['#p'];
  if (ps is List && !ps.contains(event.tagValue('p'))) return false;
  final ds = filter['#d'];
  if (ds is List && !ds.contains(event.tagValue('d'))) return false;
  return true;
}

class _Fetched {
  const _Fetched(this.events, this.closed);
  final List<NostrEvent> events;

  /// The reason the relay closed the subscription, null after EOSE
  final String? closed;
}
