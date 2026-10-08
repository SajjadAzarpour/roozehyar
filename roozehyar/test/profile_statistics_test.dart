import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/data/growth_data.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/health/health_sync.dart';
import 'package:roozehyar/domain/profile/profile_statistics.dart';

Meal _meal(String id, JalaliDate date, double kcal, {bool empty = false}) =>
    Meal(
      uid: id,
      dateKey: date.key,
      type: MealType.lunch,
      items: empty
          ? []
          : [
              MealItem(
                uid: '$id-item',
                foodId: 'rice',
                nameFa: 'برنج',
                grams: 100,
                nutrients: Nutrients(
                  kcal: kcal,
                  protein: 10,
                  fat: 5,
                  carbs: 20,
                  fiber: 4,
                ),
                confidence: Confidence.high,
              ),
            ],
      loggedAtUtc: DateTime.utc(2026, 10, 8, 10),
    );

void main() {
  const today = JalaliDate(1405, 7, 16);
  final week = ProfileDateRange.recent(today, 7);

  test('nutrition averages distinct logged days; missing days are unknown', () {
    final meal = _meal('a', today, 400);
    final data = AppData.initial().copyWith(
      meals: [
        meal,
        meal,
        _meal('b', today, 600),
        _meal('c', today.addDays(-6), 2000),
        _meal('empty', today.addDays(-1), 0, empty: true),
        _meal('old', today.addDays(-7), 9000),
        _meal('future', today.addDays(1), 9000),
      ],
    );
    final stats = ProfileStatistics(data, week);
    expect(stats.nutritionDays, 2);
    expect(stats.meals.length, 3);
    expect(stats.averageKcal, 1500);
    expect(stats.nutritionAverage((n) => n.protein), 15);
    expect(stats.nutritionSeries((n) => n.kcal).map((e) => e.value), [
      2000,
      1000,
    ]);
    expect(stats.favoriteFoods.single.meals, 3);
    expect(stats.coveredCalendarDays, 7);
  });

  test('empty history gives unknown means rather than fabricated zeros', () {
    final stats = ProfileStatistics(AppData.initial(), week);
    expect(stats.averageKcal, isNull);
    expect(stats.averageWaterMl, isNull);
    expect(stats.averageFastHours, isNull);
    expect(stats.fastCompletionRate, isNull);
    expect(stats.wellbeingAverage((e) => e.energy), isNull);
    expect(stats.timeline, isEmpty);
  });

  test(
    'fast durations include early endings and distinguish planned completions',
    () {
      FastHistory fast(
        String id,
        double hours,
        bool done, {
        JalaliDate date = today,
      }) => FastHistory(
        sessionId: id,
        dateKey: date.key,
        targetHours: 12,
        actualHours: hours,
        completed: done,
      );
      final complete = fast('a', 12, true);
      final stats = ProfileStatistics(
        AppData.initial().copyWith(
          history: [
            complete,
            complete,
            fast('b', 4, false),
            fast('old', 10, true, date: today.addDays(-7)),
          ],
        ),
        week,
      );
      expect(stats.fasts.length, 2);
      expect(stats.totalFastHours, 16);
      expect(stats.completedFastHours, 12);
      expect(stats.averageFastHours, 8);
      expect(stats.fastCompletionRate, .5);
      expect(
        stats.timeline
            .where((e) => e.kind == 'fast')
            .every((e) => e.occurredAtUtc == null),
        isTrue,
      );
    },
  );

  test(
    'water totals use logged days; body entries are sorted and replace same day',
    () {
      final stats = ProfileStatistics(
        AppData.initial().copyWith(
          water: [
            WaterEntry(dateKey: today.key, ml: 250),
            WaterEntry(dateKey: today.key, ml: 500),
            WaterEntry(dateKey: today.addDays(-2).key, ml: 250),
          ],
          weights: [
            WeightEntry(dateKey: today.key, kg: 79),
            WeightEntry(dateKey: today.addDays(-3).key, kg: 82),
            WeightEntry(dateKey: today.key, kg: 80),
          ],
          measurements: [
            BodyMeasurement(dateKey: today.key, waistCm: 89),
            BodyMeasurement(dateKey: today.addDays(-3).key, neckCm: 35),
          ],
        ),
        week,
      );
      expect(stats.averageWaterMl, 500);
      expect(stats.weightChange, -2);
      expect(stats.weightSeries.map((e) => e.value), [82, 80]);
      expect(stats.measurementSeries((e) => e.waistCm).single.value, 89);
      expect(stats.day(today.key).waterMl, 750);
      expect(stats.day(today.key).weight!.kg, 80);
      expect(stats.day(today.addDays(-1).key).categories, 0);
    },
  );

  test(
    'timeline retains unknown legacy times and sorts real events by day/time',
    () {
      final older = today.addDays(-1);
      final growth = GrowthData(
        events: [
          GrowthEvent(
            id: 'legacy',
            kind: 'reward',
            dateKey: older.key,
            titleFa: 'قاب قدیمی',
          ),
          GrowthEvent(
            id: 'level',
            kind: 'level',
            dateKey: today.key,
            titleFa: 'سطح دوم',
            occurredAtUtc: DateTime.utc(2026, 10, 8, 12),
          ),
          GrowthEvent(
            id: 'receipt',
            kind: 'meal',
            dateKey: today.key,
            titleFa: 'ثبت غذا',
            occurredAtUtc: DateTime.utc(2026, 10, 8, 10),
          ),
          GrowthEvent(
            id: 'future',
            kind: 'level',
            dateKey: today.addDays(1).key,
            titleFa: 'آینده',
          ),
        ],
      );
      final stats = ProfileStatistics(
        AppData.initial().copyWith(
          meals: [_meal('a', today, 400)],
          weights: [WeightEntry(dateKey: today.key, kg: 80)],
        ),
        week,
        growth: growth,
      );
      expect(stats.timeline.map((e) => e.id), [
        'growth:level',
        'meal:a',
        'weight:${today.key}',
        'growth:legacy',
      ]);
      expect(stats.timeline.last.occurredAtUtc, isNull);
      expect(stats.timeline[2].occurredAtUtc, isNull);
    },
  );

  test(
    'health coverage is limited to available authorized days in selected range',
    () {
      final rows = [
        HealthDailySteps(
          date: JalaliDate.toGregorianDate(today),
          steps: 1000,
          distanceMeters: 500,
        ),
        HealthDailySteps(
          date: JalaliDate.toGregorianDate(today.addDays(-10)),
          steps: 9000,
        ),
      ];
      final authorized = HealthSyncResult(
        available: true,
        authorized: true,
        dailySteps: rows,
      );
      final stats = ProfileStatistics(
        AppData.initial(),
        week,
        health: authorized,
      );
      expect(stats.healthDays.length, 1);
      expect(stats.healthDays.single.steps, 1000);
      final denied = ProfileStatistics(
        AppData.initial(),
        week,
        health: HealthSyncResult(
          available: true,
          authorized: false,
          dailySteps: rows,
        ),
      );
      expect(denied.healthDays, isEmpty);
    },
  );

  test(
    'new fasting events retain exact end time while legacy records stay unknown',
    () {
      final stopped = JalaliDate.toGregorianDate(
        today,
      ).add(const Duration(hours: 12)).toUtc();
      final data = AppData.initial().copyWith(
        history: [
          FastHistory(
            sessionId: 'new',
            dateKey: today.addDays(-1).key,
            targetHours: 12,
            actualHours: 12,
            completed: true,
            startedAtUtc: stopped.subtract(const Duration(hours: 13)),
            stoppedAtUtc: stopped,
            pausedSeconds: 3600,
          ),
        ],
      );
      final stats = ProfileStatistics(
        data,
        ProfileDateRange(startKey: today.key, endKey: today.key),
      );
      expect(
        stats.fasts,
        isEmpty,
      ); // Summary explicitly uses the session's start date.
      expect(stats.timeline.single.dateKey, today.key);
      expect(stats.timeline.single.occurredAtUtc, stopped);
    },
  );

  test(
    'retained XP receipts keep a deleted-log day visible without inventing nutrition',
    () {
      final growth = GrowthData(
        events: [
          GrowthEvent(
            id: 'xp:meal:deleted',
            kind: 'meal',
            dateKey: today.key,
            titleFa: 'ثبت وعده غذایی',
            xp: 8,
          ),
        ],
      );
      final stats = ProfileStatistics(AppData.initial(), week, growth: growth);
      expect(stats.averageKcal, isNull);
      expect(stats.nutritionDays, 0);
      expect(stats.activeDateKeys, contains(today.key));
      expect(stats.day(today.key).categories, 1);
      expect(stats.day(today.key).visibleGrowthEvents.length, 1);
      expect(stats.timeline.single.titleFa, startsWith('تاریخچه امتیاز:'));
    },
  );

  test(
    'custom range is inclusive and excludes malformed, future and invalid dates',
    () {
      final range = ProfileDateRange(
        startKey: today.addDays(-2).key,
        endKey: today.key,
      );
      expect(range.contains(today.key), isTrue);
      expect(range.contains(today.addDays(-2).key), isTrue);
      expect(range.contains(today.addDays(-3).key), isFalse);
      expect(range.contains(today.addDays(1).key), isFalse);
      expect(range.contains('1405-13-01'), isFalse);
      expect(range.contains('1405-12-31'), isFalse);
      expect(range.contains('unknown'), isFalse);
    },
  );
}
