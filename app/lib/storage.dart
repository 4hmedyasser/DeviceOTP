// SPDX-License-Identifier: MIT
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

/// Where the encrypted vault blob lives, identically on every platform:
/// the app's support directory. Nothing is ever written in plaintext.
class VaultStorage {
  File? _file;

  Future<File> _resolve() async {
    if (_file != null) return _file!;
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return _file = File('${dir.path}/vault.otpv');
  }

  Future<bool> exists() async => (await _resolve()).exists();

  Future<Uint8List> read() async => (await _resolve()).readAsBytes();

  Future<void> write(Uint8List bytes) async {
    final f = await _resolve();
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(f.path); // atomic replace
  }

  Future<String> path() async => (await _resolve()).path;
}
