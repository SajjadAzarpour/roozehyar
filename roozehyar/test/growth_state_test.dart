import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/gamification/gamification.dart';
import 'package:roozehyar/domain/gamification/growth_journey.dart';
import 'package:roozehyar/domain/nutrition/nutrition_engine.dart';
import 'package:roozehyar/domain/safety/safety.dart';
import 'package:roozehyar/state/app_state.dart';

Meal _meal(
  String uid,
  String dateKey, {
  String foodId = 'nan-sangak',
  double protein = 0,
  double fiber = 0,
}) => Meal(
  uid: uid,
  dateKey: dateKey,
  type: MealType.lunch,
  loggedAtUtc: DateTime.utc(2026, 10, 8, 8),
  items: [
    MealItem(
      uid: 'item-$uid',
      foodId: foodId,
      nameFa: 'وعده نمونه',
      grams: 100,
      nutrients: Nutrients(
        kcal: 100,
        protein: protein,
        fiber: fiber,
        fat: 0,
        carbs: 0,
      ),
      confidence: Confidence.high,
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  final states = <AppState>[];

  setUp(() {
    temp = Directory.systemTemp.createTempSync('fastino_growth_state');
    Store.dirOverride = temp;
  });

  tearDown(() async {
    for (final state in states) {
      await state.subscription.flush();
      state.dispose();
    }
    states.clear();
    Store.dirOverride = null;
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Future<AppState> boot() async {
    final state = await AppState.boot();
    states.add(state);
    return state;
  }

  test(
    'legacy boot preserves data and XP without invented level-up times',
    () async {
      final day = JalaliDate.today().addDays(-2).key;
      final previousXp = GrowthJourney.xpThreshold(30) + 5;
      final legacy =
          AppData.initial()
              .copyWith(
                onboarded: true,
                xp: previousXp,
                meals: [_meal('legacy-meal', day, protein: 120, fiber: 30)],
                weights: [WeightEntry(dateKey: day, kg: 72)],
                water: [WaterEntry(dateKey: day, ml: 2800)],
                lessonsRead: 4,
                history: [
                  FastHistory(
                    sessionId: 'legacy-fast',
                    dateKey: day,
                    targetHours: 12,
                    actualHours: 12,
                    completed: true,
                  ),
                ],
              )
              .toJson()
            ..remove('growth');
      await File(
        '${temp.path}/roozehyar.data.v1.json',
      ).writeAsString(jsonEncode(legacy));

      final state = await boot();
      expect(state.xp, previousXp);
      expect(state.data.onboarded, isTrue);
      expect(state.data.meals.single.uid, 'legacy-meal');
      expect(state.data.weights.single.kg, 72);
      expect(state.data.water.single.ml, 2800);
      expect(state.data.lessonsRead, 4);
      expect(state.growth.highestLevel, 30);
      expect(state.growth.unlockedRewardIds, hasLength(30));
      expect(state.growth.events, isEmpty);
      expect(state.data.history.single.startedAtUtc, isNull);
      expect(state.data.history.single.stoppedAtUtc, isNull);
      expect(state.data.history.single.pausedSeconds, isNull);

      // Removing a migrated record and adding it again must not manufacture XP.
      await state.removeMeal('legacy-meal');
      await state.logMeal(_meal('legacy-meal', day, protein: 120, fiber: 30));
      expect(state.xp, previousXp);
      final reloaded = await boot();
      expect(reloaded.xp, previousXp);
      expect(reloaded.growth.highestLevel, 30);
      expect(
        reloaded.growth.events.where((event) => event.kind == 'level'),
        isEmpty,
      );
    },
  );

  test(
    'name, unlocked avatar and frame persist; locked selections are ignored',
    () async {
      await Store().save(
        AppData.initial().copyWith(xp: GrowthJourney.xpThreshold(30)),
      );
      final state = await boot();
      await state.setDisplayName('سارا');
      await state.selectGrowthAvatar('garden_cat');
      await state.equipGrowthReward('level_023');
      await state.selectGrowthAvatar('simurgh');
      await state.selectGrowthAvatar('unknown');
      await state.equipGrowthReward('level_107');
      expect(state.growth.selectedAvatar.id, 'garden_cat');
      expect(state.growth.equippedFrame?.id, 'level_023');

      // An activity correction does not revoke a cosmetic already earned.
      state.data = state.data.copyWith(xp: 0);
      await state.setDisplayName('سارا باغبان');
      final reloaded = await boot();
      expect(reloaded.growth.displayName, 'سارا باغبان');
      expect(reloaded.growth.highestLevel, 30);
      expect(reloaded.journeyProgress.level, 30);
      expect(reloaded.growth.selectedAvatar.id, 'garden_cat');
      expect(reloaded.growth.equippedFrame?.id, 'level_023');
    },
  );

  test(
    'same meal UID cannot duplicate logs or XP across remove and reload',
    () async {
      final state = await boot();
      final day = todayKey();
      await state.logMeal(_meal('same', day));
      final xpAfterFirst = state.xp;
      await state.logMeal(_meal('same', day));
      expect(
        state.data.meals.where((meal) => meal.uid == 'same'),
        hasLength(1),
      );
      expect(state.xp, xpAfterFirst);
      await state.removeMeal('same');
      final reloaded = await boot();
      await reloaded.logMeal(_meal('same', day));
      expect(reloaded.xp, xpAfterFirst);
      expect(reloaded.data.meals, hasLength(1));
    },
  );

  test(
    'deleting threshold meals cannot farm protein or fiber goal XP',
    () async {
      final state = await boot();
      final day = todayKey();
      await state.logMeal(_meal('goal', day, protein: 150, fiber: 30));
      final expected =
          xpRules['meal_logged']!.xp +
          xpRules['protein_goal']!.xp +
          xpRules['fibre_goal']!.xp;
      expect(state.xp, expected);
      await state.removeMeal('goal');
      await state.logMeal(_meal('goal', day, protein: 150, fiber: 30));
      expect(state.xp, expected);
      await state.removeMeal('goal');
      await state.logMeal(
        _meal('different-goal', day, protein: 150, fiber: 30),
      );
      expect(state.xp, expected + xpRules['meal_logged']!.xp);
      final reloaded = await boot();
      await reloaded.removeMeal('different-goal');
      await reloaded.logMeal(_meal('third-goal', day, protein: 150, fiber: 30));
      expect(reloaded.xp, expected + 2 * xpRules['meal_logged']!.xp);
    },
  );

  test(
    'variety threshold receipt survives deleting its qualifying food',
    () async {
      final state = await boot();
      final day = todayKey();
      await state.logMeal(_meal('bread', day));
      await state.logMeal(_meal('stew', day, foodId: 'ghormeh-sabzi'));
      await state.logMeal(_meal('dairy', day, foodId: 'mast'));
      final earned = state.xp;
      await state.removeMeal('dairy');
      await state.logMeal(_meal('new-dairy', day, foodId: 'mast'));
      expect(state.xp, earned + xpRules['meal_logged']!.xp);
    },
  );

  test(
    'six daily meal rewards cap survives deletion and next day may earn',
    () async {
      final state = await boot();
      final today = JalaliDate.today();
      for (var i = 0; i < 8; i++) {
        await state.logMeal(_meal('meal-$i', today.key));
      }
      final cap = 6 * xpRules['meal_logged']!.xp;
      expect(state.xp, cap);
      await state.removeMeal('meal-0');
      await state.logMeal(_meal('replacement', today.key));
      expect(state.xp, cap);
      final reloaded = await boot();
      await reloaded.logMeal(_meal('next-day', today.addDays(1).key));
      expect(reloaded.xp, cap + xpRules['meal_logged']!.xp);
    },
  );

  test(
    'editing central profile preserves custom targets and other settings',
    () async {
      const custom = MacroTargets(
        kcal: 1800,
        protein: 123,
        fat: 71,
        netCarbs: 151,
        fiber: 29,
        waterMl: 2750,
      );
      final profile = UserProfileData.initial().copyWith(
        mode: AppMode.custom,
        goalKcal: custom.kcal,
        macroTargets: custom,
        allergensFa: ['گردو'],
        budget: 'اقتصادی',
        scheduleId: '14x10',
        calibration: {'cup': 210},
      );
      await Store().save(AppData.initial().copyWith(profile: profile));
      final state = await boot();
      await state.updateBodyProfile(
        age: 35,
        sex: Sex.female,
        heightCm: 169,
        targetWeightKg: 67,
        activity: ActivityLevel.moderate,
      );
      await state.updateWeight(73);
      expect(state.data.profile.body.age, 35);
      expect(state.data.profile.body.sex, Sex.female);
      expect(state.data.profile.body.heightCm, 169);
      expect(state.data.profile.body.weightKg, 73);
      expect(state.data.profile.body.targetWeightKg, 67);
      expect(state.data.profile.body.activity, ActivityLevel.moderate);
      expect(state.targets.kcal, custom.kcal);
      expect(state.targets.protein, custom.protein);
      expect(state.targets.fat, custom.fat);
      expect(state.targets.netCarbs, custom.netCarbs);
      expect(state.targets.fiber, custom.fiber);
      expect(state.targets.waterMl, custom.waterMl);
      expect(state.data.profile.goalKcal, custom.kcal);
      expect(state.data.profile.allergensFa, ['گردو']);
      expect(state.data.profile.budget, 'اقتصادی');
      expect(state.data.profile.scheduleId, '14x10');
      expect(state.data.profile.calibration, {'cup': 210});
      await state.updateBodyProfile(clearTargetWeight: true);
      expect(state.data.profile.body.targetWeightKg, isNull);
      final reloaded = await boot();
      expect(reloaded.data.profile.body.weightKg, 73);
      expect(reloaded.data.profile.body.targetWeightKg, isNull);
      expect(reloaded.targets.protein, custom.protein);
    },
  );

  test(
    'new stopped fast stores exact UTC endpoints and excludes both pauses',
    () async {
      final state = await boot();
      final anchor = DateTime.now().toUtc();
      final started = anchor.subtract(const Duration(hours: 10));
      final pausedAt = anchor.subtract(const Duration(minutes: 10));
      state.data = state.data.copyWith(
        sessions: FastingSession(
          id: 'paused-history',
          scheduleId: '16x8',
          targetHours: 8,
          startedAtUtc: started,
          status: SessionStatus.paused,
          pausedTotal: const Duration(minutes: 30),
          pausedAtUtc: pausedAt,
        ),
      );
      final beforeStop = DateTime.now().toUtc();
      await state.stopFast();
      final afterStop = DateTime.now().toUtc();
      final history = state.data.history.single;
      expect(history.startedAtUtc, started);
      expect(history.stoppedAtUtc!.isUtc, isTrue);
      expect(history.stoppedAtUtc!.isBefore(beforeStop), isFalse);
      expect(history.stoppedAtUtc!.isAfter(afterStop), isFalse);
      expect(history.pausedSeconds, inInclusiveRange(2400, 2405));
      expect(history.actualHours, closeTo(9 + 20 / 60, 1 / 60));
      expect(history.scheduleId, '16x8');
      expect(history.completed, isTrue);
      expect(history.endedEarly, isFalse);
      expect(state.activeSession, isNull);
      final fastEvent = state.growth.events.singleWhere(
        (event) => event.kind == 'fast',
      );
      expect(fastEvent.occurredAtUtc, history.stoppedAtUtc);
      final reloaded = await boot();
      expect(reloaded.data.history.single.startedAtUtc, started);
      expect(reloaded.data.history.single.stoppedAtUtc, history.stoppedAtUtc);
      expect(reloaded.data.history.single.pausedSeconds, history.pausedSeconds);
    },
  );

  test(
    'early stop stores the reason and does not award completion XP',
    () async {
      final state = await boot();
      state.data = state.data.copyWith(
        sessions: FastingSession(
          id: 'early-history',
          scheduleId: '14x10',
          targetHours: 14,
          startedAtUtc: DateTime.now().toUtc().subtract(
            const Duration(hours: 4),
          ),
        ),
      );
      final priorXp = state.xp;
      await state.stopFast(endedEarly: true, endReasonFa: 'نیاز به استراحت');
      final history = state.data.history.single;
      expect(history.endedEarly, isTrue);
      expect(history.endReasonFa, 'نیاز به استراحت');
      expect(history.completed, isFalse);
      expect(history.startedAtUtc, isNotNull);
      expect(history.stoppedAtUtc, isNotNull);
      expect(state.xp, priorXp);
    },
  );

  test(
    'failed water write reverses its level unlock and retry earns once',
    () async {
      final initialXp = GrowthJourney.xpThreshold(2) - 1;
      await Store().save(AppData.initial().copyWith(xp: initialXp));
      final state = await boot();
      final dataFile = File('${temp.path}/roozehyar.data.v1.json');
      await dataFile.delete();
      final blocker = Directory(dataFile.path)..createSync();
      await expectLater(
        state.addWaterWithUndo(state.targets.waterMl.ceil()),
        throwsA(isA<FileSystemException>()),
      );
      expect(state.xp, initialXp);
      expect(state.growth.highestLevel, 1);
      expect(state.growth.isRewardUnlocked('level_002'), isFalse);
      expect(state.growth.unlockedRewardIds, isNot(contains('level_002')));
      expect(
        state.growth.xpClaimKeys,
        isNot(contains('water_goal:${todayKey()}')),
      );
      expect(
        state.growth.events.where((event) => event.kind == 'water'),
        isEmpty,
      );
      expect(
        state.growth.events.where((event) => event.kind == 'level'),
        isEmpty,
      );

      blocker.deleteSync();
      await state.addWater(state.targets.waterMl.ceil());
      expect(state.xp, initialXp + xpRules['water_goal']!.xp);
      expect(state.growth.highestLevel, 2);
      expect(state.growth.isRewardUnlocked('level_002'), isTrue);
      expect(
        state.growth.events.where((event) => event.kind == 'water'),
        hasLength(1),
      );
      expect(
        state.growth.events.where((event) => event.rewardId == 'level_002'),
        hasLength(1),
      );
      await state.addWater(250);
      final reloaded = await boot();
      expect(reloaded.xp, state.xp);
      expect(
        reloaded.growth.events.where((event) => event.kind == 'water'),
        hasLength(1),
      );
    },
  );

  test(
    'failed water receipt rollback preserves a concurrent wellbeing claim',
    () async {
      final initialXp = GrowthJourney.xpThreshold(2) - 1;
      await Store().save(AppData.initial().copyWith(xp: initialXp));
      final state = await boot();
      final dataFile = File('${temp.path}/roozehyar.data.v1.json');
      await dataFile.delete();
      final blocker = Directory(dataFile.path)..createSync();
      final failedWater = state.addWaterWithUndo(state.targets.waterMl.ceil());
      // The hydration queue enters first. Like the existing water regression
      // test, insert another action's synchronous delta while the write waits.
      await Future<void>.value();
      expect(state.data.water, isNotEmpty);
      final day = todayKey();
      final otherClaim = state.data.growth.claimXp(
        key: 'wellbeing:$day',
        kind: 'wellbeing',
        dateKey: day,
        occurredAtUtc: DateTime.now().toUtc(),
        titleFa: 'ثبت حال و خواب',
        xp: xpRules['wellbeing_logged']!.xp,
      );
      final total = state.xp + otherClaim.awardedXp;
      state.data = state.data.copyWith(
        xp: total,
        wellbeing: [
          WellbeingEntry(
            dateKey: day,
            hunger: 3,
            energy: 4,
            mood: 4,
            sleepQuality: 4,
          ),
        ],
        growth: otherClaim.data.reconcileXp(total),
      );
      await expectLater(failedWater, throwsA(isA<FileSystemException>()));
      expect(state.data.water, isEmpty);
      expect(state.xp, initialXp + xpRules['wellbeing_logged']!.xp);
      expect(
        state.growth.highestLevel,
        2,
        reason: 'the unrelated recorded habit legitimately crossed level two',
      );
      expect(state.growth.isRewardUnlocked('level_002'), isTrue);
      expect(state.growth.xpClaimKeys, contains('wellbeing:$day'));
      expect(state.growth.xpClaimKeys, isNot(contains('water_goal:$day')));
      expect(
        state.growth.events.where((event) => event.kind == 'water'),
        isEmpty,
      );
      expect(
        state.growth.events.where((event) => event.kind == 'wellbeing'),
        hasLength(1),
      );
      expect(state.data.wellbeing.single.dateKey, day);

      blocker.deleteSync();
      await state.setDisplayName('همراه باغ');
      final reloaded = await boot();
      expect(reloaded.xp, state.xp);
      expect(reloaded.growth.xpClaimKeys, contains('wellbeing:$day'));
      expect(reloaded.growth.isRewardUnlocked('level_002'), isTrue);
    },
  );

  test(
    'profile age edit preserves onboarding restriction and recalculates a safe plan',
    () async {
      final original = UserProfileData.initial().copyWith(
        mode: AppMode.keto,
        body: const BodyProfile(
          age: 30,
          sex: Sex.male,
          heightCm: 175,
          weightKg: 80,
          targetWeightKg: 60,
          activity: ActivityLevel.light,
        ),
      );
      await Store().save(AppData.initial().copyWith(profile: original));
      final state = await boot();
      expect(state.data.profile.screening.hasRisk, isFalse);
      await state.updateBodyProfile(age: 16);
      expect(state.data.profile.screening.flags, contains(HealthFlag.under18));
      expect(state.data.profile.screening.maxSafeFastHours(), 14);
      expect(state.data.profile.mode, AppMode.caloriesOnly);
      expect(
        state.data.profile.body.targetWeightKg,
        60,
        reason:
            'keep the recorded goal without using it to make a reducing plan',
      );
      final safe = computePlan(
        profile: state.data.profile.body,
        mode: AppMode.caloriesOnly,
        targetWeightKg: null,
      );
      expect(state.targets.kcal, safe.targets.kcal);
      final reloaded = await boot();
      expect(
        reloaded.data.profile.screening.flags,
        contains(HealthFlag.under18),
      );
      expect(reloaded.data.profile.mode, AppMode.caloriesOnly);
    },
  );

  test(
    'height edit adds underweight flag while preserving other screening answers',
    () async {
      final original = UserProfileData.initial().copyWith(
        mode: AppMode.keto,
        screening: const ScreeningAnswers(flags: {HealthFlag.kidneyLiver}),
      );
      await Store().save(AppData.initial().copyWith(profile: original));
      final state = await boot();
      await state.updateBodyProfile(heightCm: 220);
      expect(
        state.data.profile.screening.flags,
        containsAll([HealthFlag.kidneyLiver, HealthFlag.underweight]),
      );
      expect(state.data.profile.mode, AppMode.caloriesOnly);
      expect(state.data.profile.screening.maxSafeFastHours(), 14);
    },
  );

  test(
    'latest weight edit derives underweight restriction and safe targets',
    () async {
      await Store().save(
        AppData.initial().copyWith(
          profile: UserProfileData.initial().copyWith(mode: AppMode.keto),
        ),
      );
      final state = await boot();
      await state.updateWeight(45);
      expect(state.data.profile.body.weightKg, 45);
      expect(
        state.data.profile.screening.flags,
        contains(HealthFlag.underweight),
      );
      expect(state.data.profile.mode, AppMode.caloriesOnly);
      final safe = computePlan(
        profile: state.data.profile.body,
        mode: AppMode.caloriesOnly,
        targetWeightKg: null,
      );
      expect(state.targets.kcal, safe.targets.kcal);
      final reloaded = await boot();
      expect(reloaded.data.weights.single.kg, 45);
      expect(
        reloaded.data.profile.screening.flags,
        contains(HealthFlag.underweight),
      );
    },
  );

  test(
    'malformed optional fasting metadata does not erase the legacy data blob',
    () async {
      final day = todayKey();
      final json = AppData.initial()
          .copyWith(onboarded: true, xp: 777, meals: [_meal('keep', day)])
          .toJson();
      final history = <String, dynamic>{
        'sessionId': 'metadata-test',
        'dateKey': day,
        'targetHours': 12,
        'actualHours': 12,
        'completed': true,
        'startedAtUtc': 123,
        'stoppedAtUtc': ['invalid'],
        'pausedSeconds': '600',
        'scheduleId': 42,
        'endedEarly': 'false',
        'endReasonFa': [],
      };
      json['history'] = [history];
      await File(
        '${temp.path}/roozehyar.data.v1.json',
      ).writeAsString(jsonEncode(json));
      final state = await boot();
      expect(state.data.onboarded, isTrue);
      expect(state.xp, 777);
      expect(state.data.meals.single.uid, 'keep');
      final loaded = state.data.history.single;
      expect(loaded.sessionId, 'metadata-test');
      expect(loaded.startedAtUtc, isNull);
      expect(loaded.stoppedAtUtc, isNull);
      expect(loaded.pausedSeconds, isNull);
      expect(loaded.scheduleId, isNull);
      expect(loaded.endedEarly, isNull);
      expect(loaded.endReasonFa, isNull);
      final invalid = FastHistory.fromJson({
        ...history,
        'startedAtUtc': 'invalid-date',
        'pausedSeconds': -60,
      });
      expect(invalid.startedAtUtc, isNull);
      expect(invalid.pausedSeconds, 0);
      final utc = FastHistory.fromJson({
        ...history,
        'startedAtUtc': '2026-10-08T12:00:00+03:30',
      });
      expect(utc.startedAtUtc, DateTime.utc(2026, 10, 8, 8, 30));
    },
  );
}
