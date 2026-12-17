// SPDX-License-Identifier: MIT
import 'base32.dart';
import 'otp.dart';
import 'token.dart';

bool isOtpauthUri(String text) =>
    text.trim().toLowerCase().startsWith('otpauth://');

(String, String) splitLabel(String label) {
  final i = label.indexOf(':');
  if (i < 0) return ('', label.trim());
  return (label.substring(0, i).trim(), label.substring(i + 1).trim());
}

/// Parses a single otpauth:// URI into a Token. Throws FormatException on error.
Token parseOtpauth(String raw) {
  final uri = Uri.parse(raw.trim());
  if (uri.scheme.toLowerCase() != 'otpauth') {
    throw const FormatException('not an otpauth URI');
  }
  final type = uri.host.toLowerCase() == 'hotp' ? OtpType.hotp : OtpType.totp;
  var label = uri.path;
  if (label.startsWith('/')) label = label.substring(1);
  label = Uri.decodeComponent(label);

  final q = uri.queryParameters;
  final secretStr = q['secret'];
  if (secretStr == null || secretStr.isEmpty) {
    throw const FormatException('otpauth URI has no secret');
  }
  final secret = decodeBase32(secretStr);

  var issuer = q['issuer'] ?? '';
  var account = label;
  final parts = splitLabel(label);
  if (parts.$1.isNotEmpty) {
    if (issuer.isEmpty) issuer = parts.$1;
    account = parts.$2;
  }

  final t = Token(
    type: type,
    issuer: issuer,
    account: account,
    secret: secret,
    algorithm: parseAlgo(q['algorithm'] ?? 'SHA1'),
    digits: int.tryParse(q['digits'] ?? '') ?? defaultDigits,
    period: int.tryParse(q['period'] ?? '') ?? defaultPeriod,
    counter: int.tryParse(q['counter'] ?? '') ?? 0,
  );
  final err = t.normalize();
  if (err != null) throw FormatException(err);
  return t;
}

/// Formats a Token as an otpauth:// URI.
String formatOtpauth(Token t) {
  final label = t.issuer.isNotEmpty ? '${t.issuer}:${t.account}' : t.account;
  final params = <String, String>{
    'secret': encodeBase32(t.secret),
    'algorithm': algoName(t.algorithm),
    'digits': '${t.digits}',
  };
  if (t.issuer.isNotEmpty) params['issuer'] = t.issuer;
  if (t.type == OtpType.hotp) {
    params['counter'] = '${t.counter}';
  } else {
    params['period'] = '${t.period}';
  }
  final uri = Uri(
    scheme: 'otpauth',
    host: t.type == OtpType.hotp ? 'hotp' : 'totp',
    path: '/$label',
    queryParameters: params,
  );
  return uri.toString();
}
