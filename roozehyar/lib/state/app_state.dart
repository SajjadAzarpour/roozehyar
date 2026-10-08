/// Application state: single ChangeNotifier holding AppData + derived views,
/// wired through an InheritedNotifier. No third-party state package needed.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/format.dart';
import '../core/app_sounds.dart';
import '../core/app_music.dart';
import '../core/jalali/jalali.dart';
import '../core/notifications.dart';
import '../core/widget_bridge.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../domain/fasting/fasting.dart';
import '../domain/food/food.dart';
import '../domain/gamification/gamification.dart';
import '../domain/gamification/rewards.dart';
import '../domain/hydration/hydration.dart';
import '../domain/health/health_sync.dart';
import '../domain/nutrition/nutrition_engine.dart';
import '../domain/ramadan/ramadan.dart';
import '../domain/safety/safety.dart';
import '../domain/subscription/subscription_access.dart';

class AppState extends ChangeNotifier {
  AppState._(this.data, this.subscription);

  final SubscriptionAccess subscription;

  static final Store _store = Store();
  static List<Food> _foods = const [];
  static List<Food> get foods => _foods;
  static List<Food>? _foodByIdOwner;
  static Map<String, Food> _foodByIdMap = const {};

  static Future<AppState> boot({SubscriptionAccess? subscription}) async {
    // Start the introductory period before onboarding or loading profile data.
    final access = subscription ?? await SubscriptionAccess.boot();
    final d = await _store.load();
    // Bundled dataset + user-created foods.
    _foods = [
      ...await Store.loadFoods(),
      for (final uf in d.userFoods) uf.asFood(),
    ];
    final state = AppState._(d, access);
    AppSounds.instance.configure(enabled: d.soundEnabled);
    AppMusic.instance.configure(
      enabled: d.musicEnabled,
      trackId: d.musicTrackId,
      volume: d.musicVolume,
    );
    if (d.sessions != null && d.sessions!.status != SessionStatus.stopped) {
      state._startTicker();
      unawaited(state._syncFastNotifications());
    }
    if (d.profile.ramadanActive) {
      unawaited(state._syncRamadanNotifications());
    }
    unawaited(state._syncHydrationNotifications());
    unawaited(state.refreshHealthPeek());
    unawaited(state._syncWidget());
    return state;
  }

  AppData data;
  Timer? _ticker;
  DateTime now = DateTime.now();

  /// Refresh time-derived UI without persistence or platform-service work.
  void refreshClock() {
    now = DateTime.now();
    notifyListeners();
  }

  /// In-memory Health Connect peek for the dashboard (spec post-MVP). Never
  /// persisted and never prompts — null while unavailable or unauthorized,
  /// in which case the UI keeps its static fallback text.
  HealthSyncResult? healthPeek;

  /// Pull-to-refresh: recompute time-derived views, refresh the optional
  /// health peek and re-materialize reminders. Writes nothing to disk.
  Future<void> refresh() async {
    now = DateTime.now();
    unawaited(refreshHealthPeek());
    unawaited(_syncHydrationNotifications());
    await _syncWidget();
    notifyListeners();
  }

  Future<void> refreshHealthPeek() async {
    try {
      final result = await HealthSync().peekTodaySteps();
      if (result.available && result.authorized && result.steps != null) {
        healthPeek = result;
        notifyListeners();
      }
    } catch (_) {
      // No health service on this device (tests/desktop) — stay silent.
    }
  }

  static final _rng = Random();
  static Random get _rand => _rng;

  FastingSession? get activeSession => data.sessions;

  Duration get sessionElapsed =>
      activeSession?.elapsedAt(now.toUtc()) ?? Duration.zero;

  bool get isFastingNow {
    final s = activeSession;
    if (s == null) return false;
    return s.status == SessionStatus.running ||
        s.status == SessionStatus.paused;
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
    unawaited(_syncWidget());
    notifyListeners();
  }

  String get widgetStatus {
    final session = activeSession;
    if (session != null && isFastingNow) {
      return 'در حال فست · هدف ${Fmt.n(session.targetHours.round())} ساعت';
    }
    return 'آماده شروع فست';
  }

  String get widgetDetails =>
      'امروز: ${Fmt.n(todayTotals.kcal.round())} کیلوکالری';

