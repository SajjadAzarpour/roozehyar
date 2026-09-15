/// Application state: single ChangeNotifier holding AppData + derived views,
/// wired through an InheritedNotifier. No third-party state package needed.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/jalali/jalali.dart';
import '../core/notifications.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../domain/fasting/fasting.dart';
import '../domain/food/food.dart';
import '../domain/gamification/gamification.dart';
import '../domain/nutrition/nutrition_engine.dart';
import '../domain/safety/safety.dart';

class AppState extends ChangeNotifier {
  AppState._(this.data);

  static final Store _store = Store();
  static List<Food> _foods = const [];
  static List<Food> get foods => _foods;

  static Future<AppState> boot() async {
    final d = await _store.load();
    // Bundled dataset + user-created foods (never overwritten by migrations).
    _foods = [
      ...await Store.loadFoods(),
      for (final uf in d.userFoods) uf.asFood(),
    ];
    final state = AppState._(d);
    if (d.sessions != null &&
        d.sessions!.status != SessionStatus.stopped) {
      state._startTicker();
    }
    return state;
  }

  AppData data;
  Timer? _ticker;
  DateTime now = DateTime.now();

  static final _rng = Random();
  static Random get _rand => _rng;

  FastingSession? get activeSession => data.sessions;

  Duration get sessionElapsed =>
      activeSession?.elapsedAt(now.toUtc()) ?? Duration.zero;

  bool get isFastingNow {
    final s = activeSession;
    if (s == null) return false;
    return s.status == SessionStatus.running || s.status == SessionStatus.paused;
  }

  bool get inEatingWindow {
    final s = activeSession;
    if (s == null) return true;
    return s.targetHours * 60 <= sessionElapsed.inMinutes;
  }

  Nutrients get todayTotals => data.totalsFor(todayKey());

  MacroTargets get targets => data.profile.macroTargets;

  double get kcalLeft => targets.kcal - todayTotals.kcal;

  Future<void> _persist() async {
    await _store.save(data);
    notifyListeners();
  }

  // ── Onboarding / profile ─────────────────────────────────────────────
  Future<void> completeOnboarding(UserProfileData profile) async {
    data = data.copyWith(profile: profile, onboarded: true);
    await _persist();
  }

  Future<void> setMode(AppMode mode) async {
    final plan = computePlan(
      profile: data.profile.body,
      mode: mode,
      targetWeightKg: data.profile.body.targetWeightKg,
    );
    data = data.copyWith(
        profile: data.profile.copyWith(
            mode: mode, goalKcal: plan.targets.kcal, macroTargets: plan.targets));
    await _persist();
  }

  Future<void> setMacros(MacroTargets targets, double kcal) async {
    data = data.copyWith(
        profile: data.profile.copyWith(
            macroTargets: targets, goalKcal: kcal));
    await _persist();
  }

  Future<void> setSchedule(String id) async {
    data = data.copyWith(profile: data.profile.copyWith(scheduleId: id));
    await _persist();
  }

  Future<void> addCustomSchedule(FastingSchedule s) async {
    final list = [...data.profile.customSchedules, s];
    data = data.copyWith(profile: data.profile.copyWith(customSchedules: list));
    await _persist();
  }

  Future<void> setScreening(ScreeningAnswers a) async {
    data = data.copyWith(profile: data.profile.copyWith(screening: a));
    await _persist();
  }

  Future<void> updateWeight(double kg) async {
    final wk = todayKey();
    final ws = [
      for (final w in data.weights)
        if (w.dateKey != wk) w,
      WeightEntry(dateKey: wk, kg: kg),
    ]..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    final body = data.profile.body;
    data = data.copyWith(
      weights: ws,
      profile: data.profile.copyWith(
          body: BodyProfile(
              age: body.age,
              sex: body.sex,
              heightCm: body.heightCm,
              weightKg: kg,
              targetWeightKg: body.targetWeightKg,
              activity: body.activity)),
    );
    await _persist();
  }

