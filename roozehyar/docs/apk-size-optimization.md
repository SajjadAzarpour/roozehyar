# Fastino APK size optimization

Fastino keeps its offline data, photo-recognition model, audio, music, fonts and
supported Android architectures. The smaller APK comes from image encoding and
native-library packaging. The Android application ID, data filenames, version
and existing Release signing key remain unchanged.

The 394 bundled images use WebP with their original dimensions and alpha
channels. They total **26,989,096 bytes**, compared with **81,747,623 bytes** in
the original APK. The selected image profile uses 45 lossless images, 347 images
at quality 80 and two at quality 85. Lossy images have small color differences;
this is not pixel-identical conversion. Image review checks rendered appearance,
dimensions and transparency before migration.

Original PNG/JPEG artwork is preserved outside the app bundle at
`F:\Keto_Fasting\artwork_sources\app_images`. Future artwork edits should retain
these originals and update the corresponding WebP delivery image and asset
references. The app's `pubspec.yaml` includes only the WebP delivery images.

`android.packaging.jniLibs.useLegacyPackaging = true` losslessly compresses native
libraries inside the APK. ARM32 (`armeabi-v7a`), ARM64 (`arm64-v8a`) and Intel64
(`x86_64`) are retained. The unused Intel32 TFLite library is excluded: the
original APK had no Intel32 Flutter engine or app binary. The installed Android
package manager extracts compressed libraries for the device's ABI. This
reduces APK/download size but retains the extracted native-library footprint;
installed app storage is a separate measurement. See the official
[AGP packaging API](https://developer.android.com/reference/tools/gradle-api/8.7/com/android/build/api/dsl/JniLibsPackaging)
and [Android ABI guide](https://developer.android.com/ndk/guides/abis).

Native compression does not change ELF segment alignment. It alone does not
establish 16 KB page-size compatibility, which requires compatible native
libraries as described in the official
[Android page-size guidance](https://developer.android.com/guide/practices/page-sizes).

## Build and verify

Run from `F:\Keto_Fasting\roozehyar`:

```powershell
E:\Flutter\flutter\bin\flutter.bat analyze
E:\Flutter\flutter\bin\flutter.bat test
E:\Flutter\flutter\bin\flutter.bat build apk --release
python tool\verify_compact_apk.py `
  --apk build\app\outputs\flutter-apk\app-release.apk `
  --baseline F:\Keto_Fasting\Fastino-1.0.0-release.apk `
  --report build\size_optimization\compact-apk-verification.json
```

All app binaries must use Release mode with the existing `fastino` signing key.
Verify the APK's signature and certificate independently with the installed
Android SDK `apksigner verify --verbose --print-certs`. The validator reads
the candidate APK without modifying it and reports:

- Strict APK size below 100,000,000 bytes and ZIP CRC integrity.
- All 394 current WebP image paths and source SHA-256 hashes, with no original
  PNG/JPEG Flutter assets included.
- Unchanged offline data, audio, fonts, model and related asset paths and hashes.
- All 400 library articles and ten offline music tracks, with baseline hash proof.
- ARM32, ARM64 and Intel64 app, Flutter and TFLite libraries; DEFLATE packaging;
  unchanged Flutter/TFLite native bytes; no unused Intel32 directory.

The validator is tracked at `tool\verify_compact_apk.py`. The comparison baseline
APK must be available locally; it is deliberately excluded from Git. Generated
image codec reports, comparison images and APK verification JSON live in the
Git-ignored `build\size_optimization` folder.

## Measured optimization result (1.0.0+1)

The signed universal optimization-only Release APK exported as
`F:\Keto_Fasting\Fastino-1.0.0-compact-release.apk` is **95,203,638 bytes**
(95.20 decimal MB; 90.79 MiB). The baseline is **197,979,042 bytes**. The reduction
is **102,775,404 bytes (51.912%)**, and the APK is below the strict 100,000,000-byte
limit.

The read-only APK validator passed all 19 checks. It verified all 394 delivery
images against their current SHA-256 hashes, all 47 retained non-image assets
against the baseline, all 400 library articles, all ten music tracks, ZIP CRCs,
and the complete ARM32/ARM64/Intel64 native library set. Native libraries total
75,993,120 bytes uncompressed and 33,039,013 bytes inside the APK. Flutter engine
and TFLite native library hashes are unchanged; the compiled app binaries may
change when asset references change.

The Flutter analyzer completed without issues, and all 486 unit/widget tests
passed. Release signature verification passed using APK signature scheme v2
and the existing signing certificate:

```text
Certificate SHA-256: f6f000ca13d037d67de86b47572ec60a01f31cd019cc336690c5421df9b16010
APK SHA-256:         88dd8f2d2eb4b383c7999fdd1530396507cb7ad702fbd8ef7a1a9c95d235da5e
```

Detailed content evidence is recorded in
`build\size_optimization\compact-apk-verification.json`. Installation/runtime
testing is separate from these build, package and offline-content checks.

## Bazaar-enabled Release (1.0.1+2)

The latest Release is **95,205,006 bytes** and uses the same signing certificate.
It includes the configured Bazaar public verification key and the four paid
subscription product IDs. All 487 unit/widget tests and the 19 APK content checks
passed; the analyzer reported no issues. The exact verified APK was installed
as an in-place update on the connected Android phone and launched successfully.

```text
APK SHA-256: 737babfc3f739477fad07a5ccfcaa2cd39b1a26612ba41373452a99cf8830e45
```

Local verification evidence is recorded under `build\bazaar_release` and
`build\phone_release`. Real Bazaar checkout remains a separate test-account
verification; installation and local tests do not prove product publication.
