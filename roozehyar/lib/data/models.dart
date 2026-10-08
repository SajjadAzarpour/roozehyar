/// User-facing persisted models: profile, goals, logs, water, weights,
/// wellbeing, user foods/recipes, missions state, preferences. Stored as a
/// JSON file in the app documents directory (device-local only).
library;

import '../core/jalali/jalali.dart';
import '../domain/food/food.dart';
import '../domain/fasting/fasting.dart';
import '../domain/nutrition/nutrition_engine.dart';
import '../domain/safety/safety.dart';
import 'growth_data.dart';

class MealItem {
  MealItem({
    required this.uid,
    required this.foodId,
    required this.nameFa,
    required this.grams,
    required this.nutrients,
    required this.confidence,
    this.fromUserFood = false,
    this.userFoodId,
  });

  final String uid;
  final String foodId;
  final String nameFa;
  final double grams;
  final Nutrients nutrients;
  final Confidence confidence;
  final bool fromUserFood;
  final String? userFoodId;

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'foodId': foodId,
    'nameFa': nameFa,
    'grams': grams,
    'kcal': nutrients.kcal,
    'p': nutrients.protein,
    'f': nutrients.fat,
    'c': nutrients.carbs,
    'fb': nutrients.fiber,
    'sf': nutrients.saturatedFat,
    'sg': nutrients.sugar,
    'na': nutrients.sodium,
    'conf': confidence.name,
    'uf': fromUserFood,
    'ufid': userFoodId,
  };

  factory MealItem.fromJson(Map<String, dynamic> j) => MealItem(
    uid: j['uid'] as String,
    foodId: j['foodId'] as String,
    nameFa: j['nameFa'] as String,
    grams: (j['grams'] as num).toDouble(),
    nutrients: Nutrients(
      kcal: (j['kcal'] as num).toDouble(),
      protein: (j['p'] as num).toDouble(),
      fat: (j['f'] as num).toDouble(),
      carbs: (j['c'] as num).toDouble(),
      fiber: (j['fb'] as num? ?? 0).toDouble(),
      saturatedFat: (j['sf'] as num? ?? 0).toDouble(),
      sugar: (j['sg'] as num? ?? 0).toDouble(),
      sodium: (j['na'] as num? ?? 0).toDouble(),
    ),
    confidence: Confidence.values.firstWhere(
      (e) => e.name == j['conf'],
      orElse: () => Confidence.medium,
    ),
    fromUserFood: j['uf'] as bool? ?? false,
    userFoodId: j['ufid'] as String?,
  );
}

enum MealType { sahari, iftari, breakfast, lunch, dinner, snack }

extension MealTypeX on MealType {
  String get labelFa => switch (this) {
    MealType.sahari => 'سحری',
    MealType.iftari => 'افطاری',
    MealType.breakfast => 'صبحانه',
    MealType.lunch => 'ناهار',
    MealType.dinner => 'شام',
    MealType.snack => 'میان‌وعده',
  };
}

class Meal {
  Meal({
    required this.uid,
    required this.dateKey,
    required this.type,
    required this.items,
    required this.loggedAtUtc,
  });

  final String uid;
  final String dateKey;
  final MealType type;
  final List<MealItem> items;
  final DateTime loggedAtUtc;

  Nutrients get total => items.fold(Nutrients.zero, (a, b) => a + b.nutrients);

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'dateKey': dateKey,
    'type': type.name,
    'loggedAtUtc': loggedAtUtc.toIso8601String(),
    'items': items.map((e) => e.toJson()).toList(),
  };

  factory Meal.fromJson(Map<String, dynamic> j) => Meal(
    uid: j['uid'] as String,
    dateKey: j['dateKey'] as String,
    type: MealType.values.firstWhere(
      (e) => e.name == j['type'],
      orElse: () => MealType.snack,
    ),
    items: (j['items'] as List)
        .map((e) => MealItem.fromJson(e as Map<String, dynamic>))
        .toList(),
    loggedAtUtc: DateTime.parse(j['loggedAtUtc'] as String),
  );
}

