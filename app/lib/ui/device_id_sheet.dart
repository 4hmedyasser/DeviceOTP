// SPDX-License-Identifier: MIT
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:deviceotp_core/deviceotp_core.dart';
import '../main.dart';

Future<void> showDeviceIdSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        final id = appState.deviceId;
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Your device ID', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text('Send this to your administrator to enrol a device-bound (AIS/UB) token.',
                  textAlign: TextAlign.center, style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 16),
              SelectableText(formatDeviceId(id),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 22, letterSpacing: 2)),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: QrImageView(data: id, size: 180),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy'),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: id));
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('Device ID copied')));
                    },
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reset'),
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: ctx,
                        builder: (c) => AlertDialog(
                          title: const Text('New device ID?'),
                          content: const Text(
                              'Enrollment codes made for the current ID will stop working.'),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Reset')),
                          ],
                        ),
                      );
                      if (ok == true) {
                        await appState.resetDeviceId();
                        setSheet(() {});
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> showQrDialog(BuildContext context, Token t) {
  return showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(t.title()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Scan with another authenticator to copy this token.',
              textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: QrImageView(data: formatOtpauth(t), size: 200),
          ),
        ],
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done'))],
    ),
  );
}
