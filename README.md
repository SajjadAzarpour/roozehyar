<img src="docs/portfolio/cover.png" width="100%" alt="Fastino | فستینو • Flutter, Dart and Health Connect">

**Fastino** is a Persian food diary and fasting timer. It understands everyday serving sizes, keeps a local journal and restores a running timer when the app reopens. The source directory retains the original name `roozehyar`.

<p dir="rtl" align="right"><strong>فستینو</strong> برای ثبت غذا و پیگیری زمان فست به زبان فارسی ساخته شده. می‌تونی مقدار غذا رو با واحدهای آشنا مثل کفگیر و قاشق وارد کنی و روند روزانه‌ات رو در تقویم شمسی ببینی.</p>

<p align="center">
  <a href="marketing/cafebazaar/2026-10-08/final/02-fasting.jpg"><img src="marketing/cafebazaar/2026-10-08/final/02-fasting.jpg" width="31%" alt="Fasting timer and eating window"></a>
  <a href="marketing/cafebazaar/2026-10-08/final/03-food.jpg"><img src="marketing/cafebazaar/2026-10-08/final/03-food.jpg" width="31%" alt="Iranian meal and serving details"></a>
  <a href="marketing/cafebazaar/2026-10-08/final/05-garden.jpg"><img src="marketing/cafebazaar/2026-10-08/final/05-garden.jpg" width="31%" alt="Garden milestones and daily progress"></a>
</p>

<p align="center"><a href="marketing/cafebazaar/2026-10-08/final">View all screenshots</a></p>

## Logging a meal in Persian

For an entry like **«دو کفگیر عدس‌پلو»**, the [food parser](roozehyar/lib/domain/parser/food_parser.dart) separates the quantity, household unit and dish name. It checks aliases, estimates the serving in grams and can ask for clarification. The matching runs on the device.

| Design decision | Implementation |
| --- | --- |
| Keep time across restarts | The [fasting engine](roozehyar/lib/domain/fasting/fasting.dart) stores session times in UTC. The [Jalali calendar](roozehyar/lib/core/jalali/jalali.dart) handles local dates. |
| Make estimates reproducible | [Food data](roozehyar/lib/data/food_db.dart) and [reference tests](roozehyar/test/food_golden_test.dart) document nutrient values per 100 grams for 300 foods. |
| Keep activity optional | [Health Connect](roozehyar/lib/domain/health/health_sync.dart) reads activity with permission. The [journal](roozehyar/lib/data/store.dart) saves entries locally. |

## Explore the Flutter project

Use Flutter with Dart 3.8.1 or a compatible Dart 3 release. The following tests cover Persian text handling and fasting sessions.

```sh
cd roozehyar
flutter pub get
flutter test test/persian_test.dart test/fasting_test.dart
```

**Audio setup.** This source edition omits the licensed music and UI sound files. The [audio asset guide](roozehyar/assets/audio/README.md) lists the 23 paths and formats for a private build.

[Project guide](roozehyar/README.md) · [Flutter screens](roozehyar/lib/ui/screens) · [Test suite](roozehyar/test)

---

Flutter · Android · Persian RTL · [Sajjad Azarpour](https://github.com/SajjadAzarpour)
