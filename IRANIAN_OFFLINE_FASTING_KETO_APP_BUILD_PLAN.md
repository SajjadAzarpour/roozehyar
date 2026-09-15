# Offline Iranian Fasting & Keto App — AI Build Specification

## 1. Project Mission

Build a privacy-first mobile application for **fasting**, **keto**, calorie tracking, and healthy habit formation, designed primarily for Iranian users.

The application must work **100% offline after installation**. Every core feature—including food search, calorie and macro calculation, fasting schedules, Persian text understanding, recommendations, gamification, reports, and data storage—must run on the user's device.

The primary interface language is Persian (`فارسی`), the entire UI must be right-to-left (`RTL`), and Iranian food names, household measures, cultural habits, and the Jalali calendar (`تقویم شمسی`) must be treated as first-class product requirements.

### Product promise

> ثبت غذای ایرانی در چند ثانیه، برنامه فست منعطف، محاسبات کاملاً آفلاین و پیشنهادهایی هماهنگ با سفره ایرانی.

### Product positioning

This is a wellness and nutrition assistant, not a diagnostic or medical-treatment application. It must never claim to cure disease, change medication, guarantee weight loss, or replace a physician or registered dietitian.

---

## 2. Non-Negotiable Offline Requirements

The following rules override all other implementation decisions:

1. Do not create a backend, web API, cloud database, remote authentication service, cloud AI integration, analytics SDK, advertising SDK, or online notification service.
2. Do not require account creation, phone verification, email login, or internet connectivity.
3. The app must not stop working when the device is permanently offline.
4. All user information must remain on the device unless the user explicitly exports a local backup file.
5. All food and nutrition data needed for normal use must be packaged with the app.
6. All AI inference must happen on-device using deterministic logic or bundled local models.
7. All reminders must use local notifications.
8. Ramadan times must be calculated locally from date, coordinates entered by the user, and an offline astronomical calculation library. Do not call a prayer-time API.
9. Barcode recognition must search a bundled local product database. Unknown codes must be editable and savable locally.
10. Dataset updates may only arrive through a new app version or a user-imported, signed offline data pack.
11. Android production builds should omit the `INTERNET` permission. No networking package should be included in the production dependency graph.
12. Provide automated tests that fail if production code attempts to open a network connection.

### Offline export and restore

Users must be able to:

- Export all personal data to an encrypted local file.
- Choose where to save or share that file using the operating-system file picker.
- Restore from the exported file on another device.
- Export reports as local PDF or CSV files.
- Permanently erase all app data.

Suggested backup extension: `.roozehyarbackup`.

---

## 3. Target Users

### Primary audience

- Persian-speaking adults in Iran
- People using time-restricted eating or intermittent fasting (`فستینگ`)
- People following keto (`کیتو`) or low-carbohydrate (`کم‌کربوهیدرات`) diets
- Users who want to track calories but find international food databases unsuitable for Iranian meals
- Users with unreliable or restricted internet access

### Main user problems

- Iranian meals are difficult to find in international calorie trackers.
- Portions such as `یک کفگیر`, `یک ملاقه`, `یک سیخ`, or `یک کف دست نان` are not understood.
- Mixed foods such as `قورمه‌سبزی`, `عدس‌پلو`, `آبگوشت`, and `آش رشته` vary greatly by recipe and oil content.
- Manually weighing every ingredient is slow.
- Most nutrition apps do not support a fully Persian, culturally appropriate, offline experience.
- Aggressive streak systems can create guilt and unhealthy behavior.

---

## 4. Recommended Technology Stack

Use the following default stack unless the existing project requires another native framework:

### Mobile application

- **Flutter** for Android and iOS
- **Dart** with strict null safety
- **Riverpod** or **Bloc** for state management
- **go_router** for local navigation
- **Drift + SQLite** for structured storage
- **SQLite FTS5** for fast Persian food search
- **Flutter Local Notifications** for timers and reminders
- **Persian/Jalali date library** for `تقویم شمسی`
- **ONNX Runtime Mobile**, **LiteRT/TFLite**, or platform-native Core ML for local inference
- **SQLCipher** or platform-backed encryption for sensitive local data
- Android Keystore and iOS Keychain for encryption keys

### Architecture

Use Clean Architecture with feature-first modules:

```text
lib/
  core/
    database/
    localization/
    notifications/
    security/
    time/
    ui/
  features/
    onboarding/
    safety_screening/
    fasting/
    food_log/
    nutrition_engine/
    persian_food_search/
    recipes/
    recommendations/
    progress/
    gamification/
    ramadan/
    backup_restore/
    settings/
```

Each feature should contain `domain`, `data`, and `presentation` layers. Nutrition calculations must be implemented in a pure, deterministic domain module with no UI or AI dependency.

---

## 5. Primary Product Modules

## 5.1 Onboarding and Personal Plan

Collect only information needed to personalize the experience:

- Age (`سن`)
- Sex used for metabolic calculations (`جنسیت برای محاسبات متابولیک`)
- Height (`قد`)
- Current weight (`وزن فعلی`)
- Optional target weight (`وزن هدف`)
- Goal: `کاهش وزن`, `حفظ وزن`, or `بهبود عادت غذایی`
- Activity level (`سطح فعالیت`)
- Typical sleep and wake times
- Work schedule
- Food preferences and allergies
- Budget level: `اقتصادی`, `معمولی`, or `آزاد`
- Fasting and keto experience
- Relevant health conditions and medications

Do not force the user to create a weight-loss goal. Allow fasting-only, calorie-tracking-only, low-carb, and keto modes.

### Calculation rules

- Estimate basal energy using a documented equation such as Mifflin–St Jeor.
- Estimate TDEE using a configurable activity multiplier.
- Clearly label all results as estimates.
- Never silently reduce calorie targets.
- Any deficit range must be conservative, user-visible, and bounded by safety rules approved by a qualified nutrition professional.
- Macro targets must remain editable.
- `کربوهیدرات خالص` should be calculated as total carbohydrate minus eligible dietary fibre, with an explicit and documented policy for sugar alcohols.

---

## 5.2 Fasting Engine (`فستینگ`)

Support:

- `۱۲:۱۲`
- `۱۴:۱۰`
- `۱۶:۸`
- `۱۸:۶`
- `۲۰:۴`
- Custom schedules
- Weekly schedules with rest days
- Fasting-only mode
- Gentle beginner progression

### Timer features

- Start, pause, stop, or correct a fast
- Show elapsed and remaining time
- Local persistent notification
- Home-screen widget where supported
- Eating-window countdown
- Local reminders before the window closes
- Record why a fast ended early without judgment
- Handle device restart, clock changes, daylight-saving changes, and timezone changes
- Store timestamps in UTC internally while rendering local and Jalali dates

### Check-in fields

- `میزان گرسنگی`
- `سطح انرژی`
- `خلق‌وخو`
- `کیفیت خواب`
- `سردرد`
- `سرگیجه`
- `ضعف`

If concerning symptoms are recorded, recommend ending the fast and seeking professional advice when appropriate. Do not reward longer-than-planned fasting.

---

## 5.3 Keto and Low-Carb Tracking

Provide separate modes:

- `فقط کالری‌شماری`
- `فقط فستینگ`
- `کم‌کربوهیدرات`
- `کیتو`
- `هدف سفارشی`

Daily dashboard metrics:

- Energy (`کالری`)
- Protein (`پروتئین`)
- Fat (`چربی`)
- Total carbohydrate (`کربوهیدرات کل`)
- Dietary fibre (`فیبر`)
- Net carbohydrate (`کربوهیدرات خالص`)
- Water (`آب`)
- Optional sodium, potassium, and magnesium, shown carefully and without supplement prescriptions

The app must support a healthy-diet quality layer. It should not consider a day successful only because net carbohydrates were low. It should also consider adequate protein, fibre, food diversity, and the quality of fat sources.

---

## 5.4 Offline Iranian Food Database

The bundled dataset is the product's central asset.

### Required food groups

- Basic ingredients
- Iranian breads: `سنگک`, `بربری`, `تافتون`, `لواش`
- Rice forms: `چلو`, `کته`, `پلو`, `ته‌دیگ`
- Stews: `قورمه‌سبزی`, `قیمه`, `فسنجان`, and others
- Mixed rice dishes: `عدس‌پلو`, `لوبیاپلو`, `زرشک‌پلو`, and others
- Soups and traditional dishes: `آش رشته`, `حلیم`, `آبگوشت`, `کشک بادمجان`
- Kebabs and restaurant meals
- Iranian dairy products and drinks
- Nuts, dates, sweets, snacks, and common desserts
- Regional cuisines, including `غذاهای گیلانی`, `غذاهای جنوبی`, `غذاهای آذری`, `غذاهای کردی`, and other provincial foods
- Common packaged products sold in Iran
- Iranian low-carb and keto recipes

