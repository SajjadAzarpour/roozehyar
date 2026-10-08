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
import '../data/growth_data.dart';
import '../data/store.dart';
import '../domain/fasting/fasting.dart';
import '../domain/food/food.dart';
import '../domain/gamification/gamification.dart';
import '../domain/gamification/growth_journey.dart';
import '../domain/gamification/rewards.dart';
import '../domain/hydration/hydration.dart';
import '../domain/health/health_sync.dart';
import '../domain/nutrition/nutrition_engine.dart';
import '../domain/ramadan/ramadan.dart';
import '../domain/safety/safety.dart';
import '../domain/subscription/subscription_access.dart';
import '../domain/library/library_catalog.dart';

class AppState extends ChangeNotifier {
  AppState._(this.data, this.subscription, {LibraryCatalog? libraryCatalog})
    : _libraryCatalog = libraryCatalog;

  final SubscriptionAccess subscription;

  static final Store _store = Store();
  static List<Food> _foods = const [];
  static List<Food> get foods => _foods;
  static List<Food>? _foodByIdOwner;
  static Map<String, Food> _foodByIdMap = const {};

  static Future<AppState> boot({
    SubscriptionAccess? subscription,
    LibraryCatalog? libraryCatalog,
  }) async {
    // Start the introductory period before onboarding or loading profile data.
    final access = subscription ?? await SubscriptionAccess.boot();
    final d = await _store.load();
    // Bundled dataset + user-created foods.
    _foods = [
      ...await Store.loadFoods(),
      for (final uf in d.userFoods) uf.asFood(),
    ];
    final state = AppState._(d, access, libraryCatalog: libraryCatalog);
    state._initializeGrowth();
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
  LibraryCatalog? _libraryCatalog;
  Future<void>? _libraryReadQueue;
  bool _libraryDisposed = false;
  int _libraryReadGeneration = 0;
  Completer<void>? _libraryResetDone;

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

  GrowthData get growth {
    final stored = data.growth;
    final inferredLevel = GrowthJourney.levelForXp(data.xp);
    if (stored.highestLevel >= inferredLevel &&
        stored.unlockedRewardIds.contains(
          GrowthJourney.rewardForLevel(inferredLevel).id,
        )) {
      return stored;
    }
    return stored.reconcileXp(data.xp);
  }

  JourneyProgress get journeyProgress =>
      GrowthJourney.progressForXp(data.xp, earnedLevel: growth.highestLevel);

  /// Seed receipts for imported activity without replaying rewards or inventing
  /// past level-up times. XP and the original records remain authoritative.
  void _initializeGrowth() {
    var value = growth;
    if (!value.xpClaimKeys.contains('migration:xp:v1')) {
      final claims = {...value.xpClaimKeys, 'migration:xp:v1'};
      final mealCounts = {...value.dailyMealXpCounts};
      final days = <String>{};
      for (final meal in data.meals) {
        if (!claims.add('meal:${meal.uid}')) continue;
        mealCounts.update(
          meal.dateKey,
          (n) => min(n + 1, 6),
          ifAbsent: () => 1,
        );
        days.add(meal.dateKey);
      }
      for (final day in days) {
        final totals = data.totalsFor(day);
        if (totals.protein >= targets.protein) claims.add('protein_goal:$day');
        if (totals.fiber >= targets.fiber) claims.add('fibre_goal:$day');
        final ids = data
            .mealsFor(day)
            .expand((m) => m.items)
            .map((i) => i.foodId.split(':').first)
            .toSet();
        if (_groupCount(ids) >= 3) claims.add('variety:$day');
        claims.add('comeback:$day');
      }
      claims.addAll(data.waterGoalClaimedDays.map((day) => 'water_goal:$day'));
      claims.addAll(
        data.wellbeing.map((entry) => 'wellbeing:${entry.dateKey}'),
      );
      claims.addAll(
        data.history
            .where((h) => h.completed)
            .map((h) => 'fast:${h.sessionId}'),
      );
      for (var index = 1; index <= data.lessonsRead; index++) {
        claims.add('lesson:$index');
      }
      value = value.copyWith(
        xpClaimKeys: claims,
        dailyMealXpCounts: mealCounts,
      );
    }
    if (!value.xpClaimKeys.contains('migration:library-xp:v1')) {
      value = value.copyWith(
        xpClaimKeys: {
          ...value.xpClaimKeys,
          'migration:library-xp:v1',
          ...data.libraryReadDates.keys.map((id) => 'article:$id'),
        },
      );
    }
    data = data.copyWith(growth: value);
  }

  int _awardGrowthXp({
    required String key,
    required String rule,
    required String kind,
    required String dateKey,
    DateTime? occurredAtUtc,
    bool dailyMealLimit = false,
  }) {
    _initializeGrowth();
    final at = occurredAtUtc ?? DateTime.now().toUtc();
    final event = xpRules[rule];
    if (event == null) return 0;
    final claim = data.growth.claimXp(
      key: key,
      kind: kind,
      dateKey: dateKey,
      occurredAtUtc: at,
      titleFa: event.kindFa,
      xp: event.xp,
      dailyMealLimit: dailyMealLimit,
    );
    final total = data.xp + claim.awardedXp;
    data = data.copyWith(
      xp: total,
      growth: claim.data.reconcileXp(
        total,
        occurredAtUtc: at,
        dateKey: JalaliDate.fromDateTime(at.toLocal()).key,
        recordEvents: claim.awarded,
      ),
    );
    return claim.awardedXp;
  }

  /// Roll back only a failed write's receipt, retaining simultaneous unrelated
  /// awards and all unlocks that were earned before the failed operation.
  void _rollbackGrowthClaim(GrowthData before, String key) {
    final level = max(before.highestLevel, GrowthJourney.levelForXp(data.xp));
    final value = data.growth;
    final priorIds = before.events.map((event) => event.id).toSet();
    final remainingEvents = value.events
        .where((event) => event.id != 'xp:$key')
        .toList();
    final newAwards = remainingEvents
        .where((event) => event.xp > 0 && !priorIds.contains(event.id))
        .toList();
    var replayXp =
        data.xp - newAwards.fold<int>(0, (sum, event) => sum + event.xp);
    var replay = before.reconcileXp(replayXp);
    for (final event in newAwards) {
      replayXp += event.xp;
      replay = replay.reconcileXp(
        replayXp,
        occurredAtUtc: event.occurredAtUtc,
        dateKey: event.occurredAtUtc == null
            ? null
            : JalaliDate.fromDateTime(event.occurredAtUtc!.toLocal()).key,
        recordEvents: true,
      );
    }
    final correctedLevels = {
      for (final event in replay.events)
        if (event.kind == 'level') event.id: event,
    };
    data = data.copyWith(
      growth: value.copyWith(
        highestLevel: level,
        activeAvatarId:
            GrowthJourney.avatarById(value.activeAvatarId).unlockLevel <= level
            ? value.activeAvatarId
            : before.activeAvatarId,
        equippedRewardIds: {
          for (final entry in value.equippedRewardIds.entries)
            if ((GrowthJourney.rewardById(entry.value)?.level ?? 111) <= level)
              entry.key: entry.value,
        },
        xpClaimKeys: {...value.xpClaimKeys}..remove(key),
        unlockedRewardIds: value.unlockedRewardIds
            .where(
              (id) =>
                  before.unlockedRewardIds.contains(id) ||
                  (GrowthJourney.rewardById(id)?.level ?? 111) <= level,
            )
            .toSet(),
        events: [
          for (final event in remainingEvents)
            if (event.kind != 'level' || priorIds.contains(event.id))
              event
            else if (correctedLevels.containsKey(event.id))
              correctedLevels[event.id]!,
        ],
      ),
    );
  }

  double get kcalLeft => targets.kcal - todayTotals.kcal;

  Future<void> _persist({
    bool hydrationMutation = false,
    bool growthMutation = false,
  }) async {
    // Do not capture unconfirmed reading/hydration in another whole-data save.
    // Reading writes use Store directly, so waiting here cannot deadlock them.
    // Hydration already waits for earlier reading/reset requests. Waiting for
    // a later reading here would create a cycle between the two queues.
    // A growth write also waits before mutating; later activity waits for its
    // completion, so the growth save must not wait for that later activity.
    while (!hydrationMutation &&
        !growthMutation &&
        (_libraryReadQueue != null ||
            _libraryResetDone != null ||
            _waterQueue != null ||
            _growthWriteDone != null)) {
      final reset = _libraryResetDone;
      if (reset != null) {
        await reset.future;
      } else {
        await (_libraryReadQueue ?? _waterQueue ?? _growthWriteDone!.future);
      }
    }
    await _store.save(data);
    if (_libraryDisposed) return;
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

  Future<void> _growthPreferenceQueue = Future<void>.value();
  // Only an active write is shared with activity/reset, never the queued
  // preference tail that may itself be waiting for activity/reset.
  Completer<void>? _growthWriteDone;

  /// Serialize identity/equipment changes so a failed save cannot roll back a
  /// later selection. Only confirmed activity can unlock a selection.
  Future<void> _growthPreferenceMutation(Future<void> Function() action) {
    final generation = _libraryReadGeneration;
    final operation = _growthPreferenceQueue.then((_) async {
      if (_libraryDisposed || generation != _libraryReadGeneration) return;
      while (_libraryReadQueue != null ||
          _libraryResetDone != null ||
          _waterQueue != null) {
        await (_libraryResetDone?.future ?? _libraryReadQueue ?? _waterQueue!);
        if (_libraryDisposed || generation != _libraryReadGeneration) return;
      }
      final writeDone = Completer<void>();
      _growthWriteDone = writeDone;
      try {
        await action();
      } finally {
        if (identical(_growthWriteDone, writeDone)) _growthWriteDone = null;
        writeDone.complete();
      }
    });
    _growthPreferenceQueue = operation.then<void>((_) {}, onError: (_) {});
    return operation;
  }

  Future<void> setDisplayName(String name) =>
      _growthPreferenceMutation(() async {
        final value = name.trim();
        if (value.runes.length > 40) {
          throw ArgumentError('نام حداکثر ۴۰ نویسه است');
        }
        final previous = growth.displayName;
        if (value == previous) return;
        data = data.copyWith(growth: growth.copyWith(displayName: value));
        try {
          await _persist(growthMutation: true);
        } catch (_) {
          data = data.copyWith(growth: growth.copyWith(displayName: previous));
          notifyListeners();
          rethrow;
        }
      });

  Future<void> selectGrowthAvatar(String id) => _growthPreferenceMutation(
    () async {
      final previous = growth.activeAvatarId;
      final selected = growth.selectAvatar(id);
      if (selected.activeAvatarId == previous) return;
      data = data.copyWith(growth: selected);
      try {
        await _persist(growthMutation: true);
      } catch (_) {
        data = data.copyWith(growth: growth.copyWith(activeAvatarId: previous));
        notifyListeners();
        rethrow;
      }
      unawaited(AppSounds.instance.play(UiSound.favorite));
    },
  );

  Future<void> equipGrowthReward(String id) =>
      _growthPreferenceMutation(() async {
        final previous = growth;
        final selected = previous.equipReward(id);
        if (identical(previous, selected)) return;
        data = data.copyWith(growth: selected);
        try {
          await _persist(growthMutation: true);
        } catch (_) {
          data = data.copyWith(
            growth: growth.copyWith(
              activeAvatarId: previous.activeAvatarId,
              equippedRewardIds: previous.equippedRewardIds,
            ),
          );
          notifyListeners();
          rethrow;
        }
        unawaited(AppSounds.instance.play(UiSound.favorite));
      });

  Future<void> updateBodyProfile({
    int? age,
    Sex? sex,
    double? heightCm,
    double? weightKg,
    double? targetWeightKg,
    bool clearTargetWeight = false,
    ActivityLevel? activity,
  }) async {
    if (age != null && (age < 13 || age > 120) ||
        heightCm != null &&
            (!heightCm.isFinite || heightCm < 100 || heightCm > 250) ||
        weightKg != null &&
            (!weightKg.isFinite || weightKg < 25 || weightKg > 400) ||
        targetWeightKg != null &&
            (!targetWeightKg.isFinite ||
                targetWeightKg < 25 ||
                targetWeightKg > 400)) {
      throw ArgumentError('مشخصات واردشده معتبر نیست');
    }
    final previous = data.profile;
    final previousWeights = data.weights;
    final old = previous.body;
    final body = BodyProfile(
      age: age ?? old.age,
      sex: sex ?? old.sex,
      heightCm: heightCm ?? old.heightCm,
      weightKg: weightKg ?? old.weightKg,
      targetWeightKg: clearTargetWeight
          ? null
          : targetWeightKg ?? old.targetWeightKg,
      activity: activity ?? old.activity,
    );
    final changedWeight = weightKg != null && weightKg != old.weightKg;
    final day = todayKey();
    final weights = changedWeight
        ? ([
            for (final entry in previousWeights)
              if (entry.dateKey != day) entry,
            WeightEntry(dateKey: day, kg: weightKg),
          ]..sort((a, b) => a.dateKey.compareTo(b.dateKey)))
        : previousWeights;
    final profile = _profileForEditedBody(previous, body);
    data = data.copyWith(profile: profile, weights: weights);
    try {
      await _persist();
    } catch (_) {
      data = data.copyWith(profile: previous, weights: previousWeights);
      notifyListeners();
      rethrow;
    }
    unawaited(_syncHydrationNotifications());
  }

  UserProfileData _profileForEditedBody(
    UserProfileData previous,
    BodyProfile body,
  ) {
    // Keep the automatic age/BMI checks from onboarding when editing the body,
    // while retaining the user's other screening answers.
    final screening = ScreeningAnswers(
      flags: {
        ...previous.screening.flags,
        if (body.age < 18) HealthFlag.under18,
        if (isUnderweight(body)) HealthFlag.underweight,
      },
    );
    final mode = screening.allowsMode(previous.mode)
        ? previous.mode
        : AppMode.caloriesOnly;
    var profile = previous.copyWith(
      body: body,
      screening: screening,
      mode: mode,
    );
    if (mode != AppMode.custom) {
      final plan = computePlan(
        profile: body,
        mode: mode,
        targetWeightKg: screening.hasRisk ? null : body.targetWeightKg,
      );
      profile = profile.copyWith(
        goalKcal: plan.targets.kcal,
        macroTargets: plan.targets,
      );
    }
    return profile;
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
    data = data.copyWith(
      profile: _profileForEditedBody(data.profile, updatedBody),
    );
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
    if (data.meals.any((m) => m.uid == meal.uid)) return;
    final before = data.totalsFor(meal.dateKey);
    final meals = [...data.meals, meal];
    _awardGrowthXp(
      key: 'meal:${meal.uid}',
      rule: 'meal_logged',
      kind: 'meal',
      dateKey: meal.dateKey,
      occurredAtUtc: meal.loggedAtUtc,
      dailyMealLimit: true,
    );
    final after = before + meal.total;
    // Goal rewards are earned when the day crosses the threshold, once per
    // day. Repeated meal entries after the threshold must not farm XP.
    if (before.protein < targets.protein && after.protein >= targets.protein) {
      _awardGrowthXp(
        key: 'protein_goal:${meal.dateKey}',
        rule: 'protein_goal',
        kind: 'nutrition',
        dateKey: meal.dateKey,
      );
    }
    if (before.fiber < targets.fiber && after.fiber >= targets.fiber) {
      _awardGrowthXp(
        key: 'fibre_goal:${meal.dateKey}',
        rule: 'fibre_goal',
        kind: 'nutrition',
        dateKey: meal.dateKey,
      );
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
      _awardGrowthXp(
        key: 'variety:${meal.dateKey}',
        rule: 'variety',
        kind: 'nutrition',
        dateKey: meal.dateKey,
      );
    }
    // Comeback reward: first log after at least one fully missed day. The
    // first-log-of-the-day guard keeps it to once per return.
    final gapDays = _gapDaysToPreviousLog(meal.dateKey);
    if (gapDays != null &&
        gapDays >= 2 &&
        data.mealsFor(meal.dateKey).isEmpty) {
      _awardGrowthXp(
        key: 'comeback:${meal.dateKey}',
        rule: 'comeback',
        kind: 'habit',
        dateKey: meal.dateKey,
      );
    }
    data = data.copyWith(meals: meals);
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
  Future<void>? _waterQueue;

  /// Keep an undo/retry from racing another hydration write. Other state
  /// changes remain intact if a failed write needs its own delta rolled back.
  Future<T> _waterMutation<T>(Future<T> Function() action) {
    // Capture only earlier requests so reading and hydration cannot include
    // each other's unconfirmed changes or wait on a later request in a cycle.
    final previous = _waterQueue;
    final earlierReading = _libraryReadQueue;
    final earlierReset = _libraryResetDone?.future;
    final earlierGrowth = _growthWriteDone?.future;
    Future<T> run() async {
      if (earlierGrowth != null) await earlierGrowth;
      if (earlierReading != null) await earlierReading;
      if (earlierReset != null) await earlierReset;
      return action();
    }

    final result = previous == null
        ? Future<T>.sync(run)
        : previous.then((_) => run());
    final tail = result.then<void>((_) {}, onError: (_) {});
    _waterQueue = tail;
    unawaited(
      tail.then((_) {
        if (identical(_waterQueue, tail)) _waterQueue = null;
      }),
    );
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
      final previousGrowth = growth;
      final award = reachedGoal && before < targets.waterMl && !alreadyClaimed
          ? _awardGrowthXp(
              key: 'water_goal:$wk',
              rule: 'water_goal',
              kind: 'water',
              dateKey: wk,
            )
          : 0;
      data = data.copyWith(
        water: [...data.water, entry],
        waterGoalClaimedDays: {
          ...data.waterGoalClaimedDays,
          if (reachedGoal) wk,
        },
      );
      try {
        await _persist(hydrationMutation: true);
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
        if (award > 0) _rollbackGrowthClaim(previousGrowth, 'water_goal:$wk');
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
      await _persist(hydrationMutation: true);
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
    if (!alreadyLogged) {
      _awardGrowthXp(
        key: 'wellbeing:${w.dateKey}',
        rule: 'wellbeing_logged',
        kind: 'wellbeing',
        dateKey: w.dateKey,
      );
    }
    data = data.copyWith(wellbeing: list);
    await _persist();
  }

  Future<void> markLessonRead(int index1Based) async {
    if (data.lessonsRead >= index1Based) return;
    _awardGrowthXp(
      key: 'lesson:$index1Based',
      rule: 'lesson_done',
      kind: 'learning',
      dateKey: todayKey(),
    );
    data = data.copyWith(lessonsRead: index1Based);
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.success));
  }

  int get libraryReadCount => data.libraryReadDates.length;
  int get totalLearningRead => data.lessonsRead + libraryReadCount;
  bool get hasLibraryReadingToday =>
      data.libraryReadDates.values.contains(todayKey());
  bool hasReadLibraryArticle(String id) =>
      data.libraryReadDates.containsKey(id);
  bool hasReadLibraryArticleToday(String id) =>
      data.libraryReadDates[id] == todayKey();

  Future<void> flushLibraryReading() =>
      _libraryReadQueue ?? Future<void>.value();

  /// Track each article independently. Re-reading on another day can complete
  /// that day's mission, but only the first reading earns experience points.
  Future<bool> markLibraryArticleRead(String id) {
    if (_libraryDisposed || _libraryResetDone != null) {
      return Future<bool>.value(false);
    }
    final generation = _libraryReadGeneration;
    final earlierHydration = _waterQueue;
    final earlierGrowth = _growthWriteDone?.future;
    final previous = _libraryReadQueue;
    final operation = previous == null
        ? Future<bool>.sync(
            () => _recordLibraryReading(
              id,
              generation,
              earlierHydration,
              earlierGrowth,
            ),
          )
        : previous.then(
            (_) => _recordLibraryReading(
              id,
              generation,
              earlierHydration,
              earlierGrowth,
            ),
          );
    final tail = operation.then<void>((_) {}, onError: (_) {});
    _libraryReadQueue = tail;
    unawaited(
      tail.then((_) {
        if (identical(_libraryReadQueue, tail)) _libraryReadQueue = null;
      }),
    );
    return operation;
  }

  Future<bool> _recordLibraryReading(
    String id,
    int generation,
    Future<void>? earlierHydration,
    Future<void>? earlierGrowth,
  ) async {
    if (_libraryDisposed || generation != _libraryReadGeneration) return false;
    if (earlierGrowth != null) await earlierGrowth;
    if (earlierHydration != null) await earlierHydration;
    if (_libraryDisposed || generation != _libraryReadGeneration) return false;
    final catalog = _libraryCatalog ??= await LibraryCatalog.load();
    if (_libraryDisposed ||
        generation != _libraryReadGeneration ||
        catalog.byId(id) == null) {
      return false;
    }
    final day = todayKey();
    final previousDay = data.libraryReadDates[id];
    if (previousDay == day) return false;
    final previousGrowth = growth;
    final awardedXp = previousDay == null
        ? _awardGrowthXp(
            key: 'article:$id',
            rule: 'article_read',
            kind: 'learning',
            dateKey: day,
          )
        : 0;
    data = data.copyWith(
      libraryReadDates: Map.unmodifiable({...data.libraryReadDates, id: day}),
    );
    try {
      await _store.save(data);
    } catch (_) {
      final dates = {...data.libraryReadDates};
      if (previousDay == null) {
        dates.remove(id);
      } else {
        dates[id] = previousDay;
      }
      data = data.copyWith(
        libraryReadDates: Map.unmodifiable(dates),
        xp: data.xp - awardedXp,
      );
      if (awardedXp > 0) _rollbackGrowthClaim(previousGrowth, 'article:$id');
      if (!_libraryDisposed) notifyListeners();
      rethrow;
    }
    if (generation != _libraryReadGeneration) return false;
    if (!_libraryDisposed) {
      unawaited(_syncWidget());
      notifyListeners();
      unawaited(AppSounds.instance.play(UiSound.success));
    }
    return true;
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
        startedAtUtc: s.startedAtUtc,
        stoppedAtUtc: stoppedAt,
        pausedSeconds: s.pausedTotal.inSeconds,
        scheduleId: s.scheduleId,
        endedEarly: endedEarly,
        endReasonFa: endReasonFa,
      ),
    ];
    if (completed) {
      _awardGrowthXp(
        key: 'fast:${s.id}',
        rule: 'fast_completed',
        kind: 'fast',
        dateKey: JalaliDate.fromDateTime(stoppedAt.toLocal()).key,
        occurredAtUtc: stoppedAt,
      );
    }
    data = data.copyWith(history: hist, clearSession: true);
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
    _libraryDisposed = true;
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
      libraryArticleReadToday: hasLibraryReadingToday,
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
    final pendingReset = _libraryResetDone;
    if (pendingReset != null) {
      await pendingReset.future;
      return;
    }
    final reset = Completer<void>();
    final earlierHydration = _waterQueue;
    final earlierGrowth = _growthWriteDone?.future;
    _libraryResetDone = reset;
    _libraryReadGeneration++;
    try {
      // Invalidate queued requests and finish any in-flight write before erase.
      await flushLibraryReading();
      if (earlierHydration != null) await earlierHydration;
      if (earlierGrowth != null) await earlierGrowth;
      await _eraseLocalData();
    } finally {
      _libraryResetDone = null;
      reset.complete();
    }
  }

