// SPDX-License-Identifier: MIT
import 'package:flutter/material.dart';
import 'package:deviceotp_core/deviceotp_core.dart';
import '../main.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool? _hasVault;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    appState.vaultExists().then((v) => setState(() => _hasVault = v));
  }

  @override
  void dispose() {
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final create = _hasVault == false;
    final pw = _pw.text;
    setState(() => _error = null);
    if (create) {
      if (pw.length < 8) {
        setState(() => _error = 'Use at least 8 characters.');
        return;
      }
      if (pw != _pw2.text) {
        setState(() => _error = 'Passwords do not match.');
        return;
      }
    }
    setState(() => _busy = true);
    try {
      if (create) {
        await appState.create(pw);
      } else {
        await appState.unlock(pw);
      }
    } on WrongPasswordException {
      setState(() => _error = 'Wrong password.');
    } catch (e) {
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasVault == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final create = _hasVault == false;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 48),
                const SizedBox(height: 12),
                Text(create ? 'Create your vault' : 'DeviceOTP',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  create
                      ? 'Choose a master password. It encrypts your tokens on this device. There is no recovery if you forget it.'
                      : 'Enter your master password to unlock.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _pw,
                  obscureText: true,
                  autofocus: true,
                  decoration: InputDecoration(labelText: create ? 'New master password' : 'Master password'),
                  onSubmitted: (_) => create ? null : _submit(),
                ),
                if (create) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _pw2,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Repeat password'),
                    onSubmitted: (_) => _submit(),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(create ? 'Create vault' : 'Unlock'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
