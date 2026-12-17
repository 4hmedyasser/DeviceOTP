// SPDX-License-Identifier: MIT
import 'dart:typed_data';
import 'package:pointycastle/export.dart';

enum HashAlgo { sha1, sha256, sha512 }

HashAlgo parseAlgo(String s) {
  switch (s.trim().toUpperCase()) {
    case 'SHA256':
    case 'SHA-256':
      return HashAlgo.sha256;
    case 'SHA512':
    case 'SHA-512':
      return HashAlgo.sha512;
    default:
      return HashAlgo.sha1;
  }
}

String algoName(HashAlgo a) {
  switch (a) {
    case HashAlgo.sha256:
      return 'SHA256';
    case HashAlgo.sha512:
      return 'SHA512';
    case HashAlgo.sha1:
      return 'SHA1';
  }
}

Uint8List hmac(HashAlgo algo, Uint8List key, Uint8List message) {
  late Digest d;
  late int block;
  switch (algo) {
    case HashAlgo.sha1:
      d = SHA1Digest();
      block = 64;
      break;
    case HashAlgo.sha256:
      d = SHA256Digest();
      block = 64;
      break;
    case HashAlgo.sha512:
      d = SHA512Digest();
      block = 128;
      break;
  }
  final h = HMac(d, block)..init(KeyParameter(key));
  return h.process(message);
}

int _pow10(int n) {
  var r = 1;
  for (var i = 0; i < n; i++) {
    r *= 10;
  }
  return r;
}

/// HOTP (RFC 4226) returning a zero-padded code of [digits] length.
String hotp(Uint8List key, int counter, int digits, HashAlgo algo) {
  final msg = Uint8List(8);
  var c = counter;
  for (var i = 7; i >= 0; i--) {
    msg[i] = c & 0xff;
    c = c >> 8;
  }
  final hash = hmac(algo, key, msg);
  final offset = hash[hash.length - 1] & 0x0f;
  final bin = ((hash[offset] & 0x7f) << 24) |
      ((hash[offset + 1] & 0xff) << 16) |
      ((hash[offset + 2] & 0xff) << 8) |
      (hash[offset + 3] & 0xff);
  final code = bin % _pow10(digits);
  return code.toString().padLeft(digits, '0');
}

/// TOTP (RFC 6238) for a given unix time in seconds.
String totpCode(Uint8List key, int unixSeconds, int period, int digits, HashAlgo algo) {
  final counter = unixSeconds ~/ period;
  return hotp(key, counter, digits, algo);
}

/// Seconds remaining in the current TOTP step for [unixSeconds].
int secondsRemaining(int unixSeconds, int period) {
  return period - (unixSeconds % period);
}
