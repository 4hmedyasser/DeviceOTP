// SPDX-License-Identifier: MIT
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:deviceotp_core/deviceotp_core.dart';
import '../main.dart';
import 'add_sheet.dart';
import 'device_id_sheet.dart';
import 'import_export_sheet.dart';
import 'settings_sheet.dart';
import 'token_tile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _timer;
  int _now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  final _revealed = <String>{};
  String _search = '';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _now = DateTime.now().millisecondsSinceEpoch ~/ 1000);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));
  }

  Future<void> _copy(Token t) async {
    await Clipboard.setData(ClipboardData(text: t.codeAt(_now)));
    _toast('Code copied');
  }

  void _onTapCode(Token t) {
    final tapToReveal = appState.settings['tapToReveal'] == true;
    if (tapToReveal && t.type == OtpType.totp && !_revealed.contains(t.id)) {
      setState(() => _revealed.add(t.id));
      return;
    }
    _copy(t);
  }

  Future<void> _onMenu(Token t, TokenMenu m) async {
    switch (m) {
      case TokenMenu.favorite:
        await appState.setFavorite(t.id, !t.favorite);
        break;
      case TokenMenu.rename:
        await _renameDialog(t);
        break;
      case TokenMenu.moveUp:
        await appState.move(t.id, -1);
        break;
      case TokenMenu.moveDown:
        await appState.move(t.id, 1);
        break;
      case TokenMenu.showQr:
        await showQrDialog(context, t);
        break;
      case TokenMenu.delete:
        await _deleteDialog(t);
        break;
    }
  }

  Future<void> _renameDialog(Token t) async {
    final issuer = TextEditingController(text: t.issuer);
    final account = TextEditingController(text: t.account);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Rename'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: issuer, decoration: const InputDecoration(labelText: 'Issuer')),
          const SizedBox(height: 8),
          TextField(controller: account, decoration: const InputDecoration(labelText: 'Account')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) await appState.rename(t.id, issuer.text, account.text);
  }

  Future<void> _deleteDialog(Token t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete ${t.title()}?'),
        content: Text(t.deviceBound
            ? 'This token is device-bound. You will need a new enrollment code to get it back.'
            : 'Make sure you have another way to sign in.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await appState.delete(t.id);
      _toast('Deleted');
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = appState.tokens;
    final q = _search.toLowerCase();
    final list = q.isEmpty
        ? all
        : all.where((t) => ('${t.issuer} ${t.account}').toLowerCase().contains(q)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('DeviceOTP'),
        actions: [
          IconButton(
              tooltip: 'Device ID',
              icon: const Icon(Icons.badge_outlined),
              onPressed: () => showDeviceIdSheet(context)),
          IconButton(
              tooltip: 'Import / Export',
              icon: const Icon(Icons.import_export),
              onPressed: () => showImportExportSheet(context, _toast)),
          IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => showSettingsSheet(context)),
          IconButton(
              tooltip: 'Lock',
              icon: const Icon(Icons.lock_outline),
              onPressed: () => appState.lock()),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          Expanded(
            child: all.isEmpty
                ? _empty(context)
                : ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final t = list[i];
                      final hidden = appState.settings['tapToReveal'] == true &&
                          t.type == OtpType.totp &&
                          !_revealed.contains(t.id);
                      return TokenTile(
                        token: t,
                        nowSeconds: _now,
                        hidden: hidden,
                        onTapCode: () => _onTapCode(t),
                        onHotp: () async {
                          final code = await appState.incrementHotp(t.id);
                          if (code.isNotEmpty) _toast('Code: $code');
                        },
                        onMenu: (m) => _onMenu(t, m),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddSheet(context, _toast),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _empty(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shield_outlined, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            const Text('No tokens yet'),
            const SizedBox(height: 4),
            Text('Tap + to scan a QR code or add one',
                style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          ],
        ),
      );
}
