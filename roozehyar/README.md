# فستینو — Fastino (offline Iranian fasting & keto assistant)

Flutter implementation of `IRANIAN_OFFLINE_FASTING_KETO_APP_BUILD_PLAN.md`.
Persian-first, fully RTL, **100% offline after install** — no backend, no
accounts, no analytics, no network permission.

## Build / verify

```bash
flutter pub get
flutter analyze            # 0 issues
flutter test               # all tests green
flutter build apk --release   # signed APK; release has no INTERNET permission
```

For a production Android release, copy `android/key.properties.example` to
`android/key.properties`, fill in the private keystore values, place the
keystore at the configured path, and run:

```bash
flutter build appbundle --release
```

Release builds require `android/key.properties` and the dedicated Fastino
signing key; missing credentials stop the build. All future app builds use
Release mode. See [project instructions](../AGENTS.md).

## Bazaar subscriptions

Release 1.0.1+2 includes the configured Bazaar public verification key and paid
products `starter` (1 month), `ritm` (3 months), `balance` (6 months) and `hamrah`
(12 months). The app handles its own 30-day first-launch trial. Configure the
four market products without an additional introductory trial. See
[billing setup and verification](docs/bazaar-billing.md).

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
| Offline Iranian food DB (300 foods: curated core + JSON-shard expansion incl. southern/Isfahani/Shirazi/Lori/Azeri regional dishes, all illustrated + starter barcode catalogue + household units) | `lib/data/food_db.dart`, `lib/data/food_shards.dart`, `assets/data/foods/` |
| Fasting engine (schedules 12:12…20:4 + custom, UTC-stored sessions robust to restart/clock changes, eating-window countdown, no rewards for over-extension) | `lib/domain/fasting/fasting.dart` |
| Local notifications (fast-goal & eating-window reminders, Ramadan adhan, hydration nudges, on-device only) | `lib/core/notifications.dart`, `lib/domain/hydration/` |
| Read-only Health Connect activity (7-day steps, distance, active calories, exercise minutes); dashboard/missions show real steps once access is granted in Settings | `lib/domain/health/health_sync.dart`, Settings health card |
| Health & safety screening that blocks aggressive keto/fasting for flagged users | `lib/domain/safety/safety.dart` |
| Safe gamification (XP incl. variety/comeback, daily/weekly missions, garden, badges) + reward unlocks (timer/garden themes on an XP ladder) + derived streak freeze bridging missed days | `lib/domain/gamification/` |
| Offline personal reading library: 400 short sourced Persian articles across 16 health topics, search, read/unread filters and daily reading mission | `lib/domain/library/`, `lib/ui/screens/library_screen.dart`, `tool/README_library.md` |
| Offline recommendation engine (remaining-budget ranking with Persian reasons) | `lib/domain/recommendation/` |
| Ramadan mode — local astronomical اذان/طلوع/غروب, manual adjust, سحری/افطاری | `lib/domain/ramadan/`, `lib/ui/screens/ramadan_screen.dart` |
| Photo food recognition (§5.8) — camera/gallery → top-3 candidates → user confirm → portion + oil level → kcal range → draft. On-device TFLite classifier bundled (`assets/ml/1.tflite`, generic food labels); an Iranian-specific model remains future work (see `assets/ml/README.md`) | `lib/domain/vision/tflite_food_classifier.dart`, photo flow in `add_meal_screen.dart` |
| Weekly plan + shopping list (deterministic) | `lib/ui/screens/plan_screen.dart` |
| Weight history editing + body-measurement history card (per-metric chart, latest values, waist-to-hip) | `lib/ui/screens/progress_screen.dart` |
| Custom recipe builder + recipe hub with per-serving deterministic math | `lib/ui/screens/recipe_editor_screen.dart`, `recipes_screen.dart` |
| Device-local persistence: atomic plain JSON writes, serialized saves and visible erase failures. No backup/restore/encryption by design — data stays in one plain local JSON file; «حذف کامل اطلاعات» in Settings is the only destructive operation | `lib/data/store.dart` |
| Android home-screen widget for fasting status and today’s calories | `RoozehyarWidgetProvider.kt`, `lib/core/widget_bridge.dart` |
| Full offline verification tests + network-API scanner | `test/offline_guard_test.dart` |
| Onboarding (RTL), today dashboard, food diary, portion editor (کفگیر/ملاقه/کف دست… with oil level), progress & weight chart, missions/rewards, learning (bundled Persian lessons), settings/calibration, delete-all | `lib/ui/screens/` |

