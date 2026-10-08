/// Read-only, date-aware summaries of the user's actual local records.
library;

import '../../core/jalali/jalali.dart';
import '../../data/growth_data.dart';
import '../../data/models.dart';
import '../fasting/fasting.dart';
import '../food/food.dart';
import '../health/health_sync.dart';

class ProfileDateRange {
  const ProfileDateRange({required this.endKey, this.startKey});
  factory ProfileDateRange.recent(JalaliDate today, int days) =>
      ProfileDateRange(
        startKey: today.addDays(1 - days).key,
        endKey: today.key,
      );
  final String? startKey;
  final String endKey;
  static final _keyPattern = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');

  bool contains(String key) {
    if (!_keyPattern.hasMatch(key)) {
      return false;
    }
    try {
      final date = JalaliDate.fromKey(key);
      if (date.month < 1 ||
          date.month > 12 ||
          date.day < 1 ||
          date.day > JalaliDate.daysInMonth(date.year, date.month)) {
        return false;
      }
      return key.compareTo(endKey) <= 0 &&
          (startKey == null || key.compareTo(startKey!) >= 0);
    } catch (_) {
      return false;
    }
  }
}

class ProfileSeriesPoint {
  const ProfileSeriesPoint(this.dateKey, this.value);
  final String dateKey;
  final double value;
}

class ProfileFoodFrequency {
  const ProfileFoodFrequency(this.foodId, this.nameFa, this.meals, this.grams);
  final String foodId;
  final String nameFa;
  final int meals;
  final double grams;
}

class ProfileTimelineEntry {
  const ProfileTimelineEntry({
    required this.id,
    required this.kind,
    required this.dateKey,
    required this.titleFa,
    required this.detailFa,
    this.occurredAtUtc,
  });
  final String id;
  final String kind;
  final String dateKey;
  final String titleFa;
  final String detailFa;

  /// Null means only the recorded day is known. Never invent a legacy time.
  final DateTime? occurredAtUtc;
}

class ProfileDayActivity {
  const ProfileDayActivity({
    required this.dateKey,
    required this.meals,
    required this.fasts,
    required this.waterMl,
    this.weight,
    this.measurement,
    this.wellbeing,
    this.activity,
    this.growthEvents = const [],
  });
  final String dateKey;
  final List<Meal> meals;
  final List<FastHistory> fasts;
  final int waterMl;
  final WeightEntry? weight;
  final BodyMeasurement? measurement;
  final WellbeingEntry? wellbeing;
  final HealthDailySteps? activity;
  final List<GrowthEvent> growthEvents;
  List<GrowthEvent> get visibleGrowthEvents => growthEvents
      .where(
        (event) => switch (event.kind) {
          'meal' => meals.isEmpty,
          'fast' => fasts.isEmpty,
          'water' => waterMl == 0,
          'weight' => weight == null,
          'measurement' => measurement == null,
          'wellbeing' => wellbeing == null,
          _ => true,
        },
      )
      .toList();
  int get categories => [
    meals.isNotEmpty,
    fasts.isNotEmpty,
    waterMl > 0,
    weight != null,
    measurement != null,
    wellbeing != null,
    activity != null &&
        (activity!.steps > 0 ||
            activity!.distanceMeters > 0 ||
            activity!.exerciseMinutes > 0 ||
            activity!.activeKcal > 0),
    visibleGrowthEvents.isNotEmpty,
  ].where((value) => value).length;
}

