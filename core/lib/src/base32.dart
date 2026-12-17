// SPDX-License-Identifier: MIT
// RFC 4648 Base32 (no padding on output; tolerant on input).
import 'dart:typed_data';

const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';

String encodeBase32(List<int> data) {
  if (data.isEmpty) return '';
  final out = StringBuffer();
  var buffer = 0;
  var bits = 0;
  for (final b in data) {
    buffer = (buffer << 8) | (b & 0xff);
    bits += 8;
    while (bits >= 5) {
      bits -= 5;
      out.write(_alphabet[(buffer >> bits) & 0x1f]);
    }
  }
  if (bits > 0) {
    out.write(_alphabet[(buffer << (5 - bits)) & 0x1f]);
  }
  return out.toString();
}

Uint8List decodeBase32(String input) {
  final s = input.toUpperCase().replaceAll('=', '').replaceAll(RegExp(r'\s'), '');
  if (s.isEmpty) return Uint8List(0);
  final out = <int>[];
  var buffer = 0;
  var bits = 0;
  for (final r in s.codeUnits) {
    final v = _alphabet.indexOf(String.fromCharCode(r));
    if (v < 0) {
      throw FormatException('invalid base32 character: ${String.fromCharCode(r)}');
    }
    buffer = (buffer << 5) | v;
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      out.add((buffer >> bits) & 0xff);
    }
  }
  return Uint8List.fromList(out);
}
