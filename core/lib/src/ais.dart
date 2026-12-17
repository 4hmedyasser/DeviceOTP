// SPDX-License-Identifier: MIT
// Clean-room reimplementation of the AIS / UB (ISAP) Mobile Token enrollment
// format used with some Cisco AnyConnect VPNs. Ported from the verified Go/Kotlin
// implementations.
//
//   pw        = D + D + sha256hex(D) + D + D        (D = 16 upper-hex device ID)
//   counter   = floor(unixSeconds / 36000) + idx    (10-hour issuance window)
//   cand      = HOTP(fromHex(pw), counter, 8, SHA512)
//   key       = PBKDF2-HMAC-SHA1(pw + cand, salt, 1000, 32)
//   profile   = AES-256-CBC-decrypt(base64(QR))     iv constant
//   profile fields: ver|flags|serial|SECRET(hex)|digits|period|algo|ocra|ocra
import 'dart:convert';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import 'crypto.dart';
import 'hexutil.dart';
import 'otp.dart';
import 'token.dart';

final Uint8List _aisSalt = fromHex('a40bc834d695f313');
final Uint8List _aisIv = fromHex('a40bc834d695f313a40bc834d695f313');
const int _windowSeconds = 36000;
const int _pbkdf2Iter = 1000;
const int _keyBytes = 32;
const int _hotpDigits = 8;
const int _minCt = 32;
const int _maxCt = 2048;

const int aisDefaultWinBack = 180; // ~75 days of 10-hour windows
const int aisDefaultWinFwd = 3;

enum AisReason { notAis, wrongDeviceOrExpired, malformed }

class AisException implements Exception {
  final AisReason reason;
  final String message;
  const AisException(this.reason, this.message);
  @override
  String toString() => message;
}

class AisResult {
  final Token token;
  final String rawProfile;
  AisResult(this.token, this.rawProfile);
}

String _sha256Hex(String s) {
  final d = SHA256Digest();
  final out = d.process(Uint8List.fromList(utf8.encode(s)));
  return toHex(out);
}

Uint8List? _tryBase64(String s) {
  try {
    return base64.decode(s);
  } catch (_) {
    try {
      return base64Url.decode(base64Url.normalize(s));
    } catch (_) {
      return null;
    }
  }
}

/// Heuristic: looks like an AIS/UB QR (base64 of an AES-CBC block multiple).
bool looksLikeAis(String text) {
  final t = text.trim();
  if (t.isEmpty || t.contains('://')) return false;
  final b = _tryBase64(stripWhitespace(t));
  if (b == null) return false;
  return b.length >= _minCt && b.length <= _maxCt && b.length % 16 == 0;
}

List<int> _windowOrder(int back, int fwd) {
  final out = <int>[0];
  for (var i = 1; i <= back || i <= fwd; i++) {
    if (i <= back) out.add(-i);
    if (i <= fwd) out.add(i);
  }
  return out;
}