### Initial dataset target

For MVP, prepare at least:

- 800–1,200 common ingredients and generic foods
- 200–300 verified Iranian mixed dishes
- 300 or more household-serving definitions
- A starter local barcode catalogue for high-frequency packaged products

These are product targets, not permission to copy proprietary databases. Verify commercial data rights and record the source of every imported value.

### Core database entities

```text
Food
FoodAlias
FoodCategory
NutrientDefinition
NutrientValue
ServingUnit
FoodServing
Recipe
RecipeIngredient
RecipeYield
Brand
BrandProduct
Barcode
Region
DataSource
DatasetVersion
UserFood
UserRecipe
```

Every nutrient record should support:

- Source identifier
- Source version
- Value per 100 g edible portion
- Raw/cooked state
- Confidence level
- Whether the value is measured, calculated, borrowed, or estimated
- Last review date

### Household measures (`واحدهای مصرف ایرانی`)

Support common terms and allow personalization:

- `قاشق چای‌خوری`
- `قاشق مرباخوری`
- `قاشق غذاخوری`
- `کفگیر`
- `ملاقه`
- `پیاله`
- `کاسه`
- `استکان`
- `لیوان`
- `سیخ`
- `برش`
- `تکه`
- `لقمه`
- `کف دست نان`
- `بشقاب کوچک`, `بشقاب متوسط`, `بشقاب بزرگ`

Let the user calibrate personal utensils. Example: `کفگیر برنج من = ۹۰ گرم`.

---

## 5.5 Deterministic Nutrition Engine

Nutrition math must not depend on a generative AI model.

### Food calculation

For each nutrient:

```text
nutrient_amount = nutrient_per_100g × edible_grams / 100
```

### Recipe calculation

```text
recipe_nutrient_total = sum(all ingredient nutrient amounts)
nutrient_per_serving = recipe_nutrient_total / serving_count
nutrient_per_100g_cooked = recipe_nutrient_total / final_cooked_weight × 100
```

Account for:

- Edible portion
- Raw versus cooked weight
- Water gain or loss
- Final recipe yield
- Drained liquids
- Oil absorption
- Ingredient substitutions
- Missing nutrient values

When a value is uncertain, present a range and a confidence label:

- `اطمینان بالا`
- `اطمینان متوسط`
- `تخمینی`

Never display false precision. A restaurant serving of `قورمه‌سبزی` should not appear as an exact result when its oil and serving weight are unknown.

---

## 5.6 Smart Persian Food Entry

The core experience should accept inputs such as:

- `یه بشقاب قورمه سبزی با ۱۰ قاشق برنج`
- `دو کفگیر عدس پلو با کمی گوشت`
- `یک کف دست سنگک و پنیر`
- `سه عدد گردو و یک استکان چای بدون قند`

### Local processing pipeline

1. Normalize Persian and Arabic characters: `ی/ي`, `ک/ك`.
2. Normalize Persian, Arabic, and Latin digits.
3. Normalize whitespace and نیم‌فاصله.
4. Detect quantities and units.
5. Detect one or multiple food names.
6. Match aliases, colloquial names, spelling mistakes, and regional terms.
7. Rank local database candidates.
8. Convert household units to estimated grams.
9. Identify missing qualifiers such as portion size, oil level, or cooking method.
10. Ask one short Persian clarification question when necessary.
11. Calculate nutrients deterministically.
12. Allow immediate correction and learn user-specific preferences locally.

### Recommended implementation

Start with a hybrid system:

- Persian normalization rules
- Tokenization and number parsing
- Alias dictionary
- SQLite FTS5 search
- Fuzzy string matching
- Lightweight local intent/entity model
- User-specific ranking based on local history

Do not make a local LLM mandatory for MVP. A compact model may be added later for capable devices, but the rule-based and search pipeline must always remain available.

---

## 5.7 Offline Voice Entry

Voice entry must not call Google, Apple, OpenAI, or any remote speech API.

Implementation options:

- Bundle a compressed Persian speech-recognition model using `whisper.cpp`, `sherpa-onnx`, or another commercially compatible offline runtime.
- Offer the speech model as an optional local asset included in a larger app build or installed through a user-provided offline package.
- After transcription, send the text through the same Persian food-entry pipeline.