class ProfileStatistics {
  ProfileStatistics(
    AppData data,
    this.range, {
    GrowthData? growth,
    HealthSyncResult? health,
  }) : _data = data {
    final seenMeals = <String>{};
    meals = data.meals
        .where(
          (meal) =>
              range.contains(meal.dateKey) &&
              meal.items.isNotEmpty &&
              meal.items.every((item) => _validNutrition(item.nutrients)) &&
              _validNutrition(meal.total) &&
              seenMeals.add(meal.uid),
        )
        .toList();
    for (final meal in meals) {
      nutritionByDay.update(
        meal.dateKey,
        (value) => value + meal.total,
        ifAbsent: () => meal.total,
      );
    }
    // Invalid values are unknown data, not zero-calorie days. A whole meal (or
    // overflowing day total) is omitted from nutrition summaries without
    // modifying any stored record.
    nutritionByDay.removeWhere((_, total) => !_validNutrition(total));
    final seenFasts = <String>{};
    fasts = data.history
        .where(
          (fast) =>
              range.contains(fast.dateKey) && seenFasts.add(fast.sessionId),
        )
        .toList();
    for (final water in data.water.where((e) => range.contains(e.dateKey))) {
      if (water.ml <= 0) continue;
      waterByDay.update(
        water.dateKey,
        (value) => value + water.ml,
        ifAbsent: () => water.ml,
      );
    }
    weights = _latestPerDay(
      data.weights,
      (e) => e.dateKey,
    ).where((e) => e.kg.isFinite && e.kg > 0).toList();
    measurements = _latestPerDay(data.measurements, (e) => e.dateKey);
    wellbeing = _latestPerDay(data.wellbeing, (e) => e.dateKey);
    growthEvents = (growth?.events ?? const <GrowthEvent>[])
        .where((e) => range.contains(e.dateKey))
        .toList();
    healthDays =
        (health?.authorized == true
                ? health!.dailySteps
                : const <HealthDailySteps>[])
            .where((e) => range.contains(JalaliDate.fromDateTime(e.date).key))
            .toList();
  }

  final AppData _data;
  final ProfileDateRange range;
  late final List<Meal> meals;
  late final List<FastHistory> fasts;
  late final List<WeightEntry> weights;
  late final List<BodyMeasurement> measurements;
  late final List<WellbeingEntry> wellbeing;
  late final List<GrowthEvent> growthEvents;
  late final List<HealthDailySteps> healthDays;
  final nutritionByDay = <String, Nutrients>{};
  final waterByDay = <String, int>{};

  static bool _validNutrition(Nutrients nutrients) => [
    nutrients.kcal,
    nutrients.protein,
    nutrients.fat,
    nutrients.carbs,
    nutrients.fiber,
    nutrients.saturatedFat,
    nutrients.sugar,
    nutrients.sodium,
  ].every((value) => value.isFinite && value >= 0);

  List<T> _latestPerDay<T>(Iterable<T> entries, String Function(T) key) {
    final byDay = <String, T>{};
    for (final entry in entries) {
      if (range.contains(key(entry))) byDay[key(entry)] = entry;
    }
    final dates = byDay.keys.toList()..sort();
    return [for (final date in dates) byDay[date]!];
  }

  int get nutritionDays => nutritionByDay.length;
  int get waterDays => waterByDay.length;
  int get completedFasts => fasts.where((e) => e.completed).length;
  double? get fastCompletionRate =>
      fasts.isEmpty ? null : completedFasts / fasts.length;
  double get totalFastHours => fasts.fold(0, (sum, e) => sum + _hours(e));
  double get completedFastHours =>
      fasts.where((e) => e.completed).fold(0, (sum, e) => sum + _hours(e));
  double? get averageFastHours =>
      fasts.isEmpty ? null : totalFastHours / fasts.length;
  double _hours(FastHistory e) =>
      e.actualHours.isFinite && e.actualHours > 0 ? e.actualHours : 0;

  double? nutritionAverage(double Function(Nutrients) value) {
    if (nutritionDays == 0) return null;
    var mean = 0.0;
    var count = 0;
    for (final day in nutritionByDay.values) {
      // A running mean avoids overflowing a sum of individually finite days.
      mean += (value(day) - mean) / ++count;
    }
    return mean;
  }

  double? get averageKcal => nutritionAverage((n) => n.kcal);
  double? get averageWaterMl => waterDays == 0
      ? null
      : waterByDay.values.fold<int>(0, (sum, e) => sum + e) / waterDays;
  double? wellbeingAverage(int Function(WellbeingEntry) value) {
    final valid = wellbeing.map(value).where((e) => e >= 1 && e <= 5).toList();
    return valid.isEmpty
        ? null
        : valid.fold<int>(0, (sum, e) => sum + e) / valid.length;
  }

  double? get weightChange =>
      weights.length < 2 ? null : weights.last.kg - weights.first.kg;

