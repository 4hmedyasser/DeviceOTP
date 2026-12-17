// SPDX-License-Identifier: MIT
import 'dart:math';
import 'dart:typed_data';
import 'package:pointycastle/export.dart';
import 'otp.dart';

final _rng = Random.secure();

Uint8List randomBytes(int n) {
  final b = Uint8List(n);
  for (var i = 0; i < n; i++) {
    b[i] = _rng.nextInt(256);
  }
  return b;
}

/// PBKDF2 with HMAC of the given hash algorithm.
Uint8List pbkdf2(Uint8List password, Uint8List salt, int iterations, int keyLen, HashAlgo algo) {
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
  final k = PBKDF2KeyDerivator(HMac(d, block))
    ..init(Pbkdf2Parameters(salt, iterations, keyLen));
  return k.process(password);
}

/// scrypt key derivation.
Uint8List scryptKey(Uint8List password, Uint8List salt, int n, int r, int p, int keyLen) {
  final s = Scrypt()..init(ScryptParameters(n, r, p, keyLen, salt));
  return s.process(password);
}

Uint8List _runBlocks(BlockCipher c, Uint8List input) {
  final out = Uint8List(input.length);
  for (var o = 0; o < input.length; o += c.blockSize) {
    c.processBlock(input, o, out, o);
  }
  return out;
}

Uint8List pkcs7Pad(Uint8List b, int bs) {
  final n = bs - (b.length % bs);
  final out = Uint8List(b.length + n);
  out.setAll(0, b);
  for (var i = b.length; i < out.length; i++) {
    out[i] = n;
  }
  return out;
}

Uint8List pkcs7Unpad(Uint8List b, int bs) {
  if (b.isEmpty || b.length % bs != 0) {
    throw const FormatException('bad padding');
  }
  final n = b[b.length - 1];
  if (n < 1 || n > bs || n > b.length) {
    throw const FormatException('bad padding');
  }
  for (var i = b.length - n; i < b.length; i++) {
    if (b[i] != n) throw const FormatException('bad padding');
  }
  return Uint8List.sublistView(b, 0, b.length - n);
}

Uint8List aesCbcDecrypt(Uint8List key, Uint8List iv, Uint8List ct) {
  if (ct.isEmpty || ct.length % 16 != 0) {
    throw const FormatException('invalid ciphertext length');
  }
  final c = CBCBlockCipher(AESEngine())
    ..init(false, ParametersWithIV(KeyParameter(key), iv));
  return pkcs7Unpad(_runBlocks(c, ct), 16);
}

Uint8List aesCbcEncrypt(Uint8List key, Uint8List iv, Uint8List plain) {
  final padded = pkcs7Pad(plain, 16);
  final c = CBCBlockCipher(AESEngine())
    ..init(true, ParametersWithIV(KeyParameter(key), iv));
  return _runBlocks(c, padded);
}

/// AES-256-GCM. Returns ciphertext || 16-byte tag.
Uint8List aesGcmEncrypt(Uint8List key, Uint8List nonce, Uint8List plain, Uint8List aad) {
  final g = GCMBlockCipher(AESEngine())
    ..init(true, AEADParameters(KeyParameter(key), 128, nonce, aad));
  return g.process(plain);
}

/// AES-256-GCM decrypt; throws on authentication failure.
Uint8List aesGcmDecrypt(Uint8List key, Uint8List nonce, Uint8List ctAndTag, Uint8List aad) {
  final g = GCMBlockCipher(AESEngine())
    ..init(false, AEADParameters(KeyParameter(key), 128, nonce, aad));
  return g.process(ctAndTag);
}
