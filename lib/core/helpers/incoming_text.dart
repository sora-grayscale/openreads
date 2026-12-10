import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Text shared with the app from another app, e.g. a book's page from the
/// Amazon app, taken from MainActivity.kt on Android
class IncomingText {
  static const _channel = MethodChannel('openreads_ja/share_text');

  static bool _taking = false;
  static bool _again = false;

  /// Calls [onText] for text the app was opened with and for text shared
  /// later, one at a time
  static void listen(
    Future<void> Function(String text, String? subject) onText,
  ) {
    if (!Platform.isAndroid) return;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'textAvailable') await _take(onText);
    });
    _take(onText);
  }

  static Future<void> _take(
    Future<void> Function(String text, String? subject) onText,
  ) async {
    // text shared while the last one is being added waits for it
    if (_taking) {
      _again = true;
      return;
    }
    _taking = true;
    try {
      do {
        _again = false;
        Map<Object?, Object?>? shared;
        try {
          shared = await _channel.invokeMethod<Map<Object?, Object?>>(
            'takeText',
          );
        } on PlatformException {
          shared = null;
        }
        final text = shared?['text'];
        final subject = shared?['subject'];
        if (text is String) {
          await onText(text, subject is String ? subject : null);
        }
      } while (_again);
    } finally {
      _taking = false;
    }
  }
}