  List<ProfileSeriesPoint> nutritionSeries(double Function(Nutrients) value) {
    final dates = nutritionByDay.keys.toList()..sort();
    return [
      for (final date in dates)
        ProfileSeriesPoint(date, value(nutritionByDay[date]!)),
    ];
  }

  List<ProfileSeriesPoint> get waterSeries {
    final dates = waterByDay.keys.toList()..sort();
    return [
      for (final date in dates)
        ProfileSeriesPoint(date, waterByDay[date]!.toDouble()),
    ];
  }

  List<ProfileSeriesPoint> get weightSeries => [
    for (final e in weights) ProfileSeriesPoint(e.dateKey, e.kg),
  ];
  List<ProfileSeriesPoint> measurementSeries(
    double? Function(BodyMeasurement) value,
  ) => [
    for (final e in measurements)
      if (value(e) != null && value(e)!.isFinite && value(e)! > 0)
        ProfileSeriesPoint(e.dateKey, value(e)!),
  ];
  List<ProfileSeriesPoint> wellbeingSeries(
    int Function(WellbeingEntry) value,
  ) => [
    for (final e in wellbeing)
      if (value(e) >= 1 && value(e) <= 5)
        ProfileSeriesPoint(e.dateKey, value(e).toDouble()),
  ];

  List<ProfileFoodFrequency> get favoriteFoods {
    final count = <String, Set<String>>{};
    final grams = <String, double>{};
    final names = <String, String>{};
    for (final meal in meals) {
      for (final item in meal.items) {
        names[item.foodId] = item.nameFa;
        count.putIfAbsent(item.foodId, () => {}).add(meal.uid);
        grams.update(
          item.foodId,
          (v) => v + item.grams,
          ifAbsent: () => item.grams,
        );
      }
    }
    return [
      for (final id in count.keys)
        ProfileFoodFrequency(id, names[id]!, count[id]!.length, grams[id]!),
    ]..sort((a, b) {
      final frequency = b.meals.compareTo(a.meals);
      return frequency == 0 ? a.nameFa.compareTo(b.nameFa) : frequency;
    });
  }

  Set<String> get activeDateKeys => {
    ...meals.map((e) => e.dateKey),
    ...waterByDay.keys,
    ...fasts.map((e) => e.dateKey),
    ...weights.map((e) => e.dateKey),
    ...measurements.map((e) => e.dateKey),
    ...wellbeing.map((e) => e.dateKey),
    ...growthEvents.map((e) => e.dateKey),
    ...healthDays
        .where(
          (e) =>
              e.steps > 0 ||
              e.distanceMeters > 0 ||
              e.exerciseMinutes > 0 ||
              e.activeKcal > 0,
        )
        .map((e) => JalaliDate.fromDateTime(e.date).key),
  };
  String get calendarStartKey {
    if (range.startKey != null) return range.startKey!;
    final dates = activeDateKeys.toList()..sort();
    return dates.isEmpty ? range.endKey : dates.first;
  }

  int get coveredCalendarDays =>
      JalaliDate.fromKey(range.endKey).epochDay -
      JalaliDate.fromKey(calendarStartKey).epochDay +
      1;

  ProfileDayActivity day(String key) => ProfileDayActivity(
    dateKey: key,
    meals: meals.where((e) => e.dateKey == key).toList(),
    fasts: fasts.where((e) => e.dateKey == key).toList(),
    waterMl: waterByDay[key] ?? 0,
    weight: weights.where((e) => e.dateKey == key).firstOrNull,
    measurement: measurements.where((e) => e.dateKey == key).firstOrNull,
    wellbeing: wellbeing.where((e) => e.dateKey == key).firstOrNull,
    activity: healthDays
        .where((e) => JalaliDate.fromDateTime(e.date).key == key)
        .firstOrNull,
    growthEvents: growthEvents.where((e) => e.dateKey == key).toList(),
  );

