# Fastino sky garden and central profile

The home avatar opens the central profile. More also exposes the profile and
sky garden. Everything works from the existing device-local records, offline.

## Progression

- 110 permanent levels, 11 chapters of 10 levels, one stable reward per level.
- A chest at chapter level 5; a companion avatar at each chapter ending.
- The first companion is unlocked at level 1; the final Simurgh is level 110.
- XP threshold for level L: n*40 + 5*n*(n-1)/2, where n=L-1.
- Existing XP is imported unchanged. Unlocks remain after editing/deleting logs.
- XP receipts survive deletions/restarts. Meal rewards stop after six per day;
  daily protein, fiber, variety, wellbeing and water goal rewards are idempotent.
- A completed fast earns the existing fixed award. Extra fasting duration,
  weight loss and lower calorie consumption have no additional XP award.
- Names, avatars, selected cosmetics, receipts and actual new unlock timestamps
  live under the additive AppData.growth JSON field. Existing filenames stay.
- Imported events with unknown times remain unknown. New stopped fasts save UTC
  endpoints, paused duration, schedule and early-stop metadata.

## Profile statistics

Choose 7, 30, 90 days, all time or a custom Jalali range. Nutrition/water averages
divide by distinct days with records. Missing days are unknown, not zero.
Fasting duration excludes pauses; all ended sessions and completed sessions are
reported separately. Historical totals use the recorded start day; new timeline
events use the real ending time. Charts also cover nutrients, weight, body
measurements, mood, energy, sleep and authorized Health Connect activity.

The Jalali calendar opens daily details. Timeline, companion collection,
cosmetic selection and identity/body editors share the same persisted data.
Body edits reuse onboarding's derived age/BMI screening rules and preserve other
screening answers. Existing custom targets remain when screening permits them.

## Artwork and verification

Four bundled PNGs provide day/moon/life worlds and a transparent 4x3 avatar atlas.
Labels, paths, state, hit targets and progress indicators are native Flutter UI.
The map is chapter-based to keep 110 levels usable on a phone.

Tests cover thresholds, persistence, migration, receipt farming, rollback,
statistics, mobile text scaling and interactive navigation. The optional
tool/sky_garden_visual_review_test.dart renderer writes actual Flutter previews
when FASTINO_VISUAL_OUTPUT is set; its synthetic fixtures never reach production.