class WeightEntry {
  const WeightEntry({required this.dateKey, required this.kg});
  final String dateKey;
  final double kg;
  Map<String, dynamic> toJson() => {'dateKey': dateKey, 'kg': kg};
  factory WeightEntry.fromJson(Map<String, dynamic> j) => WeightEntry(
    dateKey: j['dateKey'] as String,
    kg: (j['kg'] as num).toDouble(),
  );
}

class BodyMeasurement {
  const BodyMeasurement({
    required this.dateKey,
    this.waistCm,
    this.hipCm,
    this.neckCm,
    this.armCm,
  });
  final String dateKey;
  final double? waistCm;
  final double? hipCm;
  final double? neckCm;
  final double? armCm;

  Map<String, dynamic> toJson() => {
    'dateKey': dateKey,
    'waist': waistCm,
    'hip': hipCm,
    'neck': neckCm,
    'arm': armCm,
  };
  factory BodyMeasurement.fromJson(Map<String, dynamic> j) => BodyMeasurement(
    dateKey: j['dateKey'] as String,
    waistCm: (j['waist'] as num?)?.toDouble(),
    hipCm: (j['hip'] as num?)?.toDouble(),
    neckCm: (j['neck'] as num?)?.toDouble(),
    armCm: (j['arm'] as num?)?.toDouble(),
  );
}

class WaterEntry {
  const WaterEntry({required this.dateKey, required this.ml});
  final String dateKey;
  final int ml;
  Map<String, dynamic> toJson() => {'dateKey': dateKey, 'ml': ml};
  factory WaterEntry.fromJson(Map<String, dynamic> j) =>
      WaterEntry(dateKey: j['dateKey'] as String, ml: j['ml'] as int);
}

class WellbeingEntry {
  const WellbeingEntry({
    required this.dateKey,
    required this.hunger,
    required this.energy,
    required this.mood,
    required this.sleepQuality,
    this.headache = false,
    this.dizziness = false,
    this.weakness = false,
    this.note,
  });
  final String dateKey;
  final int hunger;
  final int energy;
  final int mood;
  final int sleepQuality;
  final bool headache;
  final bool dizziness;
  final bool weakness;
  final String? note;

  Map<String, dynamic> toJson() => {
    'dateKey': dateKey,
    'hunger': hunger,
    'energy': energy,
    'mood': mood,
    'sleep': sleepQuality,
    'ha': headache,
    'di': dizziness,
    'we': weakness,
    'note': note,
  };
  factory WellbeingEntry.fromJson(Map<String, dynamic> j) => WellbeingEntry(
    dateKey: j['dateKey'] as String,
    hunger: j['hunger'] as int,
    energy: j['energy'] as int,
    mood: j['mood'] as int,
    sleepQuality: j['sleep'] as int,
    headache: j['ha'] as bool? ?? false,
    dizziness: j['di'] as bool? ?? false,
    weakness: j['we'] as bool? ?? false,
    note: j['note'] as String?,
  );
}

/// User-defined food (custom) — never overwritten by bundled dataset refreshes.
class UserFood {
  UserFood({
    required this.uid,
    required this.nameFa,
    required this.per100,
    this.aliases = const [],
    this.defaultGrams = 100,
    this.confidence = Confidence.estimated,
    this.barcode,
  });
  final String uid;
  String nameFa;
  Nutrients per100;
  List<String> aliases;
  double defaultGrams;
  Confidence confidence;
  final String? barcode;

