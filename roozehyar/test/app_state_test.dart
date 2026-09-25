// AppState-level behavior tests: session lifecycle safety cap, meal logging
// XP, water, stopFast clears the persisted session.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/gamification/gamification.dart';
import 'package:roozehyar/domain/safety/safety.dart';
import 'package:roozehyar/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('rz_state'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<AppState> freshState({ScreeningAnswers? screening}) async {
    Store.dirOverride = tmp;
    final s = await AppState.boot();
    if (screening != null) {
      await s.setScreening(screening);
    }
    return s;
  }

  test('startFast caps to 14h for flagged users', () async {
    final s = await freshState(
      screening: const ScreeningAnswers(flags: {HealthFlag.type1Diabetes}),
    );
    await s.setSchedule('18x6');
    await s.startFast();
    expect(s.activeSession!.targetHours, 14);
  });

  test('startFast honors full length for unflagged users', () async {
    final s = await freshState();
    await s.setSchedule('20x4');
    await s.startFast();
    expect(s.activeSession!.targetHours, 20);
  });

  test('stopFast clears the persisted session (restart-safe)', () async {
    final s = await freshState();
    await s.startFast();
    expect(s.data.sessions, isNotNull);
    await s.stopFast(endedEarly: true, endReasonFa: 'گرسنه بودم');
    expect(s.data.sessions, isNull);
    // Reload from disk the way a device restart would.
    Store.dirOverride = tmp;
    final reloaded = await AppState.boot();
    expect(reloaded.data.sessions, isNull);
    expect(reloaded.data.history.length, 1);
    expect(reloaded.data.history.single.completed, isFalse);
  });

  test('meal log grants XP and stores totals', () async {
    final s = await freshState();
    await s.logMeal(
      Meal(
        uid: 'm',
        dateKey: todayKey(),
        type: MealType.lunch,
        items: [
          MealItem(
            uid: 'i',
            foodId: 'ghormeh-sabzi',
            nameFa: 'قورمه‌سبزی',
            grams: 250,
            nutrients: const Nutrients(
              kcal: 295,
              protein: 18.8,
              fat: 13.8,
              carbs: 27.5,
              fiber: 4.5,
            ),
            confidence: Confidence.estimated,
          ),
        ],
        loggedAtUtc: DateTime.now().toUtc(),
      ),
    );
    expect(s.data.xp, greaterThanOrEqualTo(xpRules['meal_logged']!.xp));
    expect(s.todayTotals.kcal, closeTo(295, 0.1));
    expect(s.data.mealsFor(todayKey()).length, 1);
  });

  test('daily goal XP is awarded once per goal, not once per entry', () async {
    final s = await freshState();
    Meal meal(String uid, {double protein = 0, double fiber = 0}) => Meal(
      uid: uid,
      dateKey: todayKey(),
      type: MealType.lunch,
      items: [
        MealItem(
          uid: 'item-$uid',
          foodId: 'test-food',
          nameFa: 'غذای آزمایشی',
          grams: 100,
          nutrients: Nutrients(
            kcal: 100,
            protein: protein,
            fat: 1,
            carbs: 2,
            fiber: fiber,
          ),
          confidence: Confidence.high,
        ),
      ],
      loggedAtUtc: DateTime.now().toUtc(),
    );

    await s.logMeal(
      meal('a', protein: s.targets.protein, fiber: s.targets.fiber),
    );
    final afterFirst = s.xp;
    await s.logMeal(meal('b', protein: 1, fiber: 1));
    expect(s.xp - afterFirst, xpRules['meal_logged']!.xp);

    await s.addWater(s.targets.waterMl.round());
    final afterWaterGoal = s.xp;
    await s.addWater(250);
    expect(s.xp - afterWaterGoal, 0);

    final wellbeing = WellbeingEntry(
      dateKey: todayKey(),
      hunger: 2,
      energy: 3,
      mood: 3,
      sleepQuality: 3,
    );
    await s.logWellbeing(wellbeing);
    final afterWellbeing = s.xp;
    await s.logWellbeing(wellbeing);
    expect(s.xp, afterWellbeing);
  });

  test('correctFastTime shifts elapsed in the expected direction', () async {
    final s = await freshState();
    await s.startFast();
    final before = s.activeSession!.elapsedAt(DateTime.now().toUtc());
    await s.correctFastTime(deltaMinutes: 15);
    final after = s.activeSession!.elapsedAt(DateTime.now().toUtc());
    expect(after.inMinutes - before.inMinutes, greaterThanOrEqualTo(14));
    // A negative correction shrinks it (but never below zero).
    await s.correctFastTime(deltaMinutes: -10);
    final shrunk = s.activeSession!.elapsedAt(DateTime.now().toUtc());
    expect(shrunk, lessThan(after));
  });

  test('water entries accumulate for today only', () async {
    final s = await freshState();
    await s.addWater(250);
    await s.addWater(500);
    expect(s.data.waterFor(todayKey()), 750);
  });

  test('updating weight refreshes calculated targets', () async {
    final s = await freshState();
    final before = s.targets;

    await s.updateWeight(60);

    expect(s.data.profile.body.weightKg, 60);
    expect(s.targets.kcal, isNot(before.kcal));
    expect(s.targets.protein, isNot(before.protein));
  });

  test(
    'editing a meal replaces it without awarding logging XP again',
    () async {
      final s = await freshState();
      final meal = Meal(
        uid: 'editable-meal',
        dateKey: todayKey(),
        type: MealType.lunch,
        items: [
          MealItem(
            uid: 'editable-item',
            foodId: 'test-food',
            nameFa: 'غذای آزمایشی',
            grams: 100,
            nutrients: const Nutrients(kcal: 100, protein: 5, fat: 2, carbs: 4),
            confidence: Confidence.high,
          ),
        ],
        loggedAtUtc: DateTime.now().toUtc(),
      );
      await s.logMeal(meal);
      final xpAfterLog = s.xp;
      await s.updateMeal(
        Meal(
          uid: meal.uid,
          dateKey: meal.dateKey,
          type: MealType.dinner,
          items: [
            MealItem(
              uid: 'editable-item',
              foodId: 'test-food',
              nameFa: 'غذای آزمایشی',
              grams: 200,
              nutrients: const Nutrients(
                kcal: 200,
                protein: 10,
                fat: 4,
                carbs: 8,
              ),
              confidence: Confidence.high,
            ),
          ],
          loggedAtUtc: meal.loggedAtUtc,
        ),
      );
      expect(s.data.meals.single.type, MealType.dinner);
      expect(s.todayTotals.kcal, 200);
      expect(s.xp, xpAfterLog);
    },
  );

  test('custom foods upsert and shopping checks survive reload', () async {
    final s = await freshState();
    final food = UserFood(
      uid: 'user-food-1',
      nameFa: 'غذای خانگی',
      per100: const Nutrients(kcal: 120, protein: 8, fat: 4, carbs: 10),
    );
    await s.saveUserFood(food);
    await s.saveUserFood(
      UserFood(
        uid: food.uid,
        nameFa: 'غذای خانگی ویرایش‌شده',
        per100: const Nutrients(kcal: 150, protein: 9, fat: 5, carbs: 11),
      ),
    );
    await s.setShoppingChecked('1405-01-01|غذای خانگی', true);

    final reloaded = await AppState.boot();
    expect(reloaded.data.userFoods, hasLength(1));
    expect(reloaded.data.userFoods.single.nameFa, 'غذای خانگی ویرایش‌شده');
    expect(reloaded.isShoppingChecked('1405-01-01|غذای خانگی'), isTrue);
  });

  test('fast progression uses completion and symptom history', () async {
    final s = await freshState();
    await s.setSchedule('16x8');
    expect(s.nextFastHours, 12);

    s.data = s.data.copyWith(
      history: [
        const FastHistory(
          sessionId: 'fast-1',
          dateKey: '1405-01-01',
          targetHours: 12,
          actualHours: 12,
          completed: true,
        ),
      ],
    );
    expect(s.nextFastHours, 13);

    s.data = s.data.copyWith(
      history: [
        const FastHistory(
          sessionId: 'fast-2',
          dateKey: '1405-01-02',
          targetHours: 13,
          actualHours: 12,
          completed: false,
          hadSymptoms: true,
        ),
      ],
    );
    expect(s.nextFastHours, 13);
  });
}
