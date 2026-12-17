// SPDX-License-Identifier: MIT
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

/// Decodes a QR code from encoded image bytes (PNG/JPEG/…). Pure Dart, so it
/// works identically on every platform. Returns null if no QR is found.
String? decodeQrFromImageBytes(Uint8List bytes) {
  final image = img.decodeImage(bytes);
  if (image == null) return null;
  return _decode(image);
}

String? _decode(img.Image image) {
  final w = image.width, h = image.height;
  final pixels = Int32List(w * h);
  var i = 0;
  for (final p in image) {
    pixels[i++] =
        (0xff << 24) | (p.r.toInt() << 16) | (p.g.toInt() << 8) | p.b.toInt();
  }
  try {
    final source = RGBLuminanceSource(w, h, pixels);
    final bitmap = BinaryBitmap(HybridBinarizer(source));
    return QRCodeReader().decode(bitmap).text;
  } catch (_) {
    return null;
  }
}
