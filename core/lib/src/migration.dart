// SPDX-License-Identifier: MIT
// Google Authenticator "Export accounts" format:
//   otpauth-migration://offline?data=<base64 protobuf>
// Parsed by hand to avoid a protobuf dependency.
import 'dart:convert';
import 'dart:typed_data';
import 'otp.dart';
import 'otpauth.dart';
import 'token.dart';

bool isMigrationUri(String text) =>
    text.trim().toLowerCase().startsWith('otpauth-migration://');

class MigrationResult {
  final List<Token> tokens;
  final int skipped;
  MigrationResult(this.tokens, this.skipped);
}

MigrationResult parseMigration(String raw) {
  final uri = Uri.parse(raw.trim());
  final data = uri.queryParameters['data'];
  if (data == null || data.isEmpty) {
    throw const FormatException('export code has no data');
  }
  Uint8List payload;
  try {
    payload = base64.decode(data);
  } catch (_) {
    payload = base64Url.decode(base64Url.normalize(data));
  }
  return _parsePayload(payload);
}

MigrationResult _parsePayload(Uint8List buf) {
  final r = _PbReader(buf);
  final tokens = <Token>[];
  var skipped = 0;
  while (r.more) {
    final tag = r.tag();
    if (tag == null) break;
    if (tag.field == 1 && tag.wire == 2) {
      final msg = r.bytesField();
      if (msg == null) break;
      final t = _parseOtpParameters(msg);
      if (t != null) {
        tokens.add(t);
      } else {
        skipped++;
      }
      continue;
    }
    if (!r.skip(tag.wire)) break;
  }
  return MigrationResult(tokens, skipped);
}

Token? _parseOtpParameters(Uint8List buf) {
  final r = _PbReader(buf);
  OtpType type = OtpType.totp;
  var algorithm = HashAlgo.sha1;
  var digits = defaultDigits;
  var counter = 0;
  Uint8List? secret;
  var account = '';
  var issuer = '';
  while (r.more) {
    final tag = r.tag();
    if (tag == null) return null;
    if (tag.field == 1 && tag.wire == 2) {
      secret = r.bytesField();
    } else if (tag.field == 2 && tag.wire == 2) {
      account = r.stringField() ?? account;
    } else if (tag.field == 3 && tag.wire == 2) {
      issuer = r.stringField() ?? issuer;
    } else if (tag.field == 4 && tag.wire == 0) {
      final v = r.varint();
      if (v == 2) {
        algorithm = HashAlgo.sha256;
      } else if (v == 3) {
        algorithm = HashAlgo.sha512;
      } else {
        algorithm = HashAlgo.sha1;
      }
    } else if (tag.field == 5 && tag.wire == 0) {
      final v = r.varint();
      digits = (v == 2) ? 8 : 6;
    } else if (tag.field == 6 && tag.wire == 0) {
      final v = r.varint();
      type = (v == 1) ? OtpType.hotp : OtpType.totp;
    } else if (tag.field == 7 && tag.wire == 0) {
      counter = r.varint() ?? 0;
    } else {
      if (!r.skip(tag.wire)) return null;
    }
  }
  if (secret == null || secret.isEmpty) return null;
  final t = Token(
    type: type,
    issuer: issuer,
    account: account,
    secret: secret,
    algorithm: algorithm,
    digits: digits,
    period: defaultPeriod,
    counter: counter,
  );
  if (t.normalize() != null) return null;
  if (t.issuer.isEmpty) {
    final parts = splitLabel(t.account);
    if (parts.$1.isNotEmpty) {
      t.issuer = parts.$1;
      t.account = parts.$2;
    }
  }
  return t;
}

class _Tag {
  final int field;
  final int wire;
  _Tag(this.field, this.wire);
}

class _PbReader {
  final Uint8List buf;
  int pos = 0;
  _PbReader(this.buf);

  bool get more => pos < buf.length;

  int? varint() {
    var x = 0;
    var s = 0;
    while (pos < buf.length) {
      final b = buf[pos];
      pos++;
      if (s >= 64) return null;
      x |= (b & 0x7f) << s;
      if (b < 0x80) return x;
      s += 7;
    }
    return null;
  }

  _Tag? tag() {
    final v = varint();
    if (v == null) return null;
    return _Tag(v >> 3, v & 7);
  }

  Uint8List? bytesField() {
    final n = varint();
    if (n == null || pos + n > buf.length) return null;
    final b = Uint8List.sublistView(buf, pos, pos + n);
    pos += n;
    return b;
  }

  String? stringField() {
    final b = bytesField();
    return b == null ? null : utf8.decode(b, allowMalformed: true);
  }

  bool skip(int wire) {
    switch (wire) {
      case 0:
        return varint() != null;
      case 2:
        return bytesField() != null;
      case 5:
        pos += 4;
        return pos <= buf.length;
      case 1:
        pos += 8;
        return pos <= buf.length;
    }
    return false;
  }
}
