// SPDX-License-Identifier: MIT
import 'package:flutter/material.dart';

const _seed = Color(0xFF0E8A7D); // teal

ThemeData buildTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: b == Brightness.dark ? const Color(0xFF0F1413) : const Color(0xFFF6F8F7),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: b == Brightness.dark ? const Color(0xFF171D1C) : Colors.white,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}

/// Monospace style for OTP codes.
const codeStyle = TextStyle(
  fontFeatures: [FontFeature.tabularFigures()],
  fontFamily: 'monospace',
  fontSize: 30,
  letterSpacing: 2,
  fontWeight: FontWeight.w600,
);
