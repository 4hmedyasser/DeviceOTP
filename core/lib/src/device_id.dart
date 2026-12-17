// SPDX-License-Identifier: MIT
import 'dart:math';
import 'hexutil.dart';

final _rng = Random.secure();

/// Generates a random 16-hex-character (64-bit) device ID, upper-case.
String generateDeviceId() {
  final b = List<int>.generate(8, (_) => _rng.nextInt(256));
  return toHex(b, upper: true);
}

/// Normalizes a user-entered device ID: strips spaces, maps look-alikes
/// (O->0, I/L->1), upper-cases. Returns null if not 16 hex chars.
String? normalizeDeviceId(String input) {
  var s = input.toUpperCase().replaceAll(RegExp(r'\s'), '').replaceAll('-', '');
  s = s.replaceAll('O', '0').replaceAll('I', '1').replaceAll('L', '1');
  if (s.length != 16) return null;
  if (!RegExp(r'^[0-9A-F]{16}$').hasMatch(s)) return null;
  return s;
}

/// Formats a 16-char device ID in 4-char groups: E663 304C 0C07 A01B.
String formatDeviceId(String id) {
  final s = id.toUpperCase();
  final parts = <String>[];
  for (var i = 0; i < s.length; i += 4) {
    parts.add(s.substring(i, (i + 4).clamp(0, s.length)));
  }
  return parts.join(' ');
}