  List<ProfileTimelineEntry> get timeline {
    final seenFasts = <String>{};
    final timelineFasts = _data.history.where(
      (entry) =>
          range.contains(
            entry.stoppedAtUtc == null
                ? entry.dateKey
                : JalaliDate.fromDateTime(entry.stoppedAtUtc!.toLocal()).key,
          ) &&
          seenFasts.add(entry.sessionId),
    );
    final entries = <ProfileTimelineEntry>[
      for (final e in meals)
        ProfileTimelineEntry(
          id: 'meal:${e.uid}',
          kind: 'meal',
          dateKey: e.dateKey,
          titleFa: 'ثبت ${e.type.labelFa}',
          detailFa: e.items.map((i) => i.nameFa).join('، '),
          occurredAtUtc: e.loggedAtUtc,
        ),
      for (final e in timelineFasts)
        ProfileTimelineEntry(
          id: 'fast:${e.sessionId}',
          kind: 'fast',
          dateKey: e.stoppedAtUtc == null
              ? e.dateKey
              : JalaliDate.fromDateTime(e.stoppedAtUtc!.toLocal()).key,
          titleFa: e.completed ? 'فست مطابق برنامه پایان یافت' : 'پایان فست',
          detailFa:
              '${_hours(e).toStringAsFixed(1)} ساعت ثبت‌شده؛ هدف ${e.targetHours} ساعت',
          occurredAtUtc: e.stoppedAtUtc,
        ),
      for (final date in waterByDay.keys)
        ProfileTimelineEntry(
          id: 'water:$date',
          kind: 'water',
          dateKey: date,
          titleFa: 'آب ثبت‌شده روز',
          detailFa: '${waterByDay[date]} میلی‌لیتر',
        ),
      for (final e in weights)
        ProfileTimelineEntry(
          id: 'weight:${e.dateKey}',
          kind: 'weight',
          dateKey: e.dateKey,
          titleFa: 'ثبت وزن',
          detailFa: '${e.kg} کیلوگرم',
        ),
      for (final e in measurements)
        ProfileTimelineEntry(
          id: 'measurement:${e.dateKey}',
          kind: 'measurement',
          dateKey: e.dateKey,
          titleFa: 'ثبت اندازه‌های بدن',
          detailFa: [
            if (e.waistCm != null) 'کمر ${e.waistCm}',
            if (e.hipCm != null) 'باسن ${e.hipCm}',
            if (e.neckCm != null) 'گردن ${e.neckCm}',
            if (e.armCm != null) 'بازو ${e.armCm}',
          ].join(' • '),
        ),
      for (final e in wellbeing)
        ProfileTimelineEntry(
          id: 'wellbeing:${e.dateKey}',
          kind: 'wellbeing',
          dateKey: e.dateKey,
          titleFa: 'ثبت حال و خواب',
          detailFa:
              'حال ${e.mood}/۵ • انرژی ${e.energy}/۵ • خواب ${e.sleepQuality}/۵',
        ),
    ];
    final recorded = entries.toList();
    const recordKinds = {
      'meal',
      'fast',
      'water',
      'weight',
      'measurement',
      'wellbeing',
    };
    final seenEvents = <String>{};
    for (final event in growthEvents) {
      if (!seenEvents.add(event.id)) continue;
      final receipt = recordKinds.contains(event.kind);
      if (receipt &&
          recorded.any(
            (entry) =>
                entry.kind == event.kind && entry.dateKey == event.dateKey,
          )) {
        continue;
      }
      entries.add(
        ProfileTimelineEntry(
          id: 'growth:${event.id}',
          kind: event.kind,
          dateKey: event.dateKey,
          titleFa: receipt ? 'تاریخچه امتیاز: ${event.titleFa}' : event.titleFa,
          detailFa: [
            if (event.detailFa.isNotEmpty) event.detailFa,
            if (receipt) 'رویداد ثبت‌شده در تاریخچه امتیازها',
          ].join(' • '),
          occurredAtUtc: event.occurredAtUtc,
        ),
      );
    }
    entries.sort((a, b) {
      final date = b.dateKey.compareTo(a.dateKey);
      if (date != 0) return date;
      if (a.occurredAtUtc != null && b.occurredAtUtc != null) {
        return b.occurredAtUtc!.compareTo(a.occurredAtUtc!);
      }
      if (a.occurredAtUtc != null) return -1;
      if (b.occurredAtUtc != null) return 1;
      return a.id.compareTo(b.id);
    });
    return entries;
  }

  int get lessonsRead => _data.lessonsRead;
}