  Food asFood() => Food(
    id: 'user:$uid',
    nameFa: nameFa,
    group: FoodGroup.packaged,
    per100: per100,
    aliases: aliases,
    defaultGrams: defaultGrams,
    confidence: confidence,
  );

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'nameFa': nameFa,
    'kcal': per100.kcal,
    'p': per100.protein,
    'f': per100.fat,
    'c': per100.carbs,
    'fb': per100.fiber,
    'sf': per100.saturatedFat,
    'sg': per100.sugar,
    'na': per100.sodium,
    'aliases': aliases,
    'g': defaultGrams,
    'conf': confidence.name,
    'barcode': barcode,
  };
  factory UserFood.fromJson(Map<String, dynamic> j) => UserFood(
    uid: j['uid'] as String,
    nameFa: j['nameFa'] as String,
    per100: Nutrients(
      kcal: (j['kcal'] as num).toDouble(),
      protein: (j['p'] as num).toDouble(),
      fat: (j['f'] as num).toDouble(),
      carbs: (j['c'] as num).toDouble(),
      fiber: (j['fb'] as num? ?? 0).toDouble(),
      saturatedFat: (j['sf'] as num? ?? 0).toDouble(),
      sugar: (j['sg'] as num? ?? 0).toDouble(),
      sodium: (j['na'] as num? ?? 0).toDouble(),
    ),
    aliases: (j['aliases'] as List?)?.cast<String>() ?? const [],
    defaultGrams: (j['g'] as num? ?? 100).toDouble(),
    confidence: Confidence.values.firstWhere(
      (e) => e.name == j['conf'],
      orElse: () => Confidence.estimated,
    ),
    barcode: j['barcode'] as String?,
  );
}

/// Custom recipe with deterministic math (re-exported from engine).
class UserRecipe {
  UserRecipe({
    required this.uid,
    required this.nameFa,
    required this.ingredients, // (user/bundled food id, grams)
    required this.finalCookedWeight,
    required this.servings,
    this.image,
    this.preparationSteps = const [],
  });
  final String uid;
  final String nameFa;
  final List<({String foodId, double grams})> ingredients;
  final double finalCookedWeight;
  final int servings;
  final String? image;
  final List<String> preparationSteps;

  Map<String, dynamic> toJson() => {
    'uid': uid,
    'nameFa': nameFa,
    'ing': ingredients.map((e) => {'f': e.foodId, 'g': e.grams}).toList(),
    'w': finalCookedWeight,
    's': servings,
    'image': image,
    'preparationSteps': preparationSteps,
  };
  factory UserRecipe.fromJson(Map<String, dynamic> j) => UserRecipe(
    uid: j['uid'] as String,
    nameFa: j['nameFa'] as String,
    ingredients: (j['ing'] as List)
        .map(
          (e) => (
            foodId: (e as Map)['f'] as String,
            grams: (e['g'] as num).toDouble(),
          ),
        )
        .toList(),
    finalCookedWeight: (j['w'] as num).toDouble(),
    servings: j['s'] as int,
    image: j['image'] as String?,
    preparationSteps:
        (j['preparationSteps'] is List
                ? j['preparationSteps'] as List
                : const [])
            .whereType<String>()
            .map((step) => step.trim())
            .where((step) => step.isNotEmpty)
            .toList(),
  );
}

class UserProfileData {
  const UserProfileData({
    required this.body,
    required this.mode,
    required this.goalKcal,
    required this.macroTargets,
    required this.screening,
    required this.scheduleId,
    required this.customSchedules,
    required this.allergensFa,
    required this.budget,
    required this.calibration,
    required this.perFoodUnitGrams,
    required this.ramadanActive,
    required this.lat,
    required this.lng,
    required this.tzOffset,
    required this.prayerMethod,
    required this.fajrOffsetMin,
    required this.maghribOffsetMin,
  });

  final BodyProfile body;
  final AppMode mode;
  final double goalKcal;
  final MacroTargets macroTargets;
  final ScreeningAnswers screening;
  final String scheduleId;
  final List<FastingSchedule> customSchedules;
  final List<String> allergensFa;
  final String budget; // اقتصادی|معمولی|آزاد
  final Map<String, double> calibration; // utensilId -> grams
  final Map<String, double> perFoodUnitGrams;
  final bool ramadanActive;
  final double lat;
  final double lng;
  final double tzOffset;
  final String prayerMethod;
  final int fajrOffsetMin;
  final int maghribOffsetMin;