  Future<void> addMeasurement(BodyMeasurement m) async {
    data = data.copyWith(measurements: [...data.measurements, m]);
    await _persist();
  }

  Future<void> addAllergen(String a) async {
    data = data.copyWith(
        profile: data.profile
            .copyWith(allergensFa: [...data.profile.allergensFa, a]));
    await _persist();
  }

  Future<void> setBudget(String b) async {
    data = data.copyWith(profile: data.profile.copyWith(budget: b));
    await _persist();
  }

  Future<void> calibrateUnit(String unitId, double grams) async {
    final cal = {...data.profile.calibration, unitId: grams};
    data = data.copyWith(profile: data.profile.copyWith(calibration: cal));
    await _persist();
  }

  Future<void> setRamadan({bool? active, double? lat, double? lng,
      int? fajrAdj, int? maghribAdj, String? method}) async {
    final p = data.profile;
    data = data.copyWith(
        profile: p.copyWith(
            ramadanActive: active ?? p.ramadanActive,
            lat: lat ?? p.lat,
            lng: lng ?? p.lng,
            fajrOffsetMin: fajrAdj ?? p.fajrOffsetMin,
            maghribOffsetMin: maghribAdj ?? p.maghribOffsetMin,
            prayerMethod: method ?? p.prayerMethod));
    await _persist();
  }

  // ── Meals ────────────────────────────────────────────────────────────
  Future<void> logMeal(Meal meal) async {
    final meals = [...data.meals, meal];
    var xp = data.xp + (xpRules['meal_logged']?.xp ?? 0);
    final t = meals
        .where((m) => m.dateKey == meal.dateKey)
        .fold(Nutrients.zero, (a, m) => a + m.total);
    if (t.protein >= targets.protein) xp += xpRules['protein_goal']!.xp;
    if (t.fiber >= targets.fiber) xp += xpRules['fibre_goal']!.xp;
    data = data.copyWith(meals: meals, xp: xp);
    await _persist();
  }

  Future<void> removeMeal(String uid) async {
    data = data.copyWith(meals: [
      for (final m in data.meals)
        if (m.uid != uid) m
    ]);
    await _persist();
  }

  Future<void> saveUserFood(UserFood f) async {
    final list = [...data.userFoods, f];
    data = data.copyWith(userFoods: list);
    _foods = [..._foods, f.asFood()];
    await _persist();
  }

  Future<void> saveRecipe(UserRecipe r) async {
    data = data.copyWith(recipes: [...data.recipes, r]);
    await _persist();
  }

  Future<void> deleteRecipe(String uid) async {
    data = data.copyWith(recipes: [
      for (final r in data.recipes)
        if (r.uid != uid) r
    ]);
    await _persist();
  }

  // ── Water & wellbeing ────────────────────────────────────────────────
  Future<void> addWater(int ml) async {
    final wk = todayKey();
    data = data
        .copyWith(water: [...data.water, WaterEntry(dateKey: wk, ml: ml)]);
    var xp = data.xp;
    if (data.waterFor(wk) >= targets.waterMl) {
      xp += xpRules['water_goal']!.xp;
    }
    data = data.copyWith(xp: xp);
    await _persist();
  }

  Future<void> logWellbeing(WellbeingEntry w) async {
    final list = [
      for (final e in data.wellbeing)
        if (e.dateKey != w.dateKey) e,
      w
    ];
    data = data.copyWith(
        wellbeing: list, xp: data.xp + (xpRules['wellbeing_logged']?.xp ?? 0));
    await _persist();
  }

  Future<void> markLessonRead(int index1Based) async {
    if (data.lessonsRead >= index1Based) return;
    data = data.copyWith(
        lessonsRead: index1Based, xp: data.xp + (xpRules['lesson_done']?.xp ?? 0));
    await _persist();
  }

  WellbeingEntry? wellbeingFor(String key) {
    for (final w in data.wellbeing) {
      if (w.dateKey == key) return w;
    }
    return null;
  }