Always show the recognized text before logging the meal.

---

## 5.8 Offline Food Image Recognition

This is a post-MVP feature and must run entirely on-device.

Use a quantized image-classification or object-detection model trained or fine-tuned for common Iranian foods. The model should propose candidates, not claim certainty.

Required interaction:

1. Detect likely foods.
2. Ask the user to confirm the dish.
3. Ask for plate size or show a visual portion selector.
4. Ask about oil level when relevant: `کم‌روغن`, `معمولی`, `پرروغن`.
5. Show a calorie range and confidence level.
6. Allow correction before saving.

Do not attempt to infer exact food weight from a single uncalibrated photo.

---

## 5.9 Offline Recommendation Engine

Recommendations must be generated from local rules, the local food database, and the user's remaining daily targets.

Example:

> امروز ۸ گرم کربوهیدرات خالص و ۳۵ گرم پروتئین تا هدفت باقی مانده. برای شام `جوجه‌کباب بدون نان همراه سالاد` گزینه مناسب‌تری است.

Recommendation constraints:

- Respect allergies and exclusions.
- Respect selected mode: fasting, keto, low-carb, or calorie tracking.
- Prefer foods available in the Iranian dataset.
- Support budget, cooking time, and meal type.
- Avoid repetitive menus.
- Explain why an item was suggested.
- Never recommend medication or prescribe supplements.
- Never recommend compensatory fasting after overeating.

Implement this first as a deterministic constraint solver and ranking engine. A local language model may rewrite the final Persian sentence, but it must not change the calculated nutrition values or safety decision.

---

## 5.10 Ramadan Mode (`حالت رمضان`)

Keep religious fasting separate from wellness fasting.

Features:

- Local calculation of `اذان صبح`, `طلوع`, and `غروب/افطار`
- User-selectable calculation method and manual time adjustment
- Location entered manually or read once from device location with explicit permission
- `سحری` and `افطار` meal categories
- Local reminders
- Hydration planning only during the allowed eating window
- Calorie and macro tracking across sunset-to-dawn boundaries
- Jalali and Hijri date display where appropriate

Do not treat Ramadan fasting as permission to promote longer wellness fasting.

---

## 6. Safety and Medical Guardrails

The safety screen must run before enabling keto or longer fasting schedules.

Flag or restrict automatic plans for users reporting:

- Age below 18
- Pregnancy or breastfeeding
- Current or previous eating disorder
- Type 1 diabetes
- Insulin or glucose-lowering medication use
- Kidney or liver disease
- Underweight status
- Recent surgery
- Other conditions defined by the clinical reviewer

For flagged users:

- Do not generate an aggressive plan.
- Show a clear Persian explanation.
- Recommend professional review.
- Allow safe tracking features where appropriate.
- Keep emergency and safety content available without payment.

### Required safety copy examples

- `این برنامه جایگزین پزشک یا متخصص تغذیه نیست.`
- `در صورت سرگیجه، ضعف شدید، گیجی یا علائم نگران‌کننده، فست را متوقف کنید.`
- `اگر داروی کنترل قند خون مصرف می‌کنید، پیش از شروع فستینگ یا کیتو با پزشک مشورت کنید.`

All medical and nutrition content must be versioned and reviewed by a qualified Iranian physician or dietitian before production release.

---

## 7. Gamification Design

Gamification should reward sustainable behavior, not restriction.

### Recommended system

- Experience points (`امتیاز تجربه`)
- Daily and weekly missions (`ماموریت روزانه`, `ماموریت هفتگی`)
- Badges (`نشان‌ها`)
- A virtual garden or small city that grows with healthy habits
- Cosmetic rewards such as timer themes and avatars
- `فریز زنجیره` for travel, illness, rest, or unexpected events
- Comeback rewards after inactivity
- Food-diversity score
- Weekly consistency score

Reward actions such as:

- Logging meals consistently
- Following the planned fasting window without extending it
- Meeting a personalized protein or fibre goal
- Recording sleep and wellbeing
- Eating a variety of foods
- Returning after a missed day
- Completing an educational lesson

### Forbidden mechanics

- Longest-fast leaderboards
- Lowest-calorie competitions
- Public weight-loss ranking
- Punishment for ending a fast
- Shame-based copy
- Rewards for eating below a safety threshold
- Losing all progress after one missed day

