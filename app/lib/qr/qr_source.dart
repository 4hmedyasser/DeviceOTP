// SPDX-License-Identifier: MIT
// One interface, platform-adaptive implementation. The UI is identical on every
// platform; only *how* a QR is captured differs:
//   - phones: live camera (mobile_scanner, in add_sheet)
//   - desktop: drag a box over the screen (screen_capturer)
//   - everywhere: import an image file, or paste the text
import 'dart:io';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:screen_capturer/screen_capturer.dart';
import 'qr_decode.dart';

class QrCapabilities {
  static bool get isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
  static bool get cameraSupported => isMobile;
  static bool get screenCaptureSupported => isDesktop;
}

/// Desktop: let the user drag a box over the screen, then decode any QR in it.
Future<String?> captureScreenRegionAndDecode() async {
  final captured = await ScreenCapturer.instance.capture(
    mode: CaptureMode.region,
    copyToClipboard: false,
    silent: true,
  );
  Uint8List? bytes = captured?.imageBytes;
  if (bytes == null && captured?.imagePath != null) {
    bytes = await File(captured!.imagePath!).readAsBytes();
  }
  if (bytes == null) return null;
  return decodeQrFromImageBytes(bytes);
}

/// All platforms: pick an image file and decode a QR from it.
Future<String?> pickImageAndDecode() async {
  const group = XTypeGroup(
    label: 'Images',
    extensions: ['png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp'],
  );
  final file = await openFile(acceptedTypeGroups: [group]);
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return decodeQrFromImageBytes(bytes);
}