  // ── Fasting session control ──────────────────────────────────────────
  FastingSchedule currentSchedule() {
    final id = data.profile.scheduleId;
    for (final s in data.profile.customSchedules) {
      if (s.id == id) return s;
    }
    return FastingSchedule.byId(id) ?? FastingSchedule.byId('16x8')!;
  }

  Future<void> startFast({double? targetHoursOverride}) async {
    final sched = currentSchedule();
    var target = targetHoursOverride ?? sched.fastHours;
    // Safety cap: flagged users never start a fast longer than 14h, even if
    // a longer preset was saved before screening.
    final maxHours = data.profile.screening.maxSafeFastHours();
    if (target > maxHours) target = maxHours;
    final s = FastingSession(
      id: 'fast-${DateTime.now().millisecondsSinceEpoch}',
      scheduleId: sched.id,
      targetHours: target,
      startedAtUtc: DateTime.now().toUtc(),
    );
    data = data.copyWith(sessions: s);
    _startTicker();
    final goalAt = s.startedAtUtc.toLocal()
        .add(Duration(minutes: (target * 60).round()));
    await Notifier.instance.scheduleFastGoal(atLocal: goalAt);
    await Notifier.instance.scheduleWindowClose(
        closeAtLocal: goalAt,
        lead: const Duration(minutes: 30));
    await _persist();
  }

  Future<void> pauseFast() async {
    final s = activeSession;
    if (s == null || s.status != SessionStatus.running) return;
    s.status = SessionStatus.paused;
    s.pausedAtUtc = DateTime.now().toUtc();
    await _persist();
  }

  Future<void> resumeFast() async {
    final s = activeSession;
    if (s == null || s.status != SessionStatus.paused) return;
    final p = s.pausedAtUtc;
    if (p != null) s.pausedTotal += DateTime.now().toUtc().difference(p);
    s.pausedAtUtc = null;
    s.status = SessionStatus.running;
    await _persist();
  }

  /// Explicit user correction of a mis-set timer. Positive delta adds elapsed
  /// time (start moves earlier); the anti-cheat floor is re-anchored to the
  /// corrected value so the change is honored instead of clamped away.
  Future<void> correctFastTime({required int deltaMinutes}) async {
    final s = activeSession;
    if (s == null) return;
    final shift = Duration(minutes: deltaMinutes);
    s.startedAtUtc = s.startedAtUtc.subtract(shift);
    final nowUtc = DateTime.now().toUtc();
    var e = nowUtc.difference(s.startedAtUtc) - s.pausedTotal;
    if (e.isNegative) e = Duration.zero;
    s.lastElapsed = e;
    await _persist();
  }

