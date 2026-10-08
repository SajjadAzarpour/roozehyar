# Fastino project instructions

The app's public name is **فستینو (Fastino)**. Keep the existing Android application ID and data filenames for compatibility.

## Android builds

- All app builds must use **Release** mode from now on. Do not build or install Debug/Profile APKs.
- From `F:\Keto_Fasting\roozehyar`, run `E:\Flutter\flutter\bin\flutter.bat build apk --release` (or `build appbundle --release` for the store).
- Sign every Release with the existing `F:\Keto_Fasting\fastino-release.jks`, alias `fastino`, using `roozehyar/android/key.properties`.
- The keystore password is stored at the user's request in `F:\Keto_Fasting\fastino-release.credentials.txt`. Never print it in logs, chat, or commit it. These local files are ignored by Git.
- Never regenerate or replace the signing key. Future market updates must keep the same key. Missing credentials must fail the Release build; never fall back to a debug certificate.
- Verify the APK signature after a Release build. Use `adb install -r` for compatible device updates and preserve app data. A differently signed installed build cannot be updated in place; do not uninstall it without user approval.
- Flutter analyzer and meaningful unit/widget tests remain required; the Release-only rule concerns app binaries, not the test runner.

## Subscription behavior

- Grant full access for exactly 30 days (720 hours) from the first launch, including time spent outside the app and before onboarding. Preserve the original first-launch timestamp when updating existing installations.
- Then require an active paid subscription. A data reset must not restart the trial.
- Offer 1, 3, 6 and 12 month plans. Users may purchase or upgrade at any time.
- The 30 free days are handled by the app. Configure the four Bazaar products as paid periods without an additional introductory trial.
- Never grant paid access for canceled, unsigned, invalid or unconfigured purchases. Enable native RSA verification once the user supplies the Bazaar public key and product IDs.
