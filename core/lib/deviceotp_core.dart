// SPDX-License-Identifier: MIT
/// DeviceOTP shared core: OTP algorithms, device-ID enrollment, AIS/UB,
/// Google Authenticator migration, encrypted vault and backups.
/// Pure Dart — no Flutter, no platform I/O — so it is unit-testable and
/// identical across every platform the app ships on.
library deviceotp_core;

export 'src/base32.dart';
export 'src/hexutil.dart';
export 'src/otp.dart';
export 'src/token.dart';
export 'src/device_id.dart';
export 'src/otpauth.dart';
export 'src/ais.dart';
export 'src/migration.dart';
export 'src/crypto.dart' show randomBytes;
export 'src/vault.dart';
export 'src/backup.dart';
