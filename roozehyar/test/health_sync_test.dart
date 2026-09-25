import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:roozehyar/domain/health/health_sync.dart';

void main() {
  test('groups steps by day and fills missing dates', () {
    final days = HealthSync.summarizeDailySteps(
      startDate: DateTime(2026, 1, 10),
      endDate: DateTime(2026, 1, 12),
      points: [
        _steps(DateTime(2026, 1, 10, 8), 1000),
        _steps(DateTime(2026, 1, 10, 18), 500.5),
        _steps(DateTime(2026, 1, 12, 9), 2000),
        _steps(DateTime(2026, 1, 9, 23), 900),
      ],
    );

    expect(days.map((day) => day.steps), [1501, 0, 2000]);
    expect(days[0].date, DateTime(2026, 1, 10));
    expect(days[2].date, DateTime(2026, 1, 12));
  });

  test('returns no days for an invalid interval', () {
    expect(
      HealthSync.summarizeDailySteps(
        startDate: DateTime(2026, 1, 12),
        endDate: DateTime(2026, 1, 10),
        points: const [],
      ),
      isEmpty,
    );
  });

  test('summarizes activity metrics alongside steps', () {
    final days = HealthSync.summarizeDailyMetrics(
      startDate: DateTime(2026, 1, 10),
      endDate: DateTime(2026, 1, 10),
      points: [
        _point(DateTime(2026, 1, 10, 8), 1200),
        _point(
          DateTime(2026, 1, 10, 9),
          850,
          type: HealthDataType.DISTANCE_WALKING_RUNNING,
          unit: HealthDataUnit.METER,
        ),
        _point(
          DateTime(2026, 1, 10, 10),
          64,
          type: HealthDataType.ACTIVE_ENERGY_BURNED,
          unit: HealthDataUnit.KILOCALORIE,
        ),
        _point(
          DateTime(2026, 1, 10, 11),
          22,
          type: HealthDataType.EXERCISE_TIME,
          unit: HealthDataUnit.MINUTE,
        ),
      ],
    );

    expect(days.single.steps, 1200);
    expect(days.single.distanceMeters, 850);
    expect(days.single.activeKcal, 64);
    expect(days.single.exerciseMinutes, 22);
  });
}

HealthDataPoint _steps(DateTime from, num value) {
  return _point(from, value);
}

HealthDataPoint _point(
  DateTime from,
  num value, {
  HealthDataType type = HealthDataType.STEPS,
  HealthDataUnit unit = HealthDataUnit.COUNT,
}) {
  return HealthDataPoint(
    uuid: from.toIso8601String(),
    value: NumericHealthValue(numericValue: value),
    type: type,
    unit: unit,
    dateFrom: from,
    dateTo: from.add(const Duration(minutes: 5)),
    sourcePlatform: HealthPlatformType.googleHealthConnect,
    sourceDeviceId: 'test-device',
    sourceId: 'test-source',
    sourceName: 'Test',
  );
}
