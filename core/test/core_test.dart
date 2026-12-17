// SPDX-License-Identifier: MIT
import 'dart:convert';
import 'dart:typed_data';
import 'package:deviceotp_core/deviceotp_core.dart';
import 'package:test/test.dart';

Uint8List ascii(String s) => Uint8List.fromList(utf8.encode(s));

void main() {
  group('HOTP RFC 4226', () {
    final key = ascii('12345678901234567890');
    final expected = [
      '755224', '287082', '359152', '969429', '338314',
      '254676', '287922', '162583', '399871', '520489',
    ];
    test('counters 0..9', () {
      for (var i = 0; i < expected.length; i++) {
        expect(hotp(key, i, 6, HashAlgo.sha1), equals(expected[i]));
      }
    });
  });

  group('TOTP RFC 6238', () {
    final sha1Key = ascii('12345678901234567890');
    final sha256Key = ascii('12345678901234567890123456789012');
    final sha512Key = ascii('1234567890123456789012345678901234567890123456789012345678901234');
    test('t=59', () {
      expect(totpCode(sha1Key, 59, 30, 8, HashAlgo.sha1), equals('94287082'));
      expect(totpCode(sha256Key, 59, 30, 8, HashAlgo.sha256), equals('46119246'));
      expect(totpCode(sha512Key, 59, 30, 8, HashAlgo.sha512), equals('90693936'));
    });
    test('t=1111111109', () {
      expect(totpCode(sha1Key, 1111111109, 30, 8, HashAlgo.sha1), equals('07081804'));
      expect(totpCode(sha256Key, 1111111109, 30, 8, HashAlgo.sha256), equals('68084774'));
      expect(totpCode(sha512Key, 1111111109, 30, 8, HashAlgo.sha512), equals('25091201'));
    });
  });

  group('Base32 RFC 4648', () {
    test('foobar', () {
      expect(encodeBase32(ascii('foobar')), equals('MZXW6YTBOI'));
      expect(utf8.decode(decodeBase32('MZXW6YTBOI')), equals('foobar'));
    });
    test('round-trip random', () {
      final b = randomBytes(33);
      expect(decodeBase32(encodeBase32(b)), equals(b));
    });
  });

  group('Device ID', () {
    test('generate is 16 hex', () {
      final id = generateDeviceId();
      expect(id.length, equals(16));
      expect(RegExp(r'^[0-9A-F]{16}$').hasMatch(id), isTrue);
    });
    test('normalize spaces + lookalikes', () {
      expect(normalizeDeviceId('e663 304c 0c07 a01b'), equals('E663304C0C07A01B'));
      // O->0, I->1, L->1
      expect(normalizeDeviceId('OIL0304C0C07A01B'), equals('0110304C0C07A01B'));
      expect(normalizeDeviceId('too-short'), isNull);
    });
    test('format groups', () {
      expect(formatDeviceId('E663304C0C07A01B'), equals('E663 304C 0C07 A01B'));
    });
  });

  group('otpauth', () {
    test('round-trip', () {
      final t = Token(
        type: OtpType.totp,
        issuer: 'GitHub',
        account: 'me@example.com',
        secret: decodeBase32('JBSWY3DPEHPK3PXP'),
        algorithm: HashAlgo.sha256,
        digits: 8,
        period: 30,
      );
      final uri = formatOtpauth(t);
      final back = parseOtpauth(uri);
      expect(back.issuer, equals('GitHub'));
      expect(back.account, equals('me@example.com'));
      expect(back.digits, equals(8));
      expect(back.algorithm, equals(HashAlgo.sha256));
      expect(back.secret, equals(t.secret));
    });
    test('rejects non-otpauth', () {
      expect(() => parseOtpauth('https://example.com'), throwsFormatException);
    });
  });

  group('AIS/UB round-trip', () {
    test('create then decrypt recovers secret and code', () {
      final device = 'E663304C0C07A01B';
      final secret = Uint8List.fromList(List<int>.generate(20, (i) => (i * 7 + 3) & 0xff));
      final at = 1765000000; // fixed timestamp
      final qr = createAis(device, secret, 'SERIAL123', 8, 60, HashAlgo.sha256, at);
      expect(looksLikeAis(qr), isTrue);

      final res = decryptAis(device, qr, nowSeconds: at, winBack: 5, winFwd: 5);
      expect(res.token.secret, equals(secret));
      expect(res.token.digits, equals(8));
      expect(res.token.period, equals(60));
      expect(res.token.algorithm, equals(HashAlgo.sha256));
      expect(res.token.deviceBound, isTrue);
      // code is reproducible
      final c1 = res.token.codeAt(at);
      final c2 = totpCode(secret, at, 60, 8, HashAlgo.sha256);
      expect(c1, equals(c2));
    });
    test('wrong device id fails', () {
      final qr = createAis('E663304C0C07A01B',
          Uint8List.fromList(List.filled(20, 9)), 'S', 6, 30, HashAlgo.sha1, 1765000000);
      expect(
        () => decryptAis('4E6B82235838EC3B', qr, nowSeconds: 1765000000, winBack: 5, winFwd: 5),
        throwsA(isA<AisException>()),
      );
    });
  });

  group('Vault', () {
    test('encrypt/decrypt round-trip', () {
      final data = VaultData(deviceId: 'E663304C0C07A01B', settings: {'theme': 'dark'}, tokens: [
        Token(issuer: 'A', account: 'a', secret: decodeBase32('JBSWY3DPEHPK3PXP')),
      ]);
      final blob = encryptVault(data, 'correct horse');
      final back = decryptVault(blob, 'correct horse');
      expect(back.deviceId, equals('E663304C0C07A01B'));
      expect(back.settings['theme'], equals('dark'));
      expect(back.tokens.length, equals(1));
      expect(back.tokens[0].issuer, equals('A'));
    });
    test('wrong password throws', () {
      final blob = encryptVault(VaultData(deviceId: 'X', tokens: []), 'pw-one');
      expect(() => decryptVault(blob, 'pw-two'), throwsA(isA<WrongPasswordException>()));
    });
  });

  group('Backup', () {
    final tokens = [
      Token(issuer: 'GitHub', account: 'me', secret: decodeBase32('JBSWY3DPEHPK3PXP')),
      Token(issuer: 'AWS', account: 'admin', secret: decodeBase32('GEZDGNBVGY3TQOJQ'), digits: 8),
    ];
    test('encrypted backup round-trip', () {
      final text = encryptBackup(tokens, 'backup-pass');
      expect(isEncryptedBackup(text), isTrue);
      expect(detect(text), equals(ImportKind.encryptedBackup));
      final (got, skipped) = decryptBackup(text, 'backup-pass');
      expect(skipped, equals(0));
      expect(got.length, equals(2));
      expect(got[0].issuer, equals('GitHub'));
    });
    test('plain list round-trip', () {
      final list = encodeTokenList(tokens);
      expect(detect(list), equals(ImportKind.otpauth));
      final (got, _) = decodeTokenList(list);
      expect(got.length, equals(2));
    });
    test('wrong backup password throws', () {
      final text = encryptBackup(tokens, 'right');
      expect(() => decryptBackup(text, 'wrong'), throwsA(isA<WrongPasswordException>()));
    });
  });

  group('Google Authenticator migration', () {
    test('parses a hand-built payload', () {
      final secret = Uint8List.fromList([0xde, 0xad, 0xbe, 0xef, 1, 2, 3, 4, 5, 6]);
      final otpParams = _pb()
        ..bytes(1, secret)
        ..str(2, 'alice@example.com')
        ..str(3, 'ACME')
        ..vint(4, 1) // SHA1
        ..vint(5, 1) // 6 digits
        ..vint(6, 2); // TOTP
      final payload = _pb()..bytes(1, otpParams.bytes_());
      final data = base64.encode(payload.bytes_());
      final uri = 'otpauth-migration://offline?data=${Uri.encodeComponent(data)}';
      expect(isMigrationUri(uri), isTrue);
      final res = parseMigration(uri);
      expect(res.skipped, equals(0));
      expect(res.tokens.length, equals(1));
      final t = res.tokens.first;
      expect(t.secret, equals(secret));
      expect(t.issuer, equals('ACME'));
      expect(t.account, equals('alice@example.com'));
      expect(t.algorithm, equals(HashAlgo.sha1));
      expect(t.type, equals(OtpType.totp));
    });
  });
}

// Tiny protobuf writer for building test payloads.
class _pb {
  final BytesBuilder _b = BytesBuilder();
  void _varint(int v) {
    while (true) {
      if (v < 0x80) {
        _b.addByte(v);
        break;
      }
      _b.addByte((v & 0x7f) | 0x80);
      v >>= 7;
    }
  }

  _pb vint(int field, int v) {
    _varint((field << 3) | 0);
    _varint(v);
    return this;
  }

  _pb bytes(int field, List<int> data) {
    _varint((field << 3) | 2);
    _varint(data.length);
    _b.add(data);
    return this;
  }

  _pb str(int field, String s) => bytes(field, utf8.encode(s));

  Uint8List bytes_() => _b.toBytes();
}
