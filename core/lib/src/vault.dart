// SPDX-License-Identifier: MIT
// Encrypted vault blob (scrypt + AES-256-GCM). Pure codec: no file I/O — the
// app layer decides where the bytes live (file on desktop, secure dir on mobile).
import 'dart:convert';
import 'dart:typed_data';
import 'crypto.dart';
import 'token.dart';

const _magic = 'OTPVLT'; // 6 bytes
const int _ver = 1;
const int _scryptN = 32768;
const int _scryptR = 8;
const int _scryptP = 1;
const int _saltLen = 16;
const int _nonceLen = 12;
const int _keyLen = 32;
final Uint8List _aad = Uint8List.fromList(utf8.encode('deviceotp-vault-v1'));

class WrongPasswordException implements Exception {
  @override
  String toString() => 'wrong password';
}

class VaultData {
  String deviceId;
  Map<String, dynamic> settings;
  List<Token> tokens;
  VaultData({required this.deviceId, Map<String, dynamic>? settings, List<Token>? tokens})
      : settings = settings ?? {},
        tokens = tokens ?? [];

  Map<String, dynamic> toJson() => {
        'deviceId': deviceId,
        'settings': settings,
        'tokens': tokens.map((t) => t.toJson()).toList(),
      };

  factory VaultData.fromJson(Map<String, dynamic> m) => VaultData(
        deviceId: (m['deviceId'] ?? '') as String,
        settings: (m['settings'] as Map?)?.cast<String, dynamic>() ?? {},
        tokens: ((m['tokens'] as List?) ?? [])
            .map((e) => Token.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
      );
}

Uint8List encryptVault(VaultData data, String password) {
  final salt = randomBytes(_saltLen);
  final nonce = randomBytes(_nonceLen);
  final key = scryptKey(
      Uint8List.fromList(utf8.encode(password)), salt, _scryptN, _scryptR, _scryptP, _keyLen);
  final plain = Uint8List.fromList(utf8.encode(jsonEncode(data.toJson())));
  final ct = aesGcmEncrypt(key, nonce, plain, _aad);

  final header = <int>[...utf8.encode(_magic), _ver];
  return Uint8List.fromList([...header, ...salt, ...nonce, ...ct]);
}

VaultData decryptVault(Uint8List blob, String password) {
  final headerLen = _magic.length + 1;
  if (blob.length < headerLen + _saltLen + _nonceLen + 16) {
    throw const FormatException('vault file is too short or corrupt');
  }
  final magic = utf8.decode(blob.sublist(0, _magic.length), allowMalformed: true);
  if (magic != _magic) {
    throw const FormatException('not a DeviceOTP vault file');
  }
  var o = headerLen;
  final salt = Uint8List.sublistView(blob, o, o + _saltLen);
  o += _saltLen;
  final nonce = Uint8List.sublistView(blob, o, o + _nonceLen);
  o += _nonceLen;
  final ct = Uint8List.sublistView(blob, o);
  final key = scryptKey(
      Uint8List.fromList(utf8.encode(password)), salt, _scryptN, _scryptR, _scryptP, _keyLen);
  Uint8List plain;
  try {
    plain = aesGcmDecrypt(key, nonce, Uint8List.fromList(ct), _aad);
  } catch (_) {
    throw WrongPasswordException();
  }
  final map = (jsonDecode(utf8.decode(plain)) as Map).cast<String, dynamic>();
  return VaultData.fromJson(map);
}