---

## 8. Screen Map and Persian UI Labels

1. Welcome — `خوش آمدید`
2. Goal selection — `هدفت چیه؟`
3. Health and safety screening — `بررسی شرایط سلامتی`
4. Personal-plan summary — `برنامه پیشنهادی من`
5. Home dashboard — `امروز`
6. Fasting timer — `فست من`
7. Start fast — `شروع فست`
8. End fast — `پایان فست`
9. Food diary — `دفترچه غذایی`
10. Add meal — `ثبت غذا`
11. Persian search — `جست‌وجوی غذای ایرانی`
12. Voice entry — `ثبت با صدا`
13. Barcode scan — `اسکن بارکد`
14. Photo recognition — `تشخیص غذا با عکس`
15. Food details — `جزئیات غذا`
16. Portion editor — `مقدار مصرف`
17. Custom recipe — `دستور غذای من`
18. Daily nutrition report — `گزارش امروز`
19. Meal suggestions — `پیشنهاد وعده بعدی`
20. Weekly meal plan — `برنامه غذایی هفته`
21. Shopping list — `لیست خرید`
22. Progress — `روند پیشرفت`
23. Body measurements — `اندازه‌های بدن`
24. Wellbeing check-in — `حال امروز من`
25. Missions — `ماموریت‌ها`
26. Rewards — `جوایز`
27. Education — `یادگیری`
28. Ramadan mode — `حالت رمضان`
29. Backup and restore — `پشتیبان‌گیری و بازیابی`
30. Privacy and deletion — `حریم خصوصی و حذف اطلاعات`
31. Settings — `تنظیمات`

All screens must support:

- True RTL layout, not mirrored LTR hacks
- Persian and optionally Latin digits
- Accessible font scaling
- High color contrast
- Dark mode
- Screen-reader labels in Persian
- Large touch targets
- Clear empty, loading, and error states without requiring connectivity

---

## 9. Local Data Model

At minimum, implement these user entities:

```text
UserProfile
HealthScreening
NutritionGoal
MacroGoal
FastingPlan
FastingSession
EatingWindow
Meal
MealItem
WellbeingCheckIn
WeightEntry
BodyMeasurement
WaterEntry
Mission
MissionProgress
Achievement
UserPreference
NotificationRule
BackupMetadata
```

### Data rules

- Use UUIDs generated locally.
- Store UTC timestamps plus the original timezone where needed.
- Use decimal-safe values for weights and nutrients.
- Never store display strings as the source of truth for calculations.
- Version database migrations.
- Separate bundled reference data from editable user data.
- Never overwrite user-created recipes during dataset migration.

---

## 10. Privacy and Security

- Collect no data that is not required for app functionality.
- Store all personal and health data locally.
- Encrypt sensitive database fields or the entire local database.
- Keep encryption keys in Keystore/Keychain.
- Offer optional biometric app lock.
- Remove all third-party tracking and advertising SDKs.
- Do not generate a device fingerprint.
- Do not write sensitive values to logs.
- Provide `حذف کامل اطلاعات` in settings.
- Provide an offline Persian privacy notice explaining exactly where data is stored.
- Ensure exported backup files are encrypted and password-protected.

---

## 11. MVP Scope

### Must ship in MVP

- Persian RTL onboarding
- Health and safety screening
- Personal calorie and macro targets
- Fasting timer and local notifications
- Main fasting schedules
- Offline Iranian food database
- Persian food search and fuzzy matching
- Iranian household units
- Manual meal logging
- Custom foods and recipes
- Deterministic calorie and macro engine
- Weight and body-measurement tracking
- Progress charts
- Basic local recommendations
- Daily and weekly missions
- Jalali calendar
- Encrypted local backup and restore
- Complete offline operation

### Post-MVP

- Offline Persian voice recognition
- On-device Iranian food image recognition
- Larger barcode catalogue
- Advanced local meal-plan generator
- Health Connect and Apple Health import, only if their local platform access does not introduce an internet requirement
- Advanced widgets
- Optional local small language model for capable devices

### Explicitly out of scope

- Backend or admin server
- Social network
- Cloud sync
- Remote coach chat
- Online account system
- Remote push notifications
- Cloud AI
- Online ads
- In-app supplement marketplace
- Medical diagnosis

---

## 12. Testing Requirements

### Nutrition tests

