// SPDX-License-Identifier: MIT
import 'dart:convert';
import 'dart:typed_data';
import 'ais.dart';
import 'crypto.dart';
import 'migration.dart';
import 'otpauth.dart';
import 'token.dart';
import 'vault.dart' show WrongPasswordException;

enum ImportKind { otpauth, migration, ais, encryptedBackup, unknown }

const _backupPrefix = 'otpvault-backup.v1\n';
const int _scryptN = 32768;
const int _scryptR = 8;
const int _scryptP = 1;
final Uint8List _aad = Uint8List.fromList(utf8.encode('deviceotp-backup-v1'));

bool isEncryptedBackup(String text) => text.trimLeft().startsWith(_backupPrefix);

ImportKind detect(String text) {
  final t = text.trim();
  if (t.isEmpty) return ImportKind.unknown;
  if (isMigrationUri(t)) return ImportKind.migration;
  if (isEncryptedBackup(t)) return ImportKind.encryptedBackup;
  if (isOtpauthUri(t)) return ImportKind.otpauth;
  if (looksLikeAis(t)) return ImportKind.ais;
  return ImportKind.unknown;
}

/// Encodes tokens as a newline-separated otpauth:// list.
String encodeTokenList(List<Token> tokens) =>
    tokens.map(formatOtpauth).join('\n');

/// Parses a newline-separated otpauth:// list; invalid lines are skipped.
(List<Token>, int) decodeTokenList(String text) {
  final tokens = <Token>[];
  var skipped = 0;
  for (final raw in text.split(RegExp(r'[\r\n]+'))) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (!isOtpauthUri(line)) {
      skipped++;
      continue;
    }
    try {
      tokens.add(parseOtpauth(line));
    } catch (_) {
      skipped++;
    }
  }
  return (tokens, skipped);
}

/// Password-encrypted backup wrapping an otpauth list (scrypt + AES-GCM).
String encryptBackup(List<Token> tokens, String password) {
  final salt = randomBytes(16);
  final nonce = randomBytes(12);
  final key = scryptKey(
      Uint8List.fromList(utf8.encode(password)), salt, _scryptN, _scryptR, _scryptP, 32);
  final plain = Uint8List.fromList(utf8.encode(encodeTokenList(tokens)));
  final ct = aesGcmEncrypt(key, nonce, plain, _aad);
  final blob = Uint8List.fromList([...salt, ...nonce, ...ct]);
  return _backupPrefix + base64.encode(blob);
}

(List<Token>, int) decryptBackup(String text, String password) {
  final body = text.trimLeft().substring(_backupPrefix.length).trim();
  final blob = base64.decode(body);
  if (blob.length < 16 + 12 + 16) {
    throw const FormatException('backup is too short or corrupt');
  }
  final salt = Uint8List.sublistView(blob, 0, 16);
  final nonce = Uint8List.sublistView(blob, 16, 28);
  final ct = Uint8List.sublistView(blob, 28);
  final key = scryptKey(
      Uint8List.fromList(utf8.encode(password)), salt, _scryptN, _scryptR, _scryptP, 32);
  Uint8List plain;
  try {
    plain = aesGcmDecrypt(key, nonce, Uint8List.fromList(ct), _aad);
  } catch (_) {
    throw WrongPasswordException();
  }
  return decodeTokenList(utf8.decode(plain));
}
