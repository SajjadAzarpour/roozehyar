// AppState-level behavior tests: session lifecycle safety cap, meal logging
// XP, water, stopFast clears the persisted session.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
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
        screening: const ScreeningAnswers(flags: {HealthFlag.type1Diabetes}));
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
    await s.logMeal(Meal(
      uid: 'm',
      dateKey: todayKey(),
      type: MealType.lunch,
      items: [
        MealItem(
          uid: 'i',
          foodId: 'ghormeh-sabzi',
          nameFa: 'قورمه‌سبزی',
          grams: 250,
          nutrients: const Nutrients(kcal: 295, protein: 18.8, fat: 13.8, carbs: 27.5, fiber: 4.5),
          confidence: Confidence.estimated,
        ),
      ],
      loggedAtUtc: DateTime.now().toUtc(),
    ));
    expect(s.data.xp, greaterThanOrEqualTo(xpRules['meal_logged']!.xp));
    expect(s.todayTotals.kcal, closeTo(295, 0.1));
    expect(s.data.mealsFor(todayKey()).length, 1);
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
}