  static UserProfileData initial() => const UserProfileData(
    body: BodyProfile(
      age: 30,
      sex: Sex.male,
      heightCm: 175,
      weightKg: 80,
      activity: ActivityLevel.light,
    ),
    mode: AppMode.caloriesOnly,
    goalKcal: 2000,
    macroTargets: MacroTargets(
      kcal: 2000,
      protein: 100,
      fat: 67,
      netCarbs: 225,
      fiber: 25,
      waterMl: 2600,
    ),
    screening: ScreeningAnswers(flags: {HealthFlag.none}),
    scheduleId: '16x8',
    customSchedules: [],
    allergensFa: [],
    budget: 'معمولی',
    calibration: {},
    perFoodUnitGrams: {},
    ramadanActive: false,
    lat: 35.69,
    lng: 51.39,
    tzOffset: 3.5,
    prayerMethod: 'tehran',
    fajrOffsetMin: 0,
    maghribOffsetMin: 0,
  );

  UserProfileData copyWith({
    BodyProfile? body,
    AppMode? mode,
    double? goalKcal,
    MacroTargets? macroTargets,
    ScreeningAnswers? screening,
    String? scheduleId,
    List<FastingSchedule>? customSchedules,
    List<String>? allergensFa,
    String? budget,
    Map<String, double>? calibration,
    Map<String, double>? perFoodUnitGrams,
    bool? ramadanActive,
    double? lat,
    double? lng,
    double? tzOffset,
    String? prayerMethod,
    int? fajrOffsetMin,
    int? maghribOffsetMin,
  }) => UserProfileData(
    body: body ?? this.body,
    mode: mode ?? this.mode,
    goalKcal: goalKcal ?? this.goalKcal,
    macroTargets: macroTargets ?? this.macroTargets,
    screening: screening ?? this.screening,
    scheduleId: scheduleId ?? this.scheduleId,
    customSchedules: customSchedules ?? this.customSchedules,
    allergensFa: allergensFa ?? this.allergensFa,
    budget: budget ?? this.budget,
    calibration: calibration ?? this.calibration,
    perFoodUnitGrams: perFoodUnitGrams ?? this.perFoodUnitGrams,
    ramadanActive: ramadanActive ?? this.ramadanActive,
    lat: lat ?? this.lat,
    lng: lng ?? this.lng,
    tzOffset: tzOffset ?? this.tzOffset,
    prayerMethod: prayerMethod ?? this.prayerMethod,
    fajrOffsetMin: fajrOffsetMin ?? this.fajrOffsetMin,
    maghribOffsetMin: maghribOffsetMin ?? this.maghribOffsetMin,
  );

  Map<String, dynamic> toJson() => {
    'body': {
      'age': body.age,
      'sex': body.sex.name,
      'h': body.heightCm,
      'w': body.weightKg,
      'tw': body.targetWeightKg,
      'act': body.activity.name,
    },
    'mode': mode.name,
    'goalKcal': goalKcal,
    'macro': {
      'kcal': macroTargets.kcal,
      'p': macroTargets.protein,
      'f': macroTargets.fat,
      'nc': macroTargets.netCarbs,
      'fb': macroTargets.fiber,
      'water': macroTargets.waterMl,
    },
    'screening': screening.flags.map((e) => e.name).toList(),
    'scheduleId': scheduleId,
    'customSchedules': customSchedules.map((e) => e.toJson()).toList(),
    'allergens': allergensFa,
    'budget': budget,
    'calibration': calibration,
    'perFoodUnit': perFoodUnitGrams,
    'ramadanActive': ramadanActive,
    'lat': lat,
    'lng': lng,
    'tz': tzOffset,
    'prayer': prayerMethod,
    'fajrAdj': fajrOffsetMin,
    'maghribAdj': maghribOffsetMin,
  };

