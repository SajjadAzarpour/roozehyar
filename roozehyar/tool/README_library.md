# Fastino personal reading library

The bundled library has 400 independently written short Persian articles:
25 in each of 16 topics defined in `lib/domain/library/library_catalog.dart`.
The nutrition and wellbeing JSON banks contain stable IDs `article_001` through
`article_400`, a title, summary, two short body paragraphs, a practical takeaway,
and explicit source IDs. The corresponding source banks identify official HTTPS
pages. Sources are shown as selectable/copyable references; reading requires no
network connection. This content is general education rather than individualized
treatment or a prescription to fast or follow keto.

The library opens from More or the daily missions page. Its Persian-normalized
search combines with topic and read/unread filters. Article cards are constructed
lazily. Loading failure offers retry without blocking app startup or saved data.
The reader follows existing app illustrations, motion, light/dark themes and
large-text layouts. The immediately available **خواندم** button records the
user's own confirmation and uses the existing success sound and mute setting.

`AppData.libraryReadDates` stores each article's latest Jalali reading date,
independently of legacy lesson progress. A first unique reading earns 12 XP;
repeated taps on the same day do nothing. Reading again on a later day completes
that day's **read_article** mission without another XP reward. Legacy lessons and
unique article completions combine for learning badges and garden themes.
Malformed optional reading entries are discarded without resetting the profile.

Reading and hydration requests await earlier requests before changing progress;
their queues never wait on a later request. Other profile saves wait until
reading/hydration is confirmed or rolled back. Theme unlocks also await hydration so failed
XP writes cannot unlock cosmetics. A data reset invalidates queued readings,
drains earlier reading/hydration writes, and then erases local progress. It
preserves the existing subscription/trial anchor. The reader refreshes at midnight
and on resume, announces success only after storage confirms the reading, and
shows accessible copy success/failure feedback inside the source dialog.

Run the content and interaction checks from the app directory:

```powershell
& 'C:\Python314\python.exe' tool/validate_library.py --report build/ui_review/library-bank-validation.json
& 'E:\Flutter\flutter\bin\flutter.bat' test test/library_catalog_test.dart test/library_reading_test.dart test/library_water_recheck_test.dart test/library_growth_integration_test.dart test/library_screen_test.dart
```

The content validator checks all 400 stable IDs, 16 category sizes, normalized
unique titles/bodies, readable UTF-8, short two-paragraph bodies, source references
and an aggregate 200-word budget per source including article fields and source
titles. Future source overlap with the welcome bank also counts toward the budget.
After a signed Release build, pass `--apk build/app/outputs/flutter-apk/app-release.apk`
to verify all four packaged JSON files exactly match the reviewed source files.
Source-supported spot checks and an independent implementation review supplement
these checks; no licensed clinician review is claimed.
