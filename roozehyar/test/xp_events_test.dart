// XP events that were defined but never awarded (spec §7): variety (3+
// distinct food groups in a day) and comeback (first log after a missed day).
// Both must be unfarmable — awarded once by construction.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/state/app_state.dart';

Meal _meal(String uid, String dateKey, String foodId) => Meal(
      uid: uid,
      dateKey: dateKey,
      type: MealType.lunch,
      items: [
        MealItem(
          uid: 'i-$uid',
          foodId: foodId,
          nameFa: foodId,
          grams: 100,
          nutrients: const Nutrients(kcal: 100, protein: 5, fat: 5, carbs: 5),
          confidence: Confidence.high,
        ),
      ],
      loggedAtUtc: DateTime.now().toUtc(),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('rz_xp'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<AppState> freshState() async {
    Store.dirOverride = tmp;
    return AppState.boot();
  }

  group('variety XP', () {
    test('awards once when the day reaches 3 distinct groups', () async {
      final s = await freshState();
      final k = todayKey();
      // Three groups: bread, stew, dairy.
      await s.logMeal(_meal('m1', k, 'nan-sangak'));
      final xpAfterFirst = s.data.xp;
      await s.logMeal(_meal('m2', k, 'ghormeh-sabzi'));
      final xpAfterSecond = s.data.xp;
      await s.logMeal(_meal('m3', k, 'mast'));
      final xpAfterThird = s.data.xp;

      // Only meal_logged (8) for the first two, +8 variety on the third.
      expect(xpAfterSecond - xpAfterFirst, 8);
      expect(xpAfterThird - xpAfterSecond, 8 + 8);
    });

    test('a fourth group does not re-award', () async {
      final s = await freshState();
      final k = todayKey();
      await s.logMeal(_meal('m1', k, 'nan-sangak'));
      await s.logMeal(_meal('m2', k, 'ghormeh-sabzi'));
      await s.logMeal(_meal('m3', k, 'mast'));
      final before = s.data.xp;
      await s.logMeal(_meal('m4', k, 'gardu'));
      expect(s.data.xp - before, 8, reason: 'only meal_logged again');
    });

    test('per-day: the next day can earn variety again', () async {
      final s = await freshState();
      final yesterday = JalaliDate.today().addDays(-1).key;
      // Seed yesterday as already diverse without XP (simulated past day).
      s.data = s.data.copyWith(
        meals: [
          _meal('y1', yesterday, 'nan-sangak'),
          _meal('y2', yesterday, 'ghormeh-sabzi'),
          _meal('y3', yesterday, 'mast'),
        ],
      );
      final before = s.data.xp;
      // Today: one food from a group already eaten yesterday — no variety.
      await s.logMeal(_meal('t1', todayKey(), 'nan-sangak'));
      expect(s.data.xp - before, 8, reason: 'variety is per-day');
    });
  });

  group('comeback XP', () {
    test('first-ever log is not a comeback', () async {
      final s = await freshState();
      await s.logMeal(_meal('m1', todayKey(), 'chelo'));
      expect(s.data.xp, 8);
    });

    test('returning after a fully missed day awards comeback once', () async {
      final s = await freshState();
      final threeDaysAgo = JalaliDate.today().addDays(-3).key;
      s.data = s.data.copyWith(meals: [_meal('old', threeDaysAgo, 'chelo')]);
      final before = s.data.xp;
      await s.logMeal(_meal('m1', todayKey(), 'chelo'));
      expect(s.data.xp - before, 8 + 10);
      // Same-day repeat must not re-award the comeback.
      final afterFirst = s.data.xp;
      await s.logMeal(_meal('m2', todayKey(), 'mast'));
      expect(s.data.xp - afterFirst, 8);
    });

    test('consecutive-day logging earns no comeback', () async {
      final s = await freshState();
      final yesterday = JalaliDate.today().addDays(-1).key;
      s.data = s.data.copyWith(meals: [_meal('y', yesterday, 'chelo')]);
      final before = s.data.xp;
      await s.logMeal(_meal('m1', todayKey(), 'chelo'));
      expect(s.data.xp - before, 8);
    });
  });
}