  factory UserProfileData.fromJson(Map<String, dynamic> j) {
    final b = j['body'] as Map<String, dynamic>;
    final m = j['macro'] as Map<String, dynamic>;
    return UserProfileData(
      body: BodyProfile(
        age: b['age'] as int,
        sex: Sex.values.firstWhere(
          (e) => e.name == b['sex'],
          orElse: () => Sex.male,
        ),
        heightCm: (b['h'] as num).toDouble(),
        weightKg: (b['w'] as num).toDouble(),
        targetWeightKg: (b['tw'] as num?)?.toDouble(),
        activity: ActivityLevel.values.firstWhere(
          (e) => e.name == b['act'],
          orElse: () => ActivityLevel.light,
        ),
      ),
      mode: AppMode.values.firstWhere(
        (e) => e.name == j['mode'],
        orElse: () => AppMode.caloriesOnly,
      ),
      goalKcal: (j['goalKcal'] as num).toDouble(),
      macroTargets: MacroTargets(
        kcal: (m['kcal'] as num).toDouble(),
        protein: (m['p'] as num).toDouble(),
        fat: (m['f'] as num).toDouble(),
        netCarbs: (m['nc'] as num).toDouble(),
        fiber: (m['fb'] as num).toDouble(),
        waterMl: (m['water'] as num).toDouble(),
      ),
      screening: ScreeningAnswers(
        flags: (j['screening'] as List? ?? [])
            .map(
              (e) => HealthFlag.values.firstWhere(
                (f) => f.name == e,
                orElse: () => HealthFlag.none,
              ),
            )
            .toSet(),
      ),
      scheduleId: j['scheduleId'] as String? ?? '16x8',
      customSchedules: (j['customSchedules'] as List? ?? [])
          .map((e) => FastingSchedule.fromJson(e as Map<String, dynamic>))
          .toList(),
      allergensFa: (j['allergens'] as List? ?? []).cast<String>(),
      budget: j['budget'] as String? ?? 'معمولی',
      calibration: (j['calibration'] as Map? ?? {}).map(
        (k, v) => MapEntry(k as String, (v as num).toDouble()),
      ),
      perFoodUnitGrams: (j['perFoodUnit'] as Map? ?? {}).map(
        (k, v) => MapEntry(k as String, (v as num).toDouble()),
      ),
      ramadanActive: j['ramadanActive'] as bool? ?? false,
      lat: (j['lat'] as num? ?? 35.69).toDouble(),
      lng: (j['lng'] as num? ?? 51.39).toDouble(),
      tzOffset: (j['tz'] as num? ?? 3.5).toDouble(),
      prayerMethod: j['prayer'] as String? ?? 'tehran',
      fajrOffsetMin: j['fajrAdj'] as int? ?? 0,
      maghribOffsetMin: j['maghribAdj'] as int? ?? 0,
    );
  }
}

class AppData {
  AppData({
    required this.onboarded,
    required this.profile,
    required this.meals,
    required this.weights,
    required this.measurements,
    required this.water,
    this.waterGoalClaimedDays = const {},
    required this.wellbeing,
    required this.sessions,
    required this.history,
    required this.userFoods,
    required this.recipes,
    required this.xp,
    this.growth = GrowthData.empty,
    required this.lessonsRead,
    this.libraryReadDates = const {},
    required this.barcodeProducts,
    required this.shoppingChecked,
    required this.darkMode,
    required this.persianDigits,
    this.soundEnabled = true,
    this.musicEnabled = true,
    this.musicTrackId,
    this.musicVolume = 0.12,
    required this.activeTimerThemeId,
    required this.activeGardenThemeId,
    required this.hydrationEnabled,
    required this.hydrationIntervalMin,
    required this.hydrationSkipFast,
  });

  final bool onboarded;
  final UserProfileData profile;
  final List<Meal> meals;
  final List<WeightEntry> weights;
  final List<BodyMeasurement> measurements;
  final List<WaterEntry> water;

  /// Days that already earned hydration goal XP, retained after undoing a log.
  final Set<String> waterGoalClaimedDays;
  final List<WellbeingEntry> wellbeing;
  final FastingSession? sessions; // active session (single)
  final List<FastHistory> history;
  final List<UserFood> userFoods;
  final List<UserRecipe> recipes;
  final int xp;
  final GrowthData growth;
  final int lessonsRead;

  /// The last Jalali reading day for each library article; bounded to400 IDs.
  final Map<String, String> libraryReadDates;
  final Map<String, UserFood> barcodeProducts; // barcode -> user-added product
  /// Checked shopping items keyed by week and item name.
  final Map<String, bool> shoppingChecked;
  final bool darkMode;
  final bool persianDigits;

