import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/core/format.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/health/health_sync.dart';
import 'package:roozehyar/domain/profile/profile_statistics.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/profile_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

Meal _meal(String id, JalaliDate date, double kcal, {double protein = 10}) =>
    Meal(
      uid: id,
      dateKey: date.key,
      type: MealType.lunch,
      loggedAtUtc: DateTime.now().toUtc(),
      items: [
        MealItem(
          uid: '$id-item',
          foodId: 'rice',
          nameFa: 'برنج',
          grams: 100,
          nutrients: Nutrients(kcal: kcal, protein: protein, fat: 5, carbs: 20),
          confidence: Confidence.high,
        ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('date keys with extra components are not accepted as valid dates', () {
    const range = ProfileDateRange(
      startKey: '1405-07-14',
      endKey: '1405-07-16',
    );
    expect(range.contains('1405-07-15-01'), isFalse);
    expect(range.contains('1405-07-015'), isFalse);
    expect(range.contains('1405-7-15'), isFalse);
    expect(range.contains('1405-07-15'), isTrue);
  });

  test('overflow numeric JSON does not poison nutrition means or series', () {
    final numeric = (jsonDecode('1e309') as num).toDouble();
    expect(numeric.isFinite, isFalse);
    final today = JalaliDate.today();
    final data = AppData.initial().copyWith(
      meals: [
        Meal(
          uid: 'bad',
          dateKey: today.key,
          type: MealType.lunch,
          loggedAtUtc: DateTime.now().toUtc(),
          items: [
            MealItem(
              uid: 'item',
              foodId: 'rice',
              nameFa: 'برنج',
              grams: 100,
              nutrients: Nutrients(
                kcal: numeric,
                protein: 10,
                fat: 5,
                carbs: 20,
              ),
              confidence: Confidence.high,
            ),
          ],
        ),
      ],
    );
    final statistics = ProfileStatistics(
      data,
      ProfileDateRange.recent(today, 7),
    );
    expect(
      statistics.averageKcal == null || statistics.averageKcal!.isFinite,
      isTrue,
    );
    expect(statistics.averageKcal, isNull);
    expect(statistics.nutritionDays, 0);
    expect(data.meals.length, 1);
    expect(
      statistics
          .nutritionSeries((n) => n.kcal)
          .every((point) => point.value.isFinite),
      isTrue,
    );
  });

  test(
    'invalid nutrition stays unknown and does not dilute valid day means',
    () {
      final today = JalaliDate.today();
      final statistics = ProfileStatistics(
        AppData.initial().copyWith(
          meals: [
            _meal('valid', today, 800),
            _meal('invalid', today.addDays(-1), double.nan),
            _meal('negative', today.addDays(-2), 400, protein: -1),
          ],
        ),
        ProfileDateRange.recent(today, 7),
      );
      expect(statistics.meals.map((meal) => meal.uid), ['valid']);
      expect(statistics.nutritionDays, 1);
      expect(statistics.averageKcal, 800);
      expect(statistics.nutritionAverage((n) => n.protein), 10);
      expect(statistics.day(today.addDays(-1).key).categories, 0);
      expect(statistics.favoriteFoods.single.meals, 1);
    },
  );

  test('overflowing day totals are excluded without creating a zero day', () {
    final today = JalaliDate.today();
    final statistics = ProfileStatistics(
      AppData.initial().copyWith(
        meals: [
          _meal('large-a', today, 1e308),
          _meal('large-b', today, 1e308),
          _meal('valid', today.addDays(-1), 1000),
        ],
      ),
      ProfileDateRange.recent(today, 7),
    );
    expect(statistics.nutritionDays, 1);
    expect(statistics.averageKcal, 1000);
    expect(statistics.nutritionSeries((n) => n.kcal).single.value, 1000);
    expect(statistics.activeDateKeys, contains(today.key));
    expect(statistics.day(today.key).meals.length, 2);
  });

  test('averaging large finite days avoids overflowing the daily sum', () {
    final today = JalaliDate.today();
    final statistics = ProfileStatistics(
      AppData.initial().copyWith(
        meals: [
          _meal('large-a', today, 1e308),
          _meal('large-b', today.addDays(-1), 1e308),
        ],
      ),
      ProfileDateRange.recent(today, 7),
    );
    expect(statistics.nutritionDays, 2);
    expect(statistics.averageKcal, 1e308);
    expect(statistics.averageKcal!.isFinite, isTrue);
  });

  Future<AppState> setup(WidgetTester tester) async {
    final directory = Directory.systemTemp.createTempSync(
      'fastino_recheck_statistics',
    );
    Store.dirOverride = directory;
    final state = (await tester.runAsync(AppState.boot))!;
    addTearDown(() async {
      state.dispose();
      Store.dirOverride = null;
      await directory.delete(recursive: true);
    });
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    return state;
  }

  Future<void> showCalendar(WidgetTester tester, AppState state) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppScope(state: state, child: const ProfileScreen()),
        builder: (context, child) =>
            Directionality(textDirection: TextDirection.rtl, child: child!),
      ),
    );
    await tester.pumpAndSettle();
    final todayKey = ValueKey('profile-calendar-${JalaliDate.today().key}');
    await tester.scrollUntilVisible(
      find.byKey(todayKey),
      450,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('profile-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
      maxScrolls: 50,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(todayKey));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'calendar day details show activity when only active energy is available',
    (tester) async {
      final state = await setup(tester);
      final today = JalaliDate.today();
      state.healthPeek = HealthSyncResult(
        available: true,
        authorized: true,
        dailySteps: [
          HealthDailySteps(
            date: JalaliDate.toGregorianDate(today),
            steps: 0,
            activeKcal: 150,
          ),
        ],
      );
      final statistics = ProfileStatistics(
        state.data,
        ProfileDateRange.recent(today, 7),
        health: state.healthPeek,
      );
      expect(statistics.day(today.key).categories, 1);
      await showCalendar(tester, state);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.textContaining(Fmt.num('150')),
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('calendar day details tolerate non-finite legacy fasting hours', (
    tester,
  ) async {
    final state = await setup(tester);
    state.data = state.data.copyWith(
      history: [
        FastHistory(
          sessionId: 'legacy',
          dateKey: JalaliDate.today().key,
          targetHours: 12,
          actualHours: double.infinity,
          completed: false,
        ),
      ],
    );
    await showCalendar(tester, state);
    expect(tester.takeException(), isNull);
  });
}
