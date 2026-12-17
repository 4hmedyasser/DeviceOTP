// SPDX-License-Identifier: MIT
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:deviceotp_core/deviceotp_core.dart';
import '../main.dart';
import '../qr/qr_source.dart';

Future<void> showAddSheet(BuildContext context, void Function(String) toast) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: FractionallySizedBox(
        heightFactor: 0.9,
        child: _AddBody(toast: toast),
      ),
    ),
  );
}

/// Shared import follow-up handler: prompts for a backup password or a device ID
/// when the imported material needs one, then retries.
Future<void> runImport(BuildContext context, String text, void Function(String) toast,
    {String? password, String? deviceIdInput}) async {
  if (text.trim().isEmpty) {
    toast('Nothing to import');
    return;
  }
  final out = await appState.importText(text, password: password, deviceIdInput: deviceIdInput);
  if (!context.mounted) return;

  if (out.needsPassword) {
    final pw = await _prompt(context, out.wrongPassword ? 'Wrong password — try again' : 'This backup is encrypted',
        'Backup password', obscure: true);
    if (pw == null) return;
    if (context.mounted) await runImport(context, text, toast, password: pw, deviceIdInput: deviceIdInput);
    return;
  }
  if (out.needsDeviceId) {
    final did = await _prompt(context, 'AIS / UB token', 'Device ID',
        initial: deviceIdInput ?? appState.deviceId,
        helper: out.wrongDevice ? 'Could not decrypt with that device ID.' : null);
    if (did == null) return;
    if (context.mounted) await runImport(context, text, toast, password: password, deviceIdInput: did);
    return;
  }
  if (out.error != null) {
    toast(out.error!);
    return;
  }
  Navigator.of(context).popUntil((r) => r.isFirst);
  var msg = 'Imported ${out.added} token${out.added == 1 ? '' : 's'}';
  if (out.duplicates > 0) msg += ', skipped ${out.duplicates} duplicate${out.duplicates == 1 ? '' : 's'}';
  toast(msg);
}

Future<String?> _prompt(BuildContext context, String title, String label,
    {bool obscure = false, String? initial, String? helper}) {
  final c = TextEditingController(text: initial ?? '');
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        obscureText: obscure,
        autofocus: true,
        decoration: InputDecoration(labelText: label, helperText: helper),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('OK')),
      ],
    ),
  );
}

class _AddBody extends StatelessWidget {
  final void Function(String) toast;
  const _AddBody({required this.toast});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('Add token', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          ),
          const TabBar(
            isScrollable: true,
            tabs: [Tab(text: 'Scan'), Tab(text: 'Paste'), Tab(text: 'Manual'), Tab(text: 'AIS / UB')],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _ScanTab(toast: toast),
                _PasteTab(toast: toast),
                const _ManualTab(),
                _AisTab(toast: toast),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanTab extends StatelessWidget {
  final void Function(String) toast;
  const _ScanTab({required this.toast});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (QrCapabilities.cameraSupported)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 240,
                child: MobileScanner(
                  onDetect: (capture) {
                    for (final b in capture.barcodes) {
                      final v = b.rawValue;
                      if (v != null && v.isNotEmpty) {
                        runImport(context, v, toast);
                        break;
                      }
                    }
                  },
                ),
              ),
            ),
          if (QrCapabilities.screenCaptureSupported)
            Column(
              children: [
                const Icon(Icons.crop_free, size: 56),
                const SizedBox(height: 8),
                const Text('Capture a QR code shown on this screen.', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.screenshot_monitor),
                  label: const Text('Capture from screen'),
                  onPressed: () async {
                    final text = await captureScreenRegionAndDecode();
                    if (!context.mounted) return;
                    if (text == null) {
                      toast('No QR code found in the selection');
                    } else {
                      await runImport(context, text, toast);
                    }
                  },
                ),
              ],
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.image_outlined),
            label: const Text('Choose an image'),
            onPressed: () async {
              final text = await pickImageAndDecode();
              if (!context.mounted) return;
              if (text == null) {
                toast('No QR code found in that image');
              } else {
                await runImport(context, text, toast);
              }
            },
          ),
          const SizedBox(height: 8),
          Text('Standard, Google Authenticator export, or AIS/UB QR codes.',
              style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _PasteTab extends StatefulWidget {
  final void Function(String) toast;
  const _PasteTab({required this.toast});
  @override
  State<_PasteTab> createState() => _PasteTabState();
}

class _PasteTabState extends State<_PasteTab> {
  final _c = TextEditingController();
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Paste otpauth://, a Google Authenticator export link, an AIS/UB code, or a backup.',
              style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          TextField(controller: _c, maxLines: 5, decoration: const InputDecoration(hintText: 'Paste here')),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => runImport(context, _c.text, widget.toast), child: const Text('Import')),
        ],
      ),
    );
  }
}

