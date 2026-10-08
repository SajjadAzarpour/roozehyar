# Fastino welcome tip library

## Motivational health habit tips

`assets/data/welcome_motivation_tips.json` is a UTF-8 JSON array of 500
independently written short Persian messages. Every object has `id`, `category`
and `text`; IDs run from `motivation_001` to `motivation_500`. Texts are original
encouragement, not attributed quotations or clinical recommendations.

The ten categories contain 50 entries each: `self_compassion`, `consistency`,
`realistic_goals`, `rest`, `sleep`, `gentle_movement`, `food_relationship`,
`hydration`, `mindfulness` and `tiny_habits`. Concrete everyday situations vary
within each theme; there is no sentence-template cross product, duplicated text,
weight shaming, moral labeling of food or demand to keep fasting despite needs.

Messages use one or two short sentences, usually 12–35 whitespace-delimited
Persian words. They invite adaptable choices and acknowledge limited time,
fatigue, interruptions, individual preferences and the value of restarting.
Scientific health claims and source references belong in the separate science
library. These motivational texts should remain motivational when edited.

Validation checks count, sequential unique IDs, known categories, normalized
unique readable Persian text, length and absence of replacement characters.
The shipped JSON works offline and has no external runtime dependencies.

## Scientific nutrition and wellbeing tips

`assets/data/welcome_science_tips.json` contains 500 short Persian educational
messages, with IDs `science_001` through `science_500`. Each includes `id`,
`category`, `text` and `sourceId`. Fifty themes contain ten entries each, covering
nutrition, nutrients, hydration, food safety, sleep, movement and individual
precautions around fasting, pregnancy, diabetes, kidney disease and supplements.

`assets/data/welcome_tip_sources.json` maps all referenced IDs to 51 distinct
official HTTPS pages from WHO, NHS, NIH, CDC, FDA and USDA. Their Persian titles
and URLs are shown with the selected scientific tip. All messages work offline;
they contain general education rather than a personal treatment or fasting plan.
When editing, preserve the source alignment and avoid universal safety claims,
doses or promises about keto and fasting. Source checks and an independent agent
review were performed; this is not a licensed clinician review.

The final banks contain 1,000 distinct normalized texts. Motivation entries have
14–21 words; science entries have 15–22. Count, IDs, readable UTF-8, category sizes,
source references and packaged asset integrity are checked separately from the
entry behavior tests.

## Entry and rotation behavior

`main()` preloads the bundled catalog and supplies it to the app. A malformed
optional content asset is caught so saved user data stays accessible. The entry
coordinator runs inside the subscription gate and after the app Navigator's first
frame. Its first pair waits for successful onboarding persistence and the home
screen; later cold launches and paused-to-resumed returns request another pair.
Inactive system overlays do not request another pair. Existing popup routes and
an active Bazaar operation defer presentation until they finish. An already-open
welcome route receives the fresh pair instead of stacking a second route.

Each category is sampled randomly without replacement until exhausted. The
first choice of a new cycle excludes the last choice of the previous cycle.
History is bounded and atomically persisted separately in
`fastino.welcome-tips.v1.json`; this file does not change the app's profile,
subscription anchor or receipts. If history cannot be saved, the current process
still rotates tips and entry is allowed.

The welcome page has an immediately available continue button and normal back
navigation. Source links are selectable and copyable for optional later reading;
showing the cards does not access the network. A soft chime plays once on a
visible entry, with existing effect mute and foreground controls. Rebuilds and
clock ticks do not replay it.

Focused checks:

```powershell
& 'E:\Flutter\flutter\bin\flutter.bat' test test/welcome_tip_repository_test.dart test/welcome_tips_coordinator_test.dart test/welcome_tips_screen_test.dart
```