  /// Quiet optional local interaction cues; existing users can mute in Settings.
  final bool soundEnabled;

  /// Quiet music starts enabled; later mute, track and volume choices persist.
  final bool musicEnabled;
  final String? musicTrackId;
  final double musicVolume;

  /// Selected cosmetic unlocks (lib/domain/gamification/rewards.dart).
  final String? activeTimerThemeId;
  final String? activeGardenThemeId;

  /// Hydration reminders (lib/domain/hydration/hydration.dart).
  final bool hydrationEnabled;
  final int hydrationIntervalMin;

  /// Suppress hydration nudges while a fast is running (dry-fasting users).
  final bool hydrationSkipFast;

  static AppData initial() => AppData(
    onboarded: false,
    profile: UserProfileData.initial(),
    meals: [],
    weights: [],
    measurements: [],
    water: [],
    wellbeing: [],
    sessions: null,
    history: [],
    userFoods: [],
    recipes: [],
    xp: 0,
    lessonsRead: 0,
    barcodeProducts: {},
    shoppingChecked: {},
    darkMode: false,
    persianDigits: true,
    activeTimerThemeId: null,
    activeGardenThemeId: null,
    hydrationEnabled: false,
    hydrationIntervalMin: 120,
    hydrationSkipFast: false,
  );

  AppData copyWith({
    bool? onboarded,
    UserProfileData? profile,
    List<Meal>? meals,
    List<WeightEntry>? weights,
    List<BodyMeasurement>? measurements,
    List<WaterEntry>? water,
    Set<String>? waterGoalClaimedDays,
    List<WellbeingEntry>? wellbeing,
    FastingSession? sessions,
    bool clearSession = false,
    List<FastHistory>? history,
    List<UserFood>? userFoods,
    List<UserRecipe>? recipes,
    int? xp,
    GrowthData? growth,
    int? lessonsRead,
    Map<String, String>? libraryReadDates,
    Map<String, UserFood>? barcodeProducts,
    Map<String, bool>? shoppingChecked,
    bool? darkMode,
    bool? persianDigits,
    bool? soundEnabled,
    bool? musicEnabled,
    String? musicTrackId,
    bool clearMusicTrack = false,
    double? musicVolume,
    String? activeTimerThemeId,
    bool clearTimerTheme = false,
    String? activeGardenThemeId,
    bool clearGardenTheme = false,
    bool? hydrationEnabled,
    int? hydrationIntervalMin,
    bool? hydrationSkipFast,
  }) => AppData(
    onboarded: onboarded ?? this.onboarded,
    profile: profile ?? this.profile,
    meals: meals ?? this.meals,
    weights: weights ?? this.weights,
    measurements: measurements ?? this.measurements,
    water: water ?? this.water,
    waterGoalClaimedDays: waterGoalClaimedDays ?? this.waterGoalClaimedDays,
    wellbeing: wellbeing ?? this.wellbeing,
    sessions: clearSession ? null : (sessions ?? this.sessions),
    history: history ?? this.history,
    userFoods: userFoods ?? this.userFoods,
    recipes: recipes ?? this.recipes,
    xp: xp ?? this.xp,
    growth: growth ?? this.growth,
    lessonsRead: lessonsRead ?? this.lessonsRead,
    libraryReadDates: libraryReadDates ?? this.libraryReadDates,
    barcodeProducts: barcodeProducts ?? this.barcodeProducts,
    shoppingChecked: shoppingChecked ?? this.shoppingChecked,
    darkMode: darkMode ?? this.darkMode,
    persianDigits: persianDigits ?? this.persianDigits,
    soundEnabled: soundEnabled ?? this.soundEnabled,
    musicEnabled: musicEnabled ?? this.musicEnabled,
    musicTrackId: clearMusicTrack ? null : (musicTrackId ?? this.musicTrackId),
    musicVolume: musicVolume ?? this.musicVolume,
    activeTimerThemeId: clearTimerTheme
        ? null
        : (activeTimerThemeId ?? this.activeTimerThemeId),
    activeGardenThemeId: clearGardenTheme
        ? null
        : (activeGardenThemeId ?? this.activeGardenThemeId),
    hydrationEnabled: hydrationEnabled ?? this.hydrationEnabled,
    hydrationIntervalMin: hydrationIntervalMin ?? this.hydrationIntervalMin,
    hydrationSkipFast: hydrationSkipFast ?? this.hydrationSkipFast,
  );

