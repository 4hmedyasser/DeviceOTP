# DeviceOTP

**One codebase. Same app, same UI/UX, every platform.**

DeviceOTP is a free, open-source (MIT), **offline** authenticator written in **Flutter /
Dart**. A single shared codebase runs on **Android, iOS, Windows, macOS and Linux**. It
generates standard TOTP/HOTP codes (Google, GitHub, Microsoft, AWS…) **and** imports
device-bound **AIS / UB "Mobile Token" (ISAP)** enrollments.

## Why Flutter / one codebase

The interface is drawn by Flutter, so it looks and behaves **identically** on a phone and
on the desktop. Only the few genuinely platform-specific actions adapt underneath — most
visibly **QR capture**:

- **Phones:** live **camera** scan.
- **Desktop:** drag a **box over the screen** to grab a QR shown there.
- **Everywhere:** import a QR from an **image file**, or **paste** the code/text.

Everything else — the crypto, vault, enrollment, import/export, migration — is 100% shared
Dart in a Flutter-independent `core` package, so it is unit-tested with plain `dart test`
and is guaranteed identical on every platform.

## Repository layout

```
deviceotp/
├── core/                      Pure-Dart shared logic (NO Flutter) — unit-tested
│   ├── lib/src/
│   │   ├── otp.dart           HOTP (RFC 4226) / TOTP (RFC 6238), SHA1/256/512
│   │   ├── base32.dart        RFC 4648 Base32
│   │   ├── token.dart         Token model + JSON
│   │   ├── device_id.dart     16-hex device IDs
│   │   ├── otpauth.dart       otpauth:// parse/format
│   │   ├── ais.dart           AIS / UB (ISAP) enrollment decryptor
│   │   ├── migration.dart     Google Authenticator export (otpauth-migration://)
│   │   ├── crypto.dart        PBKDF2 / AES-CBC / AES-GCM / scrypt (PointyCastle)
│   │   ├── vault.dart         Encrypted vault blob (scrypt + AES-256-GCM)
│   │   └── backup.dart        Import detection, encrypted + plain backups
│   └── test/core_test.dart    RFC vectors, AIS round-trip, vault, backup, migration
└── app/                       Flutter app (one shared UI for all platforms)
    └── lib/
        ├── main.dart, app_state.dart, storage.dart, theme.dart
        ├── qr/                qr_decode (shared) + qr_source (platform-adaptive capture)
        └── ui/                lock, home, token tile, add / import-export / settings / device sheets
```

## Features

- **All standard tokens** — TOTP & HOTP; SHA1/256/512; 6–8 digits; any period.
- **Device-ID enrollment (AIS / UB)** — shows your 16-hex device ID + QR for your admin,
  imports the enrollment code they issue. Clean-room reimplementation; produces the same
  TOTP-SHA256 / 8-digit / 60-second codes the vendor app would.
- **Import from anywhere** — camera (mobile) / screen capture (desktop) / image file /
  paste, covering standard QR, Google Authenticator export, and AIS/UB codes.
- **Export / migrate** — encrypted backup (scrypt + AES-256-GCM) or a plain `otpauth://`
  list; one-shot import of a whole Google Authenticator "Transfer accounts" QR.
- **Encrypted vault** — everything on disk is encrypted with a master password, the same
  way on every platform (no recovery if forgotten).
- **Easy to use** — searchable list, live countdown rings, click/tap-to-copy, light/dark,
  favorites, rename, reorder, per-token QR export.

## Build & run

Requires the Flutter SDK, pinned to **3.27.4** (Dart 3.6.2). See `.github/workflows/build.yml`.

```sh
cd core && dart pub get && dart test      # run the shared core tests (18 tests)

cd app && flutter pub get
flutter run                 # current device / desktop
flutter build apk           # Android  -> app/build/app/outputs/flutter-apk/
flutter build appbundle     # Android (Play Store)
flutter build windows       # Windows  (must run ON Windows: MSVC/Visual Studio)
flutter build macos         # macOS    (must run on a Mac)
flutter build linux         # Linux    -> app/build/linux/x64/release/bundle/
flutter build ios           # iOS      (must run on a Mac + signing)
```

**Cross-compilation note.** Flutter desktop binaries are built **on their own OS** (a
Windows `.exe` needs MSVC on Windows; a macOS `.app` needs Xcode on a Mac). This is the one
trade-off of the single-codebase choice versus the old Go build, which cross-compiled all
desktops from one machine. The included CI covers every OS automatically.

### Prebuilt binaries (CI)

`.github/workflows/build.yml` builds **all** targets on matching runners — Android + Linux
on `ubuntu-latest`, **Windows on `windows-latest`**, macOS on `macos-latest` — and, on a
`v*` tag, attaches the APK and desktop archives to the GitHub Release. Push the repo to
GitHub and read artifacts from the **Actions** tab, or tag `v2.0.0` to cut a release.

## Using a VPN (AIS / UB) token

1. Open DeviceOTP → the **badge** icon shows **your device ID** and its QR.
2. Send that device ID to your VPN administrator and ask them to enrol it.
3. They return an enrollment code (text or QR). Add it with **＋ → AIS / UB** (paste) or
   **＋ → Scan** (camera on mobile, screen capture on desktop, or an image). Your device ID
   is pre-filled.
4. The token appears with a 🔒 (device-bound). Use its 8-digit code for AnyConnect.

To **migrate** a token already in the AIS/UB app, enter the device ID that app shows (not
your new one) when importing, so the code decrypts correctly.

The decrypted enrollment format and the reverse-engineering notes are documented
separately in `claude/AIS-UB-enrollment-algorithm-SOLVED.md` and
`claude/AIS-UB-reverse-engineering-findings.md`.

## Security notes

- 100% offline. No network is used for normal operation; no telemetry.
- The vault and backups use scrypt (N=32768) + AES-256-GCM, keyed by your master password.
  **There is no recovery if you forget it.**
- AIS/UB support is an independent, clean-room interoperability implementation. Not
  affiliated with, endorsed by, or derived from any VPN / AIS / UB vendor.

## License

MIT.
