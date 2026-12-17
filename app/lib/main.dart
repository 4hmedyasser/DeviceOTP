// SPDX-License-Identifier: MIT
import 'package:flutter/material.dart';
import 'app_state.dart';
import 'theme.dart';
import 'ui/home_screen.dart';
import 'ui/lock_screen.dart';

final appState = AppState();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const DeviceOtpApp());
}

class DeviceOtpApp extends StatelessWidget {
  const DeviceOtpApp({super.key});

  ThemeMode _mode(String? s) {
    switch (s) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        return MaterialApp(
          title: 'DeviceOTP',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: _mode(appState.settings['theme'] as String?),
          home: appState.unlocked ? const HomeScreen() : const LockScreen(),
        );
      },
    );
  }
}