  List<Meal> mealsFor(String dateKey) =>
      meals.where((m) => m.dateKey == dateKey).toList();

  Nutrients totalsFor(String dateKey) {
    var t = Nutrients.zero;
    for (final m in mealsFor(dateKey)) {
      t = t + m.total;
    }
    return t;
  }

  int waterFor(String dateKey) =>
      water.where((w) => w.dateKey == dateKey).fold(0, (a, b) => a + b.ml);

  String? wellbeingKeyFor(String dateKey) =>
      wellbeing.any((w) => w.dateKey == dateKey) ? dateKey : null;

  Map<String, dynamic> toJson() => {
    'onboarded': onboarded,
    'profile': profile.toJson(),
    'meals': meals.map((e) => e.toJson()).toList(),
    'weights': weights.map((e) => e.toJson()).toList(),
    'measurements': measurements.map((e) => e.toJson()).toList(),
    'water': water.map((e) => e.toJson()).toList(),
    'waterGoalClaimedDays': waterGoalClaimedDays.toList(),
    'wellbeing': wellbeing.map((e) => e.toJson()).toList(),
    'session': sessions?.toJson(),
    'history': history.map((e) => e.toJson()).toList(),
    'userFoods': userFoods.map((e) => e.toJson()).toList(),
    'recipes': recipes.map((e) => e.toJson()).toList(),
    'xp': xp,
    'growth': growth.toJson(),
    'lessonsRead': lessonsRead,
    'libraryReadDates': libraryReadDates,
    'barcodeProducts': barcodeProducts.map((k, v) => MapEntry(k, v.toJson())),
    'shoppingChecked': shoppingChecked,
    'darkMode': darkMode,
    'persianDigits': persianDigits,
    'soundEnabled': soundEnabled,
    // Versioned choices distinguish a new explicit mute from the old default.
    'musicPreferenceVersion': 1,
    'musicEnabled': musicEnabled,
    'musicTrackId': musicTrackId,
    'musicVolume': musicVolume,
    'activeTimerThemeId': activeTimerThemeId,
    'activeGardenThemeId': activeGardenThemeId,
    'hydrationEnabled': hydrationEnabled,
    'hydrationIntervalMin': hydrationIntervalMin,
    'hydrationSkipFast': hydrationSkipFast,
  };