- Golden tests for at least 100 representative Iranian foods and recipes
- Raw/cooked conversion tests
- Recipe-yield tests
- Oil-absorption scenarios
- Household-unit conversion tests
- Missing nutrient-data behavior
- Rounding and precision tests

### Persian-language tests

- `ی/ي` and `ک/ك`
- Persian, Arabic, and Latin digits
- نیم‌فاصله
- Common spelling mistakes
- Colloquial quantities such as `یه`, `دوتا`, and `نصف`
- Regional aliases
- Mixed entries containing several foods

### Fasting tests

- Device restart
- Timezone change
- Manual clock change
- Daylight-saving edge cases
- Overnight eating windows
- Jalali date boundaries
- Ramadan sunset-to-dawn logs
- Notification rescheduling

### Offline verification

- Run the complete acceptance suite in airplane mode.
- Remove Android internet permission and verify all features.
- Block all network interfaces during integration tests.
- Scan dependencies for hidden analytics, crash-reporting, ad, or networking SDKs.
- Confirm first launch works without connectivity.
- Confirm backup and restore work through local files only.

### Accessibility and UI tests

- RTL golden screenshots
- Small and large screens
- Large font sizes
- Dark mode
- Screen readers
- Persian-number display
- Low-memory Android devices

---

## 13. Acceptance Criteria

The first public version is acceptable only when:

1. The application can be installed, launched, configured, and used indefinitely in airplane mode.
2. No account or network connection is requested.
3. A user can type `دو کفگیر عدس پلو با کمی گوشت`, receive sensible local matches, clarify the serving, and save the result offline.
4. A user can complete a fasting session through device restart without losing timer accuracy.
5. Iranian foods and household units are more prominent than generic international entries.
6. Calculations are deterministic, testable, sourced, and editable.
7. Uncertain portions are shown as estimates rather than false exact values.
8. Safety screening prevents automatic aggressive recommendations for flagged users.
9. Gamification never rewards dangerous restriction.
10. The user can export, restore, and permanently delete personal data without a server.

---

## 14. Suggested Delivery Roadmap

### Phase 0 — Discovery and clinical specification: 2 weeks

- Interview Iranian fasting, keto, and calorie-tracking users.
- Define safety rules with a physician and dietitian.
- Audit nutrition data licences.
- Select the initial food corpus.

### Phase 1 — UX and data foundation: 3–4 weeks

- Create Persian RTL design system.
- Prototype all MVP flows.
- Finalize database schema.
- Build normalization, alias, and household-unit dictionaries.

### Phase 2 — MVP implementation: 8–10 weeks

- Implement onboarding, fasting, food logging, calculations, reports, and gamification.
- Bundle the Iranian dataset.
- Implement encryption, backup, notifications, and Jalali dates.

### Phase 3 — Offline QA and closed beta: 3–4 weeks

- Test with 50–100 Iranian users.
- Measure failed searches and corrected serving estimates.
- Expand aliases and high-frequency foods.
- Complete clinical and privacy review.

### Phase 4 — Version 1 release: approximately month 5

- Release a stable offline-first build.
- Improve the database only through verified app releases or signed offline packs.

### Phase 5 — Advanced on-device AI: 2–3 additional months

- Add Persian voice entry.
- Add Iranian food image recognition.
- Add a more capable local recommendation and meal-planning engine.

---

## 15. Development Priorities for the Implementing AI

The implementing AI must follow this order:

1. Create domain models and deterministic nutrition tests.
2. Create the bundled reference database and Persian normalization layer.
3. Implement the fasting state machine and local notification scheduler.
4. Implement encrypted user storage.
5. Build Persian RTL onboarding and safety screening.
6. Build manual and smart-text meal logging.
7. Build reports and progress screens.
8. Add the recommendation rules.
9. Add safe gamification.
10. Implement encrypted backup and restore.
11. Run the entire app in a network-blocked environment.
12. Only after the MVP is stable, add voice or image models.

Do not begin with photo recognition, a chatbot, or visual polish before the nutrition engine, Iranian dataset, safety flow, and offline persistence are reliable.

---

## 16. Final Product Principle

Every feature must pass three questions:

1. Does it work with no internet?
2. Does it understand Iranian food and Persian user behavior?
3. Does it encourage safe, sustainable habits rather than extreme restriction?

If the answer to any question is no, the feature is not ready for production.

