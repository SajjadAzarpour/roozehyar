# روزیار — RoozehYar (offline Iranian fasting & keto assistant)

Flutter implementation of `IRANIAN_OFFLINE_FASTING_KETO_APP_BUILD_PLAN.md`.
Persian-first, fully RTL, **100% offline after install** — no backend, no
accounts, no analytics, no network permission.

## Build / verify

```bash
flutter pub get
flutter analyze            # 0 issues
flutter test               # 80 tests green
flutter build apk --release   # ~33 MB; release APK has no INTERNET permission
```

The release Android manifest carries an explicit
`<uses-permission android:name="android.permission.INTERNET" tools:node="remove"/>`
so no merged dependency can ever add network access back.

> **Note (AGP classpath):** on offline/proxied dev machines, newer plugin
> Android buildscripts request AGP/Kotlin/androidx artifacts missing from the
> local maven mirror; `android/build.gradle.kts` substitutes the mirrored
> (API-compatible) versions. Remove that block on an open network.

## What's implemented (MVP scope of the plan)

| Plan area | Where |
|---|---|
| Jalali (Shamsi) calendar, Persian digits | `lib/core/jalali/jalali.dart`, `lib/core/format.dart` |
| Persian normalization (ی/ي، ک/ك، نیم‌فاصله، ارقام) + fuzzy search | `lib/core/persian/fa.dart` |
| Smart food text entry («دو کفگیر عدس پلو با کمی گوشت» → matches + clarifying questions) | `lib/domain/parser/food_parser.dart` |
| Deterministic nutrition engine (Mifflin–St Jeor, TDEE, macros, recipe math, net carbs, confidence labels, ranges) | `lib/domain/nutrition/`, `Estimate`/`Confidence` in `lib/domain/food/food.dart` |
| Offline Iranian food DB (≈130 items incl. stews/breads/kebabs/regional + starter barcode catalogue + household units) | `lib/data/food_db.dart` |
| Fasting engine (schedules 12:12…20:4 + custom, UTC-stored sessions robust to restart/clock changes, eating-window countdown, no rewards for over-extension) | `lib/domain/fasting/fasting.dart` |
| Local notifications (fast-goal & eating-window reminders, Ramadan adhan, on-device only) | `lib/core/notifications.dart` (flutter_local_notifications + timezone) |
| Health & safety screening that blocks aggressive keto/fasting for flagged users | `lib/domain/safety/safety.dart` |
| Safe gamification (XP, daily/weekly missions, garden, badges, freeze/comeback) | `lib/domain/gamification/` |
| Offline recommendation engine (remaining-budget ranking with Persian reasons) | `lib/domain/recommendation/` |
| Ramadan mode — local astronomical اذان/طلوع/غروب, manual adjust, سحری/افطاری | `lib/domain/ramadan/`, `lib/ui/screens/ramadan_screen.dart` |
| Weekly plan + shopping list (deterministic) | `lib/ui/screens/plan_screen.dart` |
| Custom recipe builder + recipe hub with per-serving deterministic math | `lib/ui/screens/recipe_editor_screen.dart`, `recipes_screen.dart` |
| Device-local persistence: one JSON file (no storage plugin) | `lib/data/store.dart` |
| Encrypted backup/restore (`.roozehyarbackup`, PBKDF2-HMAC-SHA256 + AES-256-CBC + HMAC) | `lib/data/store.dart` `BackupCodec` |
| Full offline verification tests + network-API scanner | `test/offline_guard_test.dart` |
| Onboarding (RTL), today dashboard, food diary, portion editor (کفگیر/ملاقه/کف دست… with oil level), progress & weight chart, missions/rewards, learning (bundled Persian lessons), settings/calibration, privacy & delete-all | `lib/ui/screens/` |

Design tokens follow the graphic pack: warm cream, emerald, gold trim,
Vazirmatn font, all 64 art assets downscaled and bundled under
`assets/img/`.

## Tests

* `nutrition_test.dart` — per-100g math, household-unit conversion (incl. user
  calibration «کفگیر من = ۹۰ گرم»), recipe yield/oil-absorption, estimate
  ranges, Mifflin–St Jeor golden values, safety-floor clamp, quality layer.
* `persian_test.dart` — normalization, fuzzy/regional alias search, the four
  plan-example text entries, colloquial quantities, **Jalali anchors
  (1405-06-24 ↔ 2026-09-15 …)**, leap patterns, weekday.
* `fasting_test.dart` — elapsed/remaining, pause-fold, restart via JSON
  round-trip, backwards-clock guard, over-extension, progression, schedules.
* `backup_test.dart` — AES round-trip, wrong-password rejection, HMAC tamper
  detection, store save/load.
* `safety_gamification_test.dart` — flagged users blocked from aggressive
  plans; no restriction-rewarding mechanics.
* `offline_guard_test.dart` — scans `lib/` for networking APIs and
  `pubspec.lock` for analytics/ad/networking SDKs.
* `ramadan_widget_test.dart` — Tehran/southern-hemisphere time sanity,
  manual offsets.

## Known gaps vs. plan (deliberate, post-MVP per §11)

* OS-level local notifications & home-screen widget (in-app reminders wired
  only), offline voice/image recognition (placeholders in UI), SQLCipher-grade
  DB encryption (single-file store + encrypted backups today), full
  800–1200-item dataset (curated ~130 now; the loader/API is dataset-versioned).

## Run

`flutter run` (Android/iOS). First launch works in airplane mode; all data
stays on the device.