  Future<void> _syncWidget() =>
      WidgetBridge.update(status: widgetStatus, details: widgetDetails);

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
        mode: mode,
        goalKcal: plan.targets.kcal,
        macroTargets: plan.targets,
      ),
    );
    await _persist();
  }

  Future<void> setMacros(MacroTargets targets, double kcal) async {
    data = data.copyWith(
      profile: data.profile.copyWith(macroTargets: targets, goalKcal: kcal),
    );
    await _persist();
  }

  Future<void> setSchedule(String id) async {
    data = data.copyWith(profile: data.profile.copyWith(scheduleId: id));
    await _persist();
    if (data.sessions?.status == SessionStatus.running) {
      await _syncFastNotifications();
    }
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

  Future<void> updateWeight(double kg) => editWeight(todayKey(), kg);

  /// Insert or replace the weight entry for an explicit Jalali date key.
  /// When the touched entry is the most recent one, the profile weight and
  /// derived targets follow it — an older entry's edit leaves them alone.
  Future<void> editWeight(String dateKey, double kg) async {
    final ws = [
      for (final w in data.weights)
        if (w.dateKey != dateKey) w,
      WeightEntry(dateKey: dateKey, kg: kg),
    ]..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    data = data.copyWith(weights: ws);
    await _syncProfileToLatestWeight(ws);
    await _persist();
  }

  /// Remove a past weight entry. If the latest entry is removed, the profile
  /// weight falls back to the new latest one so the dashboard stays honest.
  Future<void> deleteWeight(String dateKey) async {
    final ws = [
      for (final w in data.weights)
        if (w.dateKey != dateKey) w,
    ]..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    data = data.copyWith(weights: ws);
    await _syncProfileToLatestWeight(ws);
    await _persist();
  }

  /// Keep profile.body.weightKg (and computed targets) aligned with the most
  /// recent weight entry. A custom plan is intentionally preserved, matching
  /// the original updateWeight behaviour.
  Future<void> _syncProfileToLatestWeight(List<WeightEntry> ws) async {
    if (ws.isEmpty) return;
    final latest = ws.last.kg;
    final body = data.profile.body;
    if (latest == body.weightKg) return;
    final updatedBody = BodyProfile(
      age: body.age,
      sex: body.sex,
      heightCm: body.heightCm,
      weightKg: latest,
      targetWeightKg: body.targetWeightKg,
      activity: body.activity,
    );
    var profile = data.profile.copyWith(body: updatedBody);
    if (data.profile.mode != AppMode.custom) {
      final plan = computePlan(
        profile: updatedBody,
        mode: data.profile.mode,
        targetWeightKg: updatedBody.targetWeightKg,
      );
      profile = profile.copyWith(
        goalKcal: plan.targets.kcal,
        macroTargets: plan.targets,
      );
    }
    data = data.copyWith(profile: profile);
  }

  Future<void> addMeasurement(BodyMeasurement m) async {
    // Upsert by Jalali day so re-saving today replaces the earlier entry
    // (mirrors updateWeight) instead of stacking duplicates, and keep the
    // history sorted so charts read chronologically.
    final ms = [
      for (final old in data.measurements)
        if (old.dateKey != m.dateKey) old,
      m,
    ]..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    data = data.copyWith(measurements: ms);
    await _persist();
  }

  /// Measurement history sorted by date (older → newer). Boot-loaded legacy
  /// data may be unordered because old versions appended blindly.
  List<BodyMeasurement> get measurementsSorted =>
      [...data.measurements]..sort((a, b) => a.dateKey.compareTo(b.dateKey));

  BodyMeasurement? get latestMeasurement {
    final ms = measurementsSorted;
    return ms.isEmpty ? null : ms.last;
  }

  Future<void> addAllergen(String a) async {
    final value = a.trim();
    if (value.isEmpty || data.profile.allergensFa.contains(value)) return;
    data = data.copyWith(
      profile: data.profile.copyWith(
        allergensFa: [...data.profile.allergensFa, value],
      ),
    );
    await _persist();
  }

  Future<void> removeAllergen(String allergen) async {
    if (!data.profile.allergensFa.contains(allergen)) return;
    data = data.copyWith(
      profile: data.profile.copyWith(
        allergensFa: [
          for (final value in data.profile.allergensFa)
            if (value != allergen) value,
        ],
      ),
    );
    await _persist();
  }

  Future<void> setBudget(String b) async {
    if (!{'اقتصادی', 'معمولی', 'آزاد'}.contains(b)) return;
    data = data.copyWith(profile: data.profile.copyWith(budget: b));
    await _persist();
  }

  Future<void> calibrateUnit(String unitId, double grams) async {
    final cal = {...data.profile.calibration, unitId: grams};
    data = data.copyWith(profile: data.profile.copyWith(calibration: cal));
    await _persist();
  }

  Future<void> setRamadan({
    bool? active,
    double? lat,
    double? lng,
    int? fajrAdj,
    int? maghribAdj,
    String? method,
  }) async {
    final p = data.profile;
    data = data.copyWith(
      profile: p.copyWith(
        ramadanActive: active ?? p.ramadanActive,
        lat: lat ?? p.lat,
        lng: lng ?? p.lng,
        fajrOffsetMin: fajrAdj ?? p.fajrOffsetMin,
        maghribOffsetMin: maghribAdj ?? p.maghribOffsetMin,
        prayerMethod: method ?? p.prayerMethod,
      ),
    );
    await _persist();
    await _syncRamadanNotifications();
    // Ramadan changes the allowed drinking window (spec §5.10).
    unawaited(_syncHydrationNotifications());
  }

  Future<void> _syncRamadanNotifications() async {
    final p = data.profile;
    if (!p.ramadanActive) {
      await Notifier.instance.cancelRamadan();
      return;
    }
    final method = PrayerMethod.values.firstWhere(
      (m) => m.name == p.prayerMethod,
      orElse: () => PrayerMethod.tehran,
    );
    final start = DateTime.now();
    final days = <RamadanNotificationDay>[];
    for (var i = 0; i < 45; i++) {
      final times = ramadanTimes(
        date: DateTime(start.year, start.month, start.day + i),
        lat: p.lat,
        lng: p.lng,
        tzOffsetHours: p.tzOffset,
        method: method,
        fajrOffsetMin: p.fajrOffsetMin,
        maghribOffsetMin: p.maghribOffsetMin,
      );
      days.add(
        RamadanNotificationDay(
          fajrLocal: times.fajr,
          maghribLocal: times.maghrib,
        ),
      );
    }
    await Notifier.instance.scheduleRamadan(days: days);
  }

  Future<void> setHydration({
    bool? enabled,
    int? intervalMin,
    bool? skipFast,
  }) async {
    data = data.copyWith(
      hydrationEnabled: enabled ?? data.hydrationEnabled,
      hydrationIntervalMin: intervalMin ?? data.hydrationIntervalMin,
      hydrationSkipFast: skipFast ?? data.hydrationSkipFast,
    );
    await _persist();
    unawaited(_syncHydrationNotifications());
  }

  /// Pre-materialize hydration one-shots. Ramadan: only between maghrib and
  /// fajr (next 3 days, refreshed on every launch); otherwise waking hours.
  Future<void> _syncHydrationNotifications() async {
    await Notifier.instance.cancelHydration();
    if (!data.hydrationEnabled) return;
    final p = data.profile;
    var windows = const <({DateTime start, DateTime end})>[];
    if (p.ramadanActive) {
      final method = PrayerMethod.values.firstWhere(
        (m) => m.name == p.prayerMethod,
        orElse: () => PrayerMethod.tehran,
      );
      final base = DateTime.now();
      windows = [
        for (var i = 0; i <= 2; i++)
          () {
            final times = ramadanTimes(
              date: DateTime(base.year, base.month, base.day + i),
              lat: p.lat,
              lng: p.lng,
              tzOffsetHours: p.tzOffset,
              method: method,
              fajrOffsetMin: p.fajrOffsetMin,
              maghribOffsetMin: p.maghribOffsetMin,
            );
            final nextFajr = ramadanTimes(
              date: DateTime(base.year, base.month, base.day + i + 1),
              lat: p.lat,
              lng: p.lng,
              tzOffsetHours: p.tzOffset,
              method: method,
              fajrOffsetMin: p.fajrOffsetMin,
              maghribOffsetMin: p.maghribOffsetMin,
            ).fajr;
            return (start: times.maghrib, end: nextFajr);
          }(),
      ];
    }
    var slots = planHydrationReminders(
      now: DateTime.now(),
      intervalMin: data.hydrationIntervalMin.clamp(30, 360),
      ramadanActive: p.ramadanActive,
      windows: windows,
    );
    // Dry-fast opt-out: while a fast is running, silence nudges until the
    // eating window opens today. Later days stay as scheduled — the next
    // app open re-syncs anyway.
    final session = activeSession;
    if (!p.ramadanActive &&
        data.hydrationSkipFast &&
        session != null &&
        session.status == SessionStatus.running) {
      final goalAt = session.startedAtUtc
          .add(Duration(minutes: (session.targetHours * 60).round()))
          .add(session.pausedTotal)
          .toLocal();
      slots = skipSlotsBefore(slots, goalAt);
    }
    await Notifier.instance.scheduleHydration([
      for (final s in slots) (id: s.id, atLocal: s.atLocal, bodyFa: s.bodyFa),
    ]);
  }

  FastingSchedule _scheduleForSession(String id) {
    for (final schedule in data.profile.customSchedules) {
      if (schedule.id == id) return schedule;
    }
    return FastingSchedule.byId(id) ?? currentSchedule();
  }

  Future<void> _syncFastNotifications() async {
    final session = activeSession;
    if (session == null || session.status != SessionStatus.running) {
      await Notifier.instance.cancelFastGoal();
      await Notifier.instance.cancelWindowClose();
      return;
    }
    final schedule = _scheduleForSession(session.scheduleId);
    final goalAt = session.startedAtUtc
        .add(Duration(minutes: (session.targetHours * 60).round()))
        .add(session.pausedTotal)
        .toLocal();
    final closeAt = goalAt.add(
      Duration(minutes: (schedule.eatingHours * 60).round()),
    );
    await Notifier.instance.scheduleFastGoal(atLocal: goalAt);
    await Notifier.instance.scheduleWindowClose(closeAtLocal: closeAt);
  }

  // ── Meals ────────────────────────────────────────────────────────────
  Future<void> logMeal(Meal meal) async {
    final before = data.totalsFor(meal.dateKey);
    final meals = [...data.meals, meal];
    var xp = data.xp + (xpRules['meal_logged']?.xp ?? 0);
    final after = before + meal.total;
    // Goal rewards are earned when the day crosses the threshold, once per
    // day. Repeated meal entries after the threshold must not farm XP.
    if (before.protein < targets.protein && after.protein >= targets.protein) {
      xp += xpRules['protein_goal']!.xp;
    }
    if (before.fiber < targets.fiber && after.fiber >= targets.fiber) {
      xp += xpRules['fibre_goal']!.xp;
    }
    // Variety reward: crossing 3 distinct food groups today, same threshold
    // as the daily 'diverse' mission, once per day by construction.
    Set<String> groupIds(List<Meal> list) => list
        .where((m) => m.dateKey == meal.dateKey)
        .expand((m) => m.items)
        .map((i) => i.foodId.split(':').first)
        .toSet();
    if (_groupCount(groupIds(data.meals)) < 3 &&
        _groupCount(groupIds(meals)) >= 3) {
      xp += xpRules['variety']!.xp;
    }
    // Comeback reward: first log after at least one fully missed day. The
    // first-log-of-the-day guard keeps it to once per return.
    final gapDays = _gapDaysToPreviousLog(meal.dateKey);
    if (gapDays != null &&
        gapDays >= 2 &&
        data.mealsFor(meal.dateKey).isEmpty) {
      xp += xpRules['comeback']!.xp;
    }
    data = data.copyWith(meals: meals, xp: xp);
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.success));
  }

  /// Whole Jalali days between [dateKey] and the nearest earlier logged day;
  /// null when no earlier day exists (first-ever log is not a comeback).
  int? _gapDaysToPreviousLog(String dateKey) {
    final day = JalaliDate.fromKey(dateKey).epochDay;
    int? best;
    for (final m in data.meals) {
      if (m.dateKey == dateKey) continue;
      final d = JalaliDate.fromKey(m.dateKey).epochDay;
      if (d < day && (best == null || d > best)) best = d;
    }
    return best == null ? null : day - best;
  }

  /// Replace an existing meal without awarding logging XP a second time.
  Future<void> updateMeal(Meal meal) async {
    final index = data.meals.indexWhere((m) => m.uid == meal.uid);
    if (index == -1) return;
    final meals = [...data.meals]..[index] = meal;
    data = data.copyWith(meals: meals);
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.success));
  }

  Future<Meal?> removeMeal(String uid) async {
    final idx = data.meals.indexWhere((m) => m.uid == uid);
    if (idx == -1) return null;
    final removed = data.meals[idx];
    data = data.copyWith(
      meals: [
        for (final m in data.meals)
          if (m.uid != uid) m,
      ],
    );
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.dismiss));
    return removed;
  }

  /// Restores a meal deleted via [removeMeal] without re-awarding XP,
  /// so "undo delete" never inflates gamification.
  Future<void> restoreMeal(Meal meal) async {
    if (data.meals.any((m) => m.uid == meal.uid)) return;
    final meals = [...data.meals, meal]
      ..sort((a, b) => a.loggedAtUtc.compareTo(b.loggedAtUtc));
    data = data.copyWith(meals: meals);
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.undo));
  }

  Future<void> saveUserFood(UserFood f) async {
    final list = [
      for (final old in data.userFoods)
        if (old.uid != f.uid) old,
      f,
    ];
    data = data.copyWith(userFoods: list);
    _foods = [
      for (final food in _foods)
        if (food.id != 'user:${f.uid}') food,
      f.asFood(),
    ];
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.success));
  }

  Future<void> deleteUserFood(String uid) async {
    if (!data.userFoods.any((f) => f.uid == uid)) return;
    final barcodeProducts = {...data.barcodeProducts}
      ..removeWhere((_, food) => food.uid == uid);
    data = data.copyWith(
      userFoods: [
        for (final f in data.userFoods)
          if (f.uid != uid) f,
      ],
      barcodeProducts: barcodeProducts,
    );
    _foods = [
      for (final f in _foods)
        if (f.id != 'user:$uid') f,
    ];
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.dismiss));
  }

  Future<void> saveRecipe(UserRecipe r) async {
    data = data.copyWith(
      recipes: [
        for (final old in data.recipes)
          if (old.uid != r.uid) old,
        r,
      ],
    );
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.success));
  }

  Future<void> deleteRecipe(String uid) async {
    if (!data.recipes.any((recipe) => recipe.uid == uid)) return;
    data = data.copyWith(
      recipes: [
        for (final r in data.recipes)
          if (r.uid != uid) r,
      ],
    );
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.dismiss));
  }

  bool isShoppingChecked(String key) => data.shoppingChecked[key] ?? false;

  Future<void> setShoppingChecked(String key, bool checked) async {
    if (isShoppingChecked(key) == checked) return;
    final values = {...data.shoppingChecked};
    if (checked) {
      values[key] = true;
    } else {
      values.remove(key);
    }
    data = data.copyWith(shoppingChecked: values);
    await _persist();
    unawaited(
      AppSounds.instance.play(checked ? UiSound.toggleOn : UiSound.toggleOff),
    );
  }

  // ── Water & wellbeing ────────────────────────────────────────────────
  Future<void> _waterQueue = Future<void>.value();

  /// Keep an undo/retry from racing another hydration write. Other state
  /// changes remain intact if a failed write needs its own delta rolled back.
  Future<T> _waterMutation<T>(Future<T> Function() action) {
    final result = _waterQueue.then((_) => action());
    _waterQueue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<void> addWater(int ml) async {
    await addWaterWithUndo(ml);
  }

  /// Returns the exact entry that a short-lived snackbar may undo. An old or
  /// equal-valued entry never removes a different log, even after a restart.
  Future<WaterEntry?> addWaterWithUndo(int ml) {
    if (ml <= 0) return Future.value();
    return _waterMutation(() async {
      final wk = todayKey();
      final before = data.waterFor(wk);
      final entry = WaterEntry(dateKey: wk, ml: ml);
      final reachedGoal = before + ml >= targets.waterMl;
      final alreadyClaimed = data.waterGoalClaimedDays.contains(wk);
      final award = reachedGoal && before < targets.waterMl && !alreadyClaimed
          ? xpRules['water_goal']!.xp
          : 0;
      data = data.copyWith(
        water: [...data.water, entry],
        xp: data.xp + award,
        waterGoalClaimedDays: {
          ...data.waterGoalClaimedDays,
          if (reachedGoal) wk,
        },
      );
      try {
        await _persist();
      } catch (_) {
        data = data.copyWith(
          water: [
            for (final water in data.water)
              if (!identical(water, entry)) water,
          ],
          xp: data.xp - award,
          waterGoalClaimedDays: {
            for (final day in data.waterGoalClaimedDays)
              if (day != wk || alreadyClaimed) day,
          },
        );
        notifyListeners();
        rethrow;
      }
      return entry;
    });
  }

  /// Undo only this original log; repeated undo is harmless. Goal XP stays
  /// earned, with its daily claim persisted so undo/re-add cannot farm it.
  Future<bool> undoWater(WaterEntry entry) => _waterMutation(() async {
    final index = data.water.indexWhere((water) => identical(water, entry));
    if (index < 0) return false;
    final alreadyClaimed = data.waterGoalClaimedDays.contains(entry.dateKey);
    // Legacy saved data had no claim field. A completed goal is treated as
    // already rewarded before its original entry is removed.
    final wasAtGoal = data.waterFor(entry.dateKey) >= targets.waterMl;
    final water = [...data.water]..removeAt(index);
    data = data.copyWith(
      water: water,
      waterGoalClaimedDays: {
        ...data.waterGoalClaimedDays,
        if (wasAtGoal) entry.dateKey,
      },
    );
    try {
      await _persist();
    } catch (_) {
      final restored = [...data.water]
        ..insert(min(index, data.water.length), entry);
      data = data.copyWith(
        water: restored,
        waterGoalClaimedDays: {
          for (final day in data.waterGoalClaimedDays)
            if (day != entry.dateKey || alreadyClaimed) day,
        },
      );
      notifyListeners();
      rethrow;
    }
    unawaited(AppSounds.instance.play(UiSound.undo));
    return true;
  });

  Future<void> logWellbeing(WellbeingEntry w) async {
    final alreadyLogged = data.wellbeing.any((e) => e.dateKey == w.dateKey);
    final list = [
      for (final e in data.wellbeing)
        if (e.dateKey != w.dateKey) e,
      w,
    ];
    final xp =
        data.xp + (alreadyLogged ? 0 : (xpRules['wellbeing_logged']?.xp ?? 0));
    data = data.copyWith(wellbeing: list, xp: xp);
    await _persist();
  }

  Future<void> markLessonRead(int index1Based) async {
    if (data.lessonsRead >= index1Based) return;
    data = data.copyWith(
      lessonsRead: index1Based,
      xp: data.xp + (xpRules['lesson_done']?.xp ?? 0),
    );
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.success));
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

  /// Gentle progression starts at 12 hours and increases only after a
  /// symptom-free completed fast, never exceeding the selected schedule.
  double get nextFastHours {
    final goal = currentSchedule().fastHours;
    if (data.history.isEmpty) return goal < 12 ? goal : 12;
    final previous = data.history.last;
    return FastingProgression.nextLength(
      current: previous.targetHours,
      goal: goal,
      completed: previous.completed,
      hadSymptoms: previous.hadSymptoms,
    );
  }

  Future<void> startFast({double? targetHoursOverride}) async {
    final current = activeSession;
    if (current != null && current.status != SessionStatus.stopped) return;
    if (current != null) data = data.copyWith(clearSession: true);
    final sched = currentSchedule();
    var target = targetHoursOverride ?? sched.fastHours;
    if (!target.isFinite || target <= 0) target = sched.fastHours;
    // Safety cap: flagged users never start a fast longer than 14h, even if
    // a longer preset was saved before screening.
    final maxHours = data.profile.screening.maxSafeFastHours();
    if (target > maxHours) target = maxHours;
    if (target <= 0) return;
    final s = FastingSession(
      id: 'fast-${DateTime.now().millisecondsSinceEpoch}',
      scheduleId: sched.id,
      targetHours: target,
      startedAtUtc: DateTime.now().toUtc(),
    );
    data = data.copyWith(sessions: s);
    _startTicker();
    await _syncFastNotifications();
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.fastingStart));
  }

  Future<void> pauseFast() async {
    final s = activeSession;
    if (s == null || s.status != SessionStatus.running) return;
    final nowUtc = DateTime.now().toUtc();
    s.elapsedAt(nowUtc);
    s.status = SessionStatus.paused;
    s.pausedAtUtc = nowUtc;
    await _syncFastNotifications();
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.toggleOff));
  }

  Future<void> resumeFast() async {
    final s = activeSession;
    if (s == null || s.status != SessionStatus.paused) return;
    final p = s.pausedAtUtc;
    if (p != null) {
      final paused = DateTime.now().toUtc().difference(p);
      if (paused > Duration.zero) s.pausedTotal += paused;
    }
    s.pausedAtUtc = null;
    s.status = SessionStatus.running;
    await _syncFastNotifications();
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.toggleOn));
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
    // This is an explicit user correction, so re-anchor the anti-rollback
    // floor and use the same pause-aware calculation as the live timer.
    s.lastElapsed = Duration.zero;
    s.lastElapsed = s.elapsedAt(nowUtc);
    await _syncFastNotifications();
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.success));
  }

  Future<void> stopFast({
    CheckIn? checkIn,
    bool endedEarly = false,
    String? endReasonFa,
  }) async {
    final s = activeSession;
    if (s == null) return;
    final stoppedAt = DateTime.now().toUtc();
    final elapsed = s.elapsedAt(stoppedAt);
    if (s.status == SessionStatus.paused && s.pausedAtUtc != null) {
      final paused = stoppedAt.difference(s.pausedAtUtc!);
      if (paused > Duration.zero) s.pausedTotal += paused;
      s.pausedAtUtc = null;
    }
    s.status = SessionStatus.stopped;
    s.stoppedAtUtc = stoppedAt;
    s.lastElapsed = elapsed;
    s.endedEarly = endedEarly;
    s.endReasonFa = endReasonFa;
    s.checkIn = checkIn;
    final actual = elapsed.inMinutes / 60.0;
    final completed = actual >= s.targetHours - 0.05 && !endedEarly;
    final hist = [
      ...data.history,
      FastHistory(
        sessionId: s.id,
        dateKey: JalaliDate.fromDateTime(s.startedAtUtc.toLocal()).key,
        targetHours: s.targetHours,
        actualHours: actual,
        completed: completed,
        hadSymptoms: checkIn?.concerning ?? false,
      ),
    ];
    var xp = data.xp;
    if (completed) xp += xpRules['fast_completed']!.xp;
    data = data.copyWith(history: hist, clearSession: true, xp: xp);
    _stopTicker();
    await Notifier.instance.cancelFastGoal();
    await Notifier.instance.cancelWindowClose();
    await _persist();
    unawaited(
      AppSounds.instance.play(
        completed ? UiSound.fastingComplete : UiSound.dismiss,
      ),
    );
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
    subscription.dispose();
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
    final fastDone = data.history.any((h) => h.dateKey == wk && h.completed);
    final wellbeing = data.wellbeing.any((w) => w.dateKey == wk);
    return dailyMissions(
      hasLoggedMeal: hasMeal,
      waterGoalMet: water,
      fastCompletedOnPlan: fastDone,
      wellbeingLogged: wellbeing,
      diverseFoods: diverse,
    );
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
      daysLogged: daysLogged,
      fastsCompleted: fasts,
      vegServings: veg,
    );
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

  /// Freeze tokens currently earned: from completed fasts or consistently
  /// logged weeks, whichever path earns more (spec §7).
  int get _freezeTokens => freezeTokensEarned(
    completedFastCount,
    activeLoggedWeeks(data.meals.map((m) => m.dateKey)),
  );

  /// Consecutive days (up to 7) with at least one logged meal. Single missed
  /// days are bridged by freeze tokens earned from completed fasts (spec §7).
  int get logsStreak7 => streakWithFreeze(
    done: (key) => data.meals.any((m) => m.dateKey == key),
    today: JalaliDate.today(),
    tokens: _freezeTokens,
    maxLookback: 7,
  ).$1;

  int get completedFastCount =>
      data.history.where((history) => history.completed).length;

  double get fastCompletionRate {
    if (data.history.isEmpty) return 0;
    return completedFastCount / data.history.length;
  }

  /// Consecutive completed fasts by Jalali start date, ending today. Missed
  /// days are bridged by freeze tokens (1 per 7 completed fasts or logged
  /// weeks, cap 3).
  int get currentFastStreak => streakWithFreeze(
    done: (key) => data.history.any(
      (history) => history.completed && history.dateKey == key,
    ),
    today: JalaliDate.today(),
    tokens: _freezeTokens,
    maxLookback: 730,
  ).$1;

  /// Freeze tokens still unused by gaps in the current fast streak.
  int get availableFreezes {
    final used = streakWithFreeze(
      done: (key) => data.history.any(
        (history) => history.completed && history.dateKey == key,
      ),
      today: JalaliDate.today(),
      tokens: _freezeTokens,
      maxLookback: 730,
    ).$2.length;
    return _freezeTokens - used;
  }

  int get bestFastStreak {
    final days =
        data.history
            .where((history) => history.completed)
            .map((history) => JalaliDate.fromKey(history.dateKey).epochDay)
            .toSet()
            .toList()
          ..sort();
    var best = 0;
    var run = 0;
    int? previous;
    for (final day in days) {
      run = previous != null && day == previous + 1 ? run + 1 : 1;
      if (run > best) best = run;
      previous = day;
    }
    return best;
  }

  static int gamificationStage(int xp) {
    // imported late to avoid top-level name clash
    return (xp ~/ 150).clamp(0, 5);
  }

  // ── Local data erase ────────────────────────────────────────────────
  Future<void> eraseEverything() async {
    final shouldRestartTicker =
        data.sessions != null && data.sessions!.status != SessionStatus.stopped;
    _stopTicker();
    try {
      await _store.eraseAll();
    } catch (_) {
      if (shouldRestartTicker) _startTicker();
      rethrow;
    }
    await Notifier.instance.cancelFastGoal();
    await Notifier.instance.cancelWindowClose();
    await Notifier.instance.cancelRamadan();
    await Notifier.instance.cancelHydration();
    data = AppData.initial();
    AppSounds.instance.configure(enabled: data.soundEnabled);
    AppMusic.instance.configure(
      enabled: data.musicEnabled,
      trackId: data.musicTrackId,
      volume: data.musicVolume,
    );
    _foods = await Store.loadFoods();
    await _syncWidget();
    notifyListeners();
  }

  Future<void> setDarkMode(bool v) async {
    data = data.copyWith(darkMode: v);
    await _persist();
  }

  Future<void> _soundPreferenceQueue = Future<void>.value();

  Future<void> setSoundEnabled(bool enabled) {
    final operation = _soundPreferenceQueue.then((_) async {
      if (data.soundEnabled == enabled) return;
      final previous = data.soundEnabled;
      data = data.copyWith(soundEnabled: enabled);
      AppSounds.instance.configure(enabled: enabled);
      try {
        await _persist();
      } catch (_) {
        data = data.copyWith(soundEnabled: previous);
        AppSounds.instance.configure(enabled: previous);
        notifyListeners();
        rethrow;
      }
    });
    _soundPreferenceQueue = operation.then<void>((_) {}, onError: (_) {});
    return operation;
  }

  /// Select from the shipped collection only. Sound/music preference writes
  /// are serialized; a failed save rolls back its fields, preserving logs.
  Future<void> setMusic({bool? enabled, String? trackId, double? volume}) {
    final operation = _soundPreferenceQueue.then((_) async {
      if (volume != null && !volume.isFinite) return;
      var selected = trackId ?? data.musicTrackId;
      if (trackId != null || enabled == true && selected == null) {
        final tracks = await MusicTrack.catalog();
        if (trackId != null && !tracks.any((track) => track.id == trackId)) {
          return;
        }
        selected ??= tracks.firstOrNull?.id;
        if (enabled == true && selected == null) return;
      }
      final previousEnabled = data.musicEnabled;
      final previousTrack = data.musicTrackId;
      final previousVolume = data.musicVolume;
      final nextEnabled = enabled ?? previousEnabled;
      final nextVolume = (volume ?? previousVolume).clamp(
        0.0,
        AppMusic.maxVolume,
      );
      if (nextEnabled == previousEnabled &&
          selected == previousTrack &&
          nextVolume == previousVolume) {
        if (enabled == true) {
          AppMusic.instance.configure(
            enabled: true,
            trackId: selected,
            volume: nextVolume,
            force: true,
          );
        }
        return;
      }
      data = data.copyWith(
        musicEnabled: nextEnabled,
        musicTrackId: selected,
        musicVolume: nextVolume,
      );
      if (!nextEnabled) {
        AppMusic.instance.configure(
          enabled: false,
          trackId: selected,
          volume: nextVolume,
        );
      }
      try {
        await _persist();
        AppMusic.instance.configure(
          enabled: nextEnabled,
          trackId: selected,
          volume: nextVolume,
        );
      } catch (_) {
        data = data.copyWith(
          musicEnabled: previousEnabled,
          musicTrackId: previousTrack,
          clearMusicTrack: previousTrack == null,
          musicVolume: previousVolume,
        );
        AppMusic.instance.configure(
          enabled: previousEnabled,
          trackId: previousTrack,
          volume: previousVolume,
        );
        notifyListeners();
        rethrow;
      }
    });
    _soundPreferenceQueue = operation.then<void>((_) {}, onError: (_) {});
    return operation;
  }

  /// Activate an unlocked cosmetic reward; unknown or locked ids are ignored
  /// so a stale UI can never persist an invalid selection.
  Future<void> setTimerTheme(String id) async {
    if (data.activeTimerThemeId == id) return;
    final r = rewardById(id);
    if (r == null ||
        r.kind != RewardKind.timerTheme ||
        !r.unlocked(
          totalXp: data.xp,
          fastsCompleted: completedFastCount,
          lessonsRead: data.lessonsRead,
        )) {
      return;
    }
    data = data.copyWith(activeTimerThemeId: id);
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.favorite));
  }

  Future<void> setGardenTheme(String id) async {
    if (data.activeGardenThemeId == id) return;
    final r = rewardById(id);
    if (r == null ||
        r.kind != RewardKind.gardenTheme ||
        !r.unlocked(
          totalXp: data.xp,
          fastsCompleted: completedFastCount,
          lessonsRead: data.lessonsRead,
        )) {
      return;
    }
    data = data.copyWith(activeGardenThemeId: id);
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.favorite));
  }

  Future<void> setPersianDigits(bool v) async {
    data = data.copyWith(persianDigits: v);
    await _persist();
  }

  // ── Misc helpers ────────────────────────────────────────────────────
  String newUid(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_rand.nextInt(1 << 20)}';

  Food? foodById(String id) {
    // Identity-keyed lazy map: rebuilt only when the food list is replaced
    // (boot, reset, user-food edits) instead of scanning per diary row.
    if (!identical(_foodByIdOwner, _foods)) {
      _foodByIdOwner = _foods;
      _foodByIdMap = {for (final f in _foods) f.id: f};
    }
    return _foodByIdMap[id];
  }
}