  Future<void> _eraseLocalData() async {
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
    // Unlocks depend on confirmed XP and learning progress.
    while (_libraryReadQueue != null ||
        _libraryResetDone != null ||
        _waterQueue != null) {
      await (_libraryResetDone?.future ?? _libraryReadQueue ?? _waterQueue!);
    }
    if (_libraryDisposed) return;
    if (data.activeTimerThemeId == id) return;
    final r = rewardById(id);
    if (r == null ||
        r.kind != RewardKind.timerTheme ||
        !r.unlocked(
          totalXp: data.xp,
          fastsCompleted: completedFastCount,
          lessonsRead: totalLearningRead,
        )) {
      return;
    }
    data = data.copyWith(activeTimerThemeId: id);
    await _persist();
    unawaited(AppSounds.instance.play(UiSound.favorite));
  }

  Future<void> setGardenTheme(String id) async {
    while (_libraryReadQueue != null ||
        _libraryResetDone != null ||
        _waterQueue != null) {
      await (_libraryResetDone?.future ?? _libraryReadQueue ?? _waterQueue!);
    }
    if (_libraryDisposed) return;
    if (data.activeGardenThemeId == id) return;
    final r = rewardById(id);
    if (r == null ||
        r.kind != RewardKind.gardenTheme ||
        !r.unlocked(
          totalXp: data.xp,
          fastsCompleted: completedFastCount,
          lessonsRead: totalLearningRead,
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
