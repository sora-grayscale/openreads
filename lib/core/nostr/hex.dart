import 'dart:typed_data';

String toHex(List<int> bytes) =>
    bytes.map((e) => e.toRadixString(16).padLeft(2, '0')).join();

Uint8List fromHex(String text) {
  if (text.length.isOdd) throw const FormatException('odd hex');
  return Uint8List.fromList([
    for (var i = 0; i < text.length; i += 2)
      int.parse(text.substring(i, i + 2), radix: 16),
  ]);
}

/// 32 bytes in lowercase hex, e.g. a key or an event id
bool isHex32(Object? text) =>
    text is String && RegExp(r'^[0-9a-f]{64}$').hasMatch(text);

/// 64 bytes in lowercase hex, a signature
bool isHex64(Object? text) =>
    text is String && RegExp(r'^[0-9a-f]{128}$').hasMatch(text);
