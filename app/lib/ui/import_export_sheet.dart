// SPDX-License-Identifier: MIT
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import '../main.dart';
import 'add_sheet.dart';

Future<void> showImportExportSheet(BuildContext context, void Function(String) toast) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Import / Export', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 16),
          const Text('Import', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  showAddSheet(context, toast);
                },
                child: const Text('QR / paste / manual'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  const group = XTypeGroup(label: 'Text', extensions: ['txt', 'otpv', 'otpauth']);
                  final f = await openFile(acceptedTypeGroups: [group]);
                  if (f == null || !context.mounted) return;
                  await runImport(context, await f.readAsString(), toast);
                },
                child: const Text('From file'),
              ),
            ),
          ]),
          const SizedBox(height: 20),
          const Text('Export', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text('An encrypted backup is safe to store. A plain list is readable by any authenticator but unprotected.',
              style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton.tonal(
                onPressed: () => _exportEncrypted(context, ctx, toast),
                child: const Text('Encrypted backup'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: () => _exportPlain(context, ctx, toast),
                child: const Text('Plain list'),
              ),
            ),
          ]),
        ],
      ),
    ),
  );
}

Future<void> _save(String suggestedName, String content, void Function(String) toast) async {
  String? path;
  try {
    final loc = await getSaveLocation(suggestedName: suggestedName);
    path = loc?.path;
  } catch (_) {
    path = null;
  }
  path ??= '${(await getApplicationDocumentsDirectory()).path}/$suggestedName';
  await File(path).writeAsString(content);
  toast('Saved to $path');
}

Future<void> _exportEncrypted(BuildContext context, BuildContext sheet, void Function(String) toast) async {
  final pw = await showDialog<String>(
    context: sheet,
    builder: (c) {
      final ctrl = TextEditingController();
      return AlertDialog(
        title: const Text('Encrypted backup'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Backup password (min 8)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: const Text('Export')),
        ],
      );
    },
  );
  if (pw == null) return;
  if (pw.length < 8) {
    toast('Use at least 8 characters');
    return;
  }
  if (sheet.mounted) Navigator.pop(sheet);
  await _save('deviceotp-backup.txt', appState.exportBackup(pw), toast);
}

Future<void> _exportPlain(BuildContext context, BuildContext sheet, void Function(String) toast) async {
  final ok = await showDialog<bool>(
    context: sheet,
    builder: (c) => AlertDialog(
      title: const Text('Export without encryption?'),
      content: const Text('Anyone with the file can generate your codes.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Export')),
      ],
    ),
  );
  if (ok != true) return;
  if (sheet.mounted) Navigator.pop(sheet);
  await _save('deviceotp-tokens.txt', appState.exportPlain(), toast);
}
