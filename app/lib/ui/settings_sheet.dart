// SPDX-License-Identifier: MIT
import 'package:flutter/material.dart';
import '../main.dart';

Future<void> showSettingsSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final theme = (appState.settings['theme'] as String?) ?? 'system';
        final reveal = appState.settings['tapToReveal'] == true;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Settings', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Theme'),
                trailing: DropdownButton<String>(
                  value: theme,
                  items: const [
                    DropdownMenuItem(value: 'system', child: Text('System')),
                    DropdownMenuItem(value: 'light', child: Text('Light')),
                    DropdownMenuItem(value: 'dark', child: Text('Dark')),
                  ],
                  onChanged: (v) async {
                    await appState.setSetting('theme', v);
                    setSheet(() {});
                  },
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hide codes until tapped'),
                value: reveal,
                onChanged: (v) async {
                  await appState.setSetting('tapToReveal', v);
                  setSheet(() {});
                },
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.password),
                title: const Text('Change master password'),
                onTap: () => _changePassword(context, ctx),
              ),
              const SizedBox(height: 8),
              Text(
                'DeviceOTP — free & open source. Offline only; your tokens never leave this device. There is no recovery if you forget your master password.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> _changePassword(BuildContext context, BuildContext sheet) async {
  final pw = TextEditingController();
  final pw2 = TextEditingController();
  final ok = await showDialog<bool>(
    context: sheet,
    builder: (c) => AlertDialog(
      title: const Text('Change master password'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'New password')),
        const SizedBox(height: 8),
        TextField(controller: pw2, obscureText: true, decoration: const InputDecoration(labelText: 'Repeat')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Change')),
      ],
    ),
  );
  if (ok != true) return;
  final messenger = ScaffoldMessenger.of(context);
  if (pw.text.length < 8) {
    messenger.showSnackBar(const SnackBar(content: Text('Use at least 8 characters')));
    return;
  }
  if (pw.text != pw2.text) {
    messenger.showSnackBar(const SnackBar(content: Text('Passwords do not match')));
    return;
  }
  await appState.changePassword(pw.text);
  messenger.showSnackBar(const SnackBar(content: Text('Password changed')));
}