Design tokens follow the graphic pack: warm cream, emerald, gold trim,
Vazirmatn font, 300+ art assets bundled under `assets/img/` — every one of
the 300 foods has an illustrated tile.

## Tests

* `nutrition_test.dart` — per-100g math, household-unit conversion (incl. user
  calibration «کفگیر من = ۹۰ گرم»), recipe yield/oil-absorption, estimate
  ranges, Mifflin–St Jeor golden values, safety-floor clamp, quality layer.
* `persian_test.dart` — normalization, fuzzy/regional alias search, the four
  plan-example text entries, colloquial quantities, **Jalali anchors
  (1405-06-24 ↔ 2026-09-15 …)**, leap patterns, weekday.
* `fasting_test.dart` — elapsed/remaining, pause-fold, restart via JSON
  round-trip, backwards-clock guard, over-extension, progression, schedules.
* `store_test.dart` — plain JSON save/load, serialized writes, invalid-file
  fallback, and erase-all.
* `safety_gamification_test.dart` — flagged users blocked from aggressive
  plans; no restriction-rewarding mechanics.
* `offline_guard_test.dart` — scans `lib/` for networking APIs and
  `pubspec.lock` for analytics/ad/networking SDKs.
* `ramadan_widget_test.dart` — Tehran/southern-hemisphere time sanity,
  manual offsets.
* `food_shards_test.dart` — JSON-shard loading, dataset validation (unique
  ids, sane macros, valid units), regional coverage, parser through the
  merged DB.
* `food_golden_test.dart` — golden per-100g macro pins for all 300 foods
  (regenerate via `tool/dump_food_pins_test.dart` after intentional edits).
* `measurements_test.dart` — same-day measurement upsert, ordering, reload.
* `weight_edit_test.dart` — past-entry edit/delete; profile follows the
  latest entry only.
* `rewards_test.dart` — unlock thresholds, timer-theme colors, streak-freeze
  earning (fasts + logged weeks) and gap bridging.
* `xp_events_test.dart` — variety/comeback XP awarded once, never farmable.
* `library_catalog_test.dart`, `library_reading_test.dart`,
  `library_water_recheck_test.dart`, `library_growth_integration_test.dart`,
  `library_screen_test.dart` — all 400 articles, source/schema integrity,
  reading history, daily missions, reading/hydration failure/reset races, confirmed
  XP unlocks, real menu routes, search/filtering, lazy cards, clipboard retries and
  narrow large-text light/dark layouts.
* `hydration_test.dart` — waking-hours grid, Ramadan maghrib→fajr gating,
  multi-day horizon, dry-fast skip helper, settings round-trip.

## Known gaps vs. plan (deliberate, post-MVP per §11)

* A bundled Persian speech model is still unavailable; voice input uses the
  device's on-device speech service when installed.
* Photo recognition runs the bundled generic Google-AIY TFLite model
  (`assets/ml/1.tflite`); an Iranian-food-specific model remains a separate
  training project (see `assets/ml/README.md`).
* The weekly meal plan is deterministic and not yet user-editable (spec
  post-MVP «advanced meal-plan generator»).
* The barcode catalogue is a small starter set; unknown codes already support
  local custom products, but real Iranian product barcodes still need
  sourcing and review.
* Production signing still needs the developer's private keystore in
  `android/key.properties`, and a physical Android phone is needed to verify
  Health Connect permissions, hydration reminders and widget placement
  beyond the emulator (`integration_test/offline_acceptance_test.dart` covers
  the airplane-mode run when a device is attached).

## Run

`flutter run` (Android/iOS). First launch works in airplane mode; all data
stays on the device.