/// Decrypts an AIS/UB enrollment QR for [deviceId]. CPU-heavy (PBKDF2 sweep):
/// run off the UI isolate. [nowSeconds] defaults to the current time.
AisResult decryptAis(
  String deviceId,
  String qrText, {
  int? nowSeconds,
  int winBack = aisDefaultWinBack,
  int winFwd = aisDefaultWinFwd,
}) {
  final d = _normDevice(deviceId);
  if (d == null) {
    throw const AisException(AisReason.malformed, 'device ID must be 16 hex characters');
  }
  final ct = _tryBase64(stripWhitespace(qrText.trim()));
  if (ct == null) {
    throw const AisException(AisReason.notAis, 'not a valid enrollment code');
  }
  if (ct.length % 16 != 0 || ct.length < _minCt || ct.length > _maxCt) {
    throw const AisException(AisReason.notAis, 'enrollment code has an unexpected size');
  }

  final pw = d + d + _sha256Hex(d) + d + d;
  final pwBytes = fromHex(pw); // 64 bytes HOTP key
  final now = nowSeconds ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
  final currentWindow = now ~/ _windowSeconds;

  for (final idx in _windowOrder(winBack, winFwd)) {
    final counter = currentWindow + idx;
    if (counter < 0) continue;
    final cand = hotp(pwBytes, counter, _hotpDigits, HashAlgo.sha512);
    final key = pbkdf2(
        Uint8List.fromList(utf8.encode(pw + cand)), _aisSalt, _pbkdf2Iter, _keyBytes, HashAlgo.sha1);
    Uint8List plain;
    try {
      plain = aesCbcDecrypt(key, _aisIv, Uint8List.fromList(ct));
    } catch (_) {
      continue;
    }
    final res = _parseProfile(plain, d);
    if (res != null) return res;
  }
  throw const AisException(AisReason.wrongDeviceOrExpired,
      'could not decrypt: the code may be for a different device ID, or issued outside the searched time window');
}

/// Builds an enrollment QR for a known secret (for tooling and tests).
String createAis(String deviceId, Uint8List secret, String serial, int digits, int period,
    HashAlgo algorithm, int atSeconds) {
  final d = _normDevice(deviceId);
  if (d == null) throw const AisException(AisReason.malformed, 'invalid device ID');
  final algoField = {HashAlgo.sha1: '0', HashAlgo.sha256: '1', HashAlgo.sha512: '2'}[algorithm]!;
  const suite = 'OCRA-1:HOTP-SHA1-8:QN08-T1M';
  final profile =
      '1|0::2|$serial|${toHex(secret, upper: true)}|$digits|$period|$algoField|$suite|$suite';

  final pw = d + d + _sha256Hex(d) + d + d;
  final pwBytes = fromHex(pw);
  final counter = atSeconds ~/ _windowSeconds;
  final cand = hotp(pwBytes, counter, _hotpDigits, HashAlgo.sha512);
  final key = pbkdf2(
      Uint8List.fromList(utf8.encode(pw + cand)), _aisSalt, _pbkdf2Iter, _keyBytes, HashAlgo.sha1);
  final ct = aesCbcEncrypt(key, _aisIv, Uint8List.fromList(utf8.encode(profile)));
  return base64.encode(ct);
}

AisResult? _parseProfile(Uint8List plain, String deviceId) {
  if (plain.isEmpty) return null;
  for (final b in plain) {
    if (b < 9 || b > 126) return null; // not printable -> wrong key
  }
  final text = utf8.decode(plain, allowMalformed: true);
  final f = text.split('|');
  if (f.length < 7) return null;
  Uint8List secret;
  try {
    secret = fromHex(f[3].trim());
  } catch (_) {
    return null;
  }
  if (secret.isEmpty || secret.length > maxSecretBytes) return null;
  final digits = int.tryParse(f[4].trim());
  if (digits == null || digits < minDigits || digits > maxDigits) return null;
  final period = int.tryParse(f[5].trim());
  if (period == null || period < minPeriod || period > maxPeriod) return null;
  var algorithm = HashAlgo.sha256; // ISAP default
  switch (f[6].trim()) {
    case '0':
      algorithm = HashAlgo.sha1;
      break;
    case '2':
      algorithm = HashAlgo.sha512;
      break;
  }
  final t = Token(
    type: OtpType.totp,
    issuer: 'AIS Token',
    account: f[2],
    secret: secret,
    algorithm: algorithm,
    digits: digits,
    period: period,
    deviceBound: true,
  );
  if (t.normalize() != null) return null;
  return AisResult(t, text);
}

String? _normDevice(String s) {
  var t = s.toUpperCase().replaceAll(RegExp(r'\s'), '').replaceAll('-', '');
  if (t.length != 16 || !RegExp(r'^[0-9A-F]{16}$').hasMatch(t)) return null;
  return t;
}
