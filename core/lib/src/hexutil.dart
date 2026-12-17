// SPDX-License-Identifier: MIT
import 'dart:typed_data';

const _hexChars = '0123456789abcdef';

String toHex(List<int> b, {bool upper = false}) {
  final sb = StringBuffer();
  for (final x in b) {
    sb.write(_hexChars[(x >> 4) & 0xf]);
    sb.write(_hexChars[x & 0xf]);
  }
  final s = sb.toString();
  return upper ? s.toUpperCase() : s;
}

Uint8List fromHex(String s) {
  final t = s.trim();
  if (t.length % 2 != 0) {
    throw const FormatException('odd-length hex');
  }
  final out = Uint8List(t.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    final hi = _hexVal(t.codeUnitAt(i * 2));
    final lo = _hexVal(t.codeUnitAt(i * 2 + 1));
    out[i] = (hi << 4) | lo;
  }
  return out;
}

int _hexVal(int c) {
  if (c >= 0x30 && c <= 0x39) return c - 0x30; // 0-9
  if (c >= 0x61 && c <= 0x66) return c - 0x61 + 10; // a-f
  if (c >= 0x41 && c <= 0x46) return c - 0x41 + 10; // A-F
  throw const FormatException('invalid hex digit');
}

String stripWhitespace(String s) =>
    s.replaceAll(RegExp(r'[\s]+'), '');
