// SPDX-License-Identifier: MIT
import 'dart:math';
import 'dart:typed_data';
import 'base32.dart';
import 'otp.dart';

enum OtpType { totp, hotp }

const int minDigits = 6;
const int maxDigits = 8;
const int minPeriod = 1;
const int maxPeriod = 300;
const int defaultDigits = 6;
const int defaultPeriod = 30;
const int maxSecretBytes = 1024;

final _rng = Random.secure();

String newId() {
  const chars = '0123456789abcdef';
  final sb = StringBuffer();
  for (var i = 0; i < 32; i++) {
    sb.write(chars[_rng.nextInt(16)]);
  }
  return sb.toString();
}

class Token {
  String id;
  OtpType type;
  String issuer;
  String account;
  Uint8List secret;
  HashAlgo algorithm;
  int digits;
  int period;
  int counter;
  bool deviceBound;
  bool favorite;
  int createdAt;

  Token({
    String? id,
    this.type = OtpType.totp,
    this.issuer = '',
    this.account = '',
    required this.secret,
    this.algorithm = HashAlgo.sha1,
    this.digits = defaultDigits,
    this.period = defaultPeriod,
    this.counter = 0,
    this.deviceBound = false,
    this.favorite = false,
    int? createdAt,
  })  : id = id ?? newId(),
        createdAt = createdAt ?? DateTime.now().millisecondsSinceEpoch;

  /// Validates and clamps fields. Returns null if OK, else an error message.
  String? normalize() {
    if (secret.isEmpty) return 'secret is empty';
    if (secret.length > maxSecretBytes) return 'secret too long';
    if (digits < minDigits || digits > maxDigits) return 'digits out of range';
    if (type == OtpType.totp && (period < minPeriod || period > maxPeriod)) {
      return 'period out of range';
    }
    issuer = issuer.trim();
    account = account.trim();
    return null;
  }

  String title() => issuer.isNotEmpty ? issuer : (account.isNotEmpty ? account : 'Untitled');

  /// True if two tokens are the same credential (for de-duplication).
  bool sameCredential(Token o) {
    if (type != o.type || digits != o.digits || algorithm != o.algorithm) return false;
    if (type == OtpType.totp && period != o.period) return false;
    if (secret.length != o.secret.length) return false;
    for (var i = 0; i < secret.length; i++) {
      if (secret[i] != o.secret[i]) return false;
    }
    return issuer.toLowerCase() == o.issuer.toLowerCase() &&
        account.toLowerCase() == o.account.toLowerCase();
  }

  /// Current code at the given unix time (seconds). For HOTP, uses [counter].
  String codeAt(int unixSeconds) {
    if (type == OtpType.hotp) {
      return hotp(secret, counter, digits, algorithm);
    }
    return totpCode(secret, unixSeconds, period, digits, algorithm);
  }

  Token clone() => Token(
        id: id,
        type: type,
        issuer: issuer,
        account: account,
        secret: Uint8List.fromList(secret),
        algorithm: algorithm,
        digits: digits,
        period: period,
        counter: counter,
        deviceBound: deviceBound,
        favorite: favorite,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type == OtpType.hotp ? 'hotp' : 'totp',
        'issuer': issuer,
        'account': account,
        'secret': encodeBase32(secret),
        'algorithm': algoName(algorithm),
        'digits': digits,
        'period': period,
        'counter': counter,
        'deviceBound': deviceBound,
        'favorite': favorite,
        'createdAt': createdAt,
      };

  factory Token.fromJson(Map<String, dynamic> m) => Token(
        id: m['id'] as String?,
        type: (m['type'] == 'hotp') ? OtpType.hotp : OtpType.totp,
        issuer: (m['issuer'] ?? '') as String,
        account: (m['account'] ?? '') as String,
        secret: decodeBase32(m['secret'] as String),
        algorithm: parseAlgo((m['algorithm'] ?? 'SHA1') as String),
        digits: (m['digits'] ?? defaultDigits) as int,
        period: (m['period'] ?? defaultPeriod) as int,
        counter: (m['counter'] ?? 0) as int,
        deviceBound: (m['deviceBound'] ?? false) as bool,
        favorite: (m['favorite'] ?? false) as bool,
        createdAt: m['createdAt'] as int?,
      );
}