class _ManualTab extends StatefulWidget {
  const _ManualTab();
  @override
  State<_ManualTab> createState() => _ManualTabState();
}

class _ManualTabState extends State<_ManualTab> {
  final _issuer = TextEditingController();
  final _account = TextEditingController();
  final _secret = TextEditingController();
  OtpType _type = OtpType.totp;
  HashAlgo _algo = HashAlgo.sha1;
  int _digits = 6;
  final _period = TextEditingController(text: '30');

  Future<void> _add() async {
    try {
      final secret = decodeBase32(_secret.text.trim());
      final t = Token(
        type: _type,
        issuer: _issuer.text.trim(),
        account: _account.text.trim(),
        secret: secret,
        algorithm: _algo,
        digits: _digits,
        period: int.tryParse(_period.text) ?? 30,
      );
      final err = t.normalize();
      if (err != null) throw FormatException(err);
      await appState.addToken(t);
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Invalid: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(controller: _issuer, decoration: const InputDecoration(labelText: 'Issuer (e.g. GitHub)')),
          const SizedBox(height: 10),
          TextField(controller: _account, decoration: const InputDecoration(labelText: 'Account')),
          const SizedBox(height: 10),
          TextField(controller: _secret, decoration: const InputDecoration(labelText: 'Secret (Base32)')),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<OtpType>(
                value: _type,
                decoration: const InputDecoration(labelText: 'Type'),
                items: const [
                  DropdownMenuItem(value: OtpType.totp, child: Text('TOTP (time)')),
                  DropdownMenuItem(value: OtpType.hotp, child: Text('HOTP (counter)')),
                ],
                onChanged: (v) => setState(() => _type = v!),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<HashAlgo>(
                value: _algo,
                decoration: const InputDecoration(labelText: 'Algorithm'),
                items: const [
                  DropdownMenuItem(value: HashAlgo.sha1, child: Text('SHA1')),
                  DropdownMenuItem(value: HashAlgo.sha256, child: Text('SHA256')),
                  DropdownMenuItem(value: HashAlgo.sha512, child: Text('SHA512')),
                ],
                onChanged: (v) => setState(() => _algo = v!),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                value: _digits,
                decoration: const InputDecoration(labelText: 'Digits'),
                items: const [
                  DropdownMenuItem(value: 6, child: Text('6')),
                  DropdownMenuItem(value: 7, child: Text('7')),
                  DropdownMenuItem(value: 8, child: Text('8')),
                ],
                onChanged: (v) => setState(() => _digits = v!),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _period,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Period (s)'),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          FilledButton(onPressed: _add, child: const Text('Add')),
        ],
      ),
    );
  }
}

class _AisTab extends StatefulWidget {
  final void Function(String) toast;
  const _AisTab({required this.toast});
  @override
  State<_AisTab> createState() => _AisTabState();
}

class _AisTabState extends State<_AisTab> {
  late final _device = TextEditingController(text: appState.deviceId);
  final _code = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Import an AIS / UB (ISAP) Mobile Token. For a new enrollment, send your device ID to your admin and paste the code they issue. To migrate an existing token, enter the device ID the AIS/UB app showed.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(controller: _device, decoration: const InputDecoration(labelText: 'Device ID')),
          const SizedBox(height: 10),
          TextField(controller: _code, maxLines: 4, decoration: const InputDecoration(labelText: 'Enrollment code')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => runImport(context, _code.text, widget.toast, deviceIdInput: _device.text),
            child: const Text('Import'),
          ),
        ],
      ),
    );
  }
}
