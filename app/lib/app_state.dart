// SPDX-License-Identifier: MIT
import 'package:flutter/foundation.dart';
import 'package:deviceotp_core/deviceotp_core.dart';
import 'storage.dart';

/// Result of an import attempt, used to drive follow-up prompts in the UI.
class ImportOutcome {
  final int added;
  final int duplicates;
  final int skipped;
  final bool needsPassword;
  final bool wrongPassword;
  final bool needsDeviceId;
  final bool wrongDevice;
  final String? error;
  const ImportOutcome({
    this.added = 0,
    this.duplicates = 0,
    this.skipped = 0,
    this.needsPassword = false,
    this.wrongPassword = false,
    this.needsDeviceId = false,
    this.wrongDevice = false,
    this.error,
  });
}

// Top-level for compute(): AIS decryption is CPU-heavy, so it runs in an isolate.
Map<String, dynamic>? _aisIsolate(Map<String, dynamic> args) {
  try {
    final res = decryptAis(args['device'] as String, args['qr'] as String);
    return res.token.toJson();
  } on AisException catch (e) {
    return {'_error': e.reason.index};
  }
}

class AppState extends ChangeNotifier {
  final _storage = VaultStorage();
  VaultData? _data;
  String? _password;

  bool get hasVaultLoaded => _data != null;
  bool get unlocked => _data != null;
  String get deviceId => _data?.deviceId ?? '';
  List<Token> get tokens => _data?.tokens ?? const [];
  Map<String, dynamic> get settings => _data?.settings ?? const {};

  Future<bool> vaultExists() => _storage.exists();
  Future<String> vaultPath() => _storage.path();

  Future<void> create(String password) async {
    final data = VaultData(
      deviceId: generateDeviceId(),
      settings: {'theme': 'system', 'tapToReveal': false},
      tokens: [],
    );
    _data = data;
    _password = password;
    await _save();
    notifyListeners();
  }

  Future<void> unlock(String password) async {
    final blob = await _storage.read();
    final data = decryptVault(blob, password); // throws WrongPasswordException
    _data = data;
    _password = password;
    notifyListeners();
  }

  void lock() {
    _data = null;
    _password = null;
    notifyListeners();
  }

  Future<void> _save() async {
    await _storage.write(encryptVault(_data!, _password!));
  }

  Future<void> changePassword(String newPassword) async {
    _password = newPassword;
    await _save();
  }

  Future<void> resetDeviceId() async {
    _data!.deviceId = generateDeviceId();
    await _save();
    notifyListeners();
  }

  Future<void> setSetting(String key, dynamic value) async {
    _data!.settings[key] = value;
    await _save();
    notifyListeners();
  }

  // ---- token operations ----
  Future<int> addAll(List<Token> incoming) async {
    var added = 0;
    for (final t in incoming) {
      if (tokens.any((e) => e.sameCredential(t))) continue;
      _data!.tokens.add(t);
      added++;
    }
    if (added > 0) {
      await _save();
      notifyListeners();
    }
    return added;
  }

  Future<void> addToken(Token t) async {
    _data!.tokens.add(t);
    await _save();
    notifyListeners();
  }

  Future<void> rename(String id, String issuer, String account) async {
    final t = _byId(id);
    if (t == null) return;
    t.issuer = issuer;
    t.account = account;
    await _save();
    notifyListeners();
  }

  Future<void> setFavorite(String id, bool fav) async {
    _byId(id)?.favorite = fav;
    await _save();
    notifyListeners();
  }

  Future<void> delete(String id) async {
    _data!.tokens.removeWhere((t) => t.id == id);
    await _save();
    notifyListeners();
  }

  Future<void> move(String id, int delta) async {
    final i = _data!.tokens.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final j = (i + delta).clamp(0, _data!.tokens.length - 1);
    if (i == j) return;
    final t = _data!.tokens.removeAt(i);
    _data!.tokens.insert(j, t);
    await _save();
    notifyListeners();
  }

  Future<String> incrementHotp(String id) async {
    final t = _byId(id);
    if (t == null || t.type != OtpType.hotp) return '';
    t.counter += 1;
    await _save();
    notifyListeners();
    return t.codeAt(0);
  }

  Token? _byId(String id) {
    for (final t in _data!.tokens) {
      if (t.id == id) return t;
    }
    return null;
  }

  // ---- export ----
  String exportPlain() => encodeTokenList(tokens);
  String exportBackup(String password) => encryptBackup(tokens, password);

  // ---- import ----
  Future<ImportOutcome> importText(String text, {String? password, String? deviceIdInput}) async {
    final kind = detect(text);
    switch (kind) {
      case ImportKind.migration:
        final res = parseMigration(text);
        final added = await addAll(res.tokens);
        return ImportOutcome(
            added: added, duplicates: res.tokens.length - added, skipped: res.skipped);
      case ImportKind.otpauth:
        final (toks, skipped) = decodeTokenList(
            isOtpauthUri(text.trim().split(RegExp(r'[\r\n]+')).first) ? text : text);
        final added = await addAll(toks);
        return ImportOutcome(added: added, duplicates: toks.length - added, skipped: skipped);
      case ImportKind.encryptedBackup:
        if (password == null || password.isEmpty) {
          return const ImportOutcome(needsPassword: true);
        }
        try {
          final (toks, skipped) = decryptBackup(text, password);
          final added = await addAll(toks);
          return ImportOutcome(added: added, duplicates: toks.length - added, skipped: skipped);
        } on WrongPasswordException {
          return const ImportOutcome(needsPassword: true, wrongPassword: true);
        }
      case ImportKind.ais:
        final device = (deviceIdInput == null || deviceIdInput.trim().isEmpty)
            ? deviceId
            : deviceIdInput.trim();
        final result = await compute(_aisIsolate, {'device': device, 'qr': text});
        if (result == null || result.containsKey('_error')) {
          return const ImportOutcome(needsDeviceId: true, wrongDevice: true);
        }
        final t = Token.fromJson(result);
        final added = await addAll([t]);
        return ImportOutcome(added: added, duplicates: 1 - added);
      case ImportKind.unknown:
        return const ImportOutcome(
            error: "This doesn't look like a QR code or token we recognise.");
    }
  }
}