  Future<void> stopFast({CheckIn? checkIn, bool endedEarly = false,
      String? endReasonFa}) async {
    final s = activeSession;
    if (s == null) return;
    s.status = SessionStatus.stopped;
    s.stoppedAtUtc = DateTime.now().toUtc();
    s.endedEarly = endedEarly;
    s.endReasonFa = endReasonFa;
    s.checkIn = checkIn;
    final actual = s.elapsedAt(s.stoppedAtUtc!).inMinutes / 60.0;
    final completed = actual >= s.targetHours - 0.05 && !endedEarly;
    final hist = [...data.history, FastHistory(
      sessionId: s.id,
      dateKey: JalaliDate.fromDateTime(DateTime.now()).key,
      targetHours: s.targetHours,
      actualHours: actual,
      completed: completed,
    )];
    var xp = data.xp;
    if (completed) xp += xpRules['fast_completed']!.xp;
    data = data.copyWith(history: hist, clearSession: true, xp: xp);
    _stopTicker();
    await Notifier.instance.cancelFastGoal();
    await Notifier.instance.cancelWindowClose();
    await _persist();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      now = DateTime.now();
      final s = activeSession;
      if (s != null) {
        final e = s.elapsedAt(now.toUtc());
        // persist anti-cheat floor every 60s
        if (e.inSeconds % 60 == 0) _persist();
      }
      notifyListeners();
    });
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  @override
  void dispose() {
    _stopTicker();
    super.dispose();
  }

  // ── Gamification views ───────────────────────────────────────────────
  List<DailyMission> todaysMissions() {
    final wk = todayKey();
    final hasMeal = data.mealsFor(wk).isNotEmpty;
    final water = data.waterFor(wk) >= targets.waterMl;
    final groups = data
        .mealsFor(wk)
        .expand((m) => m.items)
        .map((i) => i.foodId.split(':').first)
        .toSet();
    final diverse = _groupCount(groups) >= 3;
    final fastDone = data.history.any((h) =>
        h.dateKey == wk && h.completed);
    final wellbeing = data.wellbeing.any((w) => w.dateKey == wk);
    return dailyMissions(
        hasLoggedMeal: hasMeal,
        waterGoalMet: water,
        fastCompletedOnPlan: fastDone,
        wellbeingLogged: wellbeing,
        diverseFoods: diverse);
  }

  int _groupCount(Set<String> ids) {
    final groups = <FoodGroup>{};
    for (final f in foods) {
      if (ids.contains(f.id)) groups.add(f.group);
    }
    return groups.length;
  }

  List<WeeklyMission> thisWeeksMissions() {
    final now = JalaliDate.today();
    final keys = now.weekKeys.toSet();
    final daysLogged = data.meals
        .where((m) => keys.contains(m.dateKey))
        .map((m) => m.dateKey)
        .toSet()
        .length;
    final fasts = data.history
        .where((h) => keys.contains(h.dateKey) && h.completed)
        .length;
    var veg = 0;
    for (final m in data.meals.where((m) => keys.contains(m.dateKey))) {
      for (final i in m.items) {
        final f = foods.where((e) => e.id == i.foodId).firstOrNull;
        if (f != null &&
            (f.group == FoodGroup.vegetable || f.group == FoodGroup.legume)) {
          veg++;
        }
      }
    }
    return weeklyMissions(
        daysLogged: daysLogged, fastsCompleted: fasts, vegServings: veg);
  }

  int get xp => data.xp;
  int get gardenStage => gamificationStage(xp);

  /// Distinct food-group ids ever eaten (for variety badge).
  int get varietyGroups {
    final groups = <FoodGroup>{};
    for (final m in data.meals) {
      for (final i in m.items) {
        final f = foodById(i.foodId);
        if (f != null) groups.add(f.group);
      }
    }
    return groups.length;
  }

  /// Consecutive days (up to 7) with at least one logged meal.
  int get logsStreak7 {
    var count = 0;
    var day = JalaliDate.today();
    for (var i = 0; i < 7; i++) {
      if (data.meals.any((m) => m.dateKey == day.key)) {
        count++;
      } else {
        break;
      }
      day = day.addDays(-1);
    }
    return count;
  }

  static int gamificationStage(int xp) {
    // imported late to avoid top-level name clash
    return (xp ~/ 150).clamp(0, 5);
  }

  // ── Backup / restore / erase ────────────────────────────────────────
  String exportEncrypted(String password) =>
      BackupCodec.export(data, password);

  Future<bool> importFrom(String fileContents, String password) async {
    final res = BackupCodec.import(fileContents, password);
    if (res == null) return false;
    data = res.data;
    _foods = [...await Store.loadFoods(),
      for (final uf in data.userFoods) uf.asFood()];
    if (data.sessions != null) _startTicker();
    await _persist();
    return true;
  }

  Future<void> eraseEverything() async {
    _stopTicker();
    await _store.eraseAll();
    data = AppData.initial();
    _foods = await Store.loadFoods();
    notifyListeners();
  }

  Future<void> setDarkMode(bool v) async {
    data = data.copyWith(darkMode: v);
    await _persist();
  }

  Future<void> setPersianDigits(bool v) async {
    data = data.copyWith(persianDigits: v);
    await _persist();
  }

  // ── Misc helpers ────────────────────────────────────────────────────
  String newUid(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_rand.nextInt(1 << 20)}';

  Food? foodById(String id) {
    for (final f in foods) {
      if (f.id == id) return f;
    }
    return null;
  }
}