  factory AppData.fromJson(Map<String, dynamic> j) => AppData(
    onboarded: j['onboarded'] as bool? ?? false,
    profile: UserProfileData.fromJson(j['profile'] as Map<String, dynamic>),
    meals: (j['meals'] as List? ?? [])
        .map((e) => Meal.fromJson(e as Map<String, dynamic>))
        .toList(),
    weights: (j['weights'] as List? ?? [])
        .map((e) => WeightEntry.fromJson(e as Map<String, dynamic>))
        .toList(),
    measurements: (j['measurements'] as List? ?? [])
        .map((e) => BodyMeasurement.fromJson(e as Map<String, dynamic>))
        .toList(),
    water: (j['water'] as List? ?? [])
        .map((e) => WaterEntry.fromJson(e as Map<String, dynamic>))
        .toList(),
    waterGoalClaimedDays: (j['waterGoalClaimedDays'] as List? ?? [])
        .whereType<String>()
        .toSet(),
    wellbeing: (j['wellbeing'] as List? ?? [])
        .map((e) => WellbeingEntry.fromJson(e as Map<String, dynamic>))
        .toList(),
    sessions: j['session'] != null
        ? FastingSession.fromJson(j['session'] as Map<String, dynamic>)
        : null,
    history: (j['history'] as List? ?? [])
        .map((e) => FastHistory.fromJson(e as Map<String, dynamic>))
        .toList(),
    userFoods: (j['userFoods'] as List? ?? [])
        .map((e) => UserFood.fromJson(e as Map<String, dynamic>))
        .toList(),
    recipes: (j['recipes'] as List? ?? [])
        .map((e) => UserRecipe.fromJson(e as Map<String, dynamic>))
        .toList(),
    xp: j['xp'] as int? ?? 0,
    growth:
        (j['growth'] is Map
                ? GrowthData.fromJson(
                    Map<String, dynamic>.from(j['growth'] as Map),
                  )
                : GrowthData.empty)
            .reconcileXp(j['xp'] as int? ?? 0),
    lessonsRead: j['lessonsRead'] as int? ?? 0,
    libraryReadDates: _libraryReadDatesFromJson(j['libraryReadDates']),
    barcodeProducts: (j['barcodeProducts'] as Map? ?? {}).map(
      (k, v) =>
          MapEntry(k as String, UserFood.fromJson(v as Map<String, dynamic>)),
    ),
    shoppingChecked: (j['shoppingChecked'] as Map? ?? {}).map(
      (k, v) => MapEntry(k as String, v as bool? ?? false),
    ),
    darkMode: j['darkMode'] as bool? ?? false,
    persianDigits: j['persianDigits'] as bool? ?? true,
    soundEnabled: j['soundEnabled'] is bool ? j['soundEnabled'] as bool : true,
    musicEnabled: _musicEnabledFromJson(j),
    musicTrackId: j['musicTrackId'] is String
        ? j['musicTrackId'] as String
        : null,
    musicVolume: j['musicVolume'] is num && (j['musicVolume'] as num).isFinite
        ? (j['musicVolume'] as num).toDouble().clamp(0.0, 0.35)
        : 0.12,
    activeTimerThemeId: j['activeTimerThemeId'] as String?,
    activeGardenThemeId: j['activeGardenThemeId'] as String?,
    hydrationEnabled: j['hydrationEnabled'] as bool? ?? false,
    hydrationIntervalMin: j['hydrationIntervalMin'] as int? ?? 120,
    hydrationSkipFast: j['hydrationSkipFast'] as bool? ?? false,
  );

  static bool _musicEnabledFromJson(Map<String, dynamic> json) {
    final enabled = json['musicEnabled'];
    if (enabled is! bool) return true;
    final version = json['musicPreferenceVersion'];
    if (version is int && version >= 1) return enabled;
    if (enabled) return true;

    // Earlier builds persisted false even when music was never configured.
    // A selected track or changed volume indicates a prior intentional choice;
    // preserve that mute. Untouched legacy defaults adopt the new default once
    // saved. Subsequent explicit mutes carry the version above and stay muted.
    final track = json['musicTrackId'];
    final volume = json['musicVolume'];
    final configuredTrack = track is String && track.trim().isNotEmpty;
    final configuredVolume =
        volume is num && volume.isFinite && volume.toDouble() != 0.12;
    return !configuredTrack && !configuredVolume;
  }

  static Map<String, String> _libraryReadDatesFromJson(Object? value) {
    if (value is! Map) return const {};
    final dates = <String, String>{};
    final idPattern = RegExp(r'^article_([0-9]{3})$');
    final datePattern = RegExp(r'^([0-9]{4})-([0-9]{2})-([0-9]{2})$');
    for (final entry in value.entries) {
      if (entry.key is! String || entry.value is! String) continue;
      final id = idPattern.firstMatch(entry.key as String);
      final date = datePattern.firstMatch(entry.value as String);
      if (id == null || date == null) continue;
      final number = int.parse(id[1]!);
      final year = int.parse(date[1]!);
      final month = int.parse(date[2]!);
      final day = int.parse(date[3]!);
      if (number < 1 ||
          number > 400 ||
          year < 1 ||
          year > 3177 ||
          month < 1 ||
          month > 12 ||
          day < 1 ||
          day > JalaliDate.daysInMonth(year, month)) {
        continue;
      }
      dates[entry.key as String] = entry.value as String;
    }
    return Map.unmodifiable(dates);
  }
}

/// Jalali "today" helper for all dateKey usage.
String todayKey() => JalaliDate.today().key;
