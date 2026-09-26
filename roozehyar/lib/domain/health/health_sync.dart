/// Optional read-only bridge to the phone's health store.
///
/// The app continues to work without Health Connect/HealthKit. No health
/// records are copied into the local diary; the service only returns recent
/// step totals for the progress surface after explicit user authorization.
library;

import 'package:health/health.dart';

class HealthDailySteps {
  const HealthDailySteps({
    required this.date,
    required this.steps,
    this.distanceMeters = 0,
    this.activeKcal = 0,
    this.exerciseMinutes = 0,
  });

  /// The local calendar date represented by this total, at local midnight.
  final DateTime date;
  final int steps;
  final double distanceMeters;
  final double activeKcal;
  final double exerciseMinutes;
}

class HealthSyncResult {
  const HealthSyncResult({
    required this.available,
    required this.authorized,
    this.steps,
    this.message,
    this.dailySteps = const [],
    this.distanceMeters,
    this.activeKcal,
    this.exerciseMinutes,
  });

  final bool available;
  final bool authorized;
  final int? steps;
  final String? message;
  final List<HealthDailySteps> dailySteps;
  final double? distanceMeters;
  final double? activeKcal;
  final double? exerciseMinutes;
}

class HealthSync {
  HealthSync({Health? health}) : _health = health ?? Health();

  final Health _health;

  static const _types = [
    HealthDataType.STEPS,
    HealthDataType.DISTANCE_WALKING_RUNNING,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.EXERCISE_TIME,
  ];
  static const _readPermissions = [
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
  ];

  /// Opens the platform's Health Connect installation flow when Android does
  /// not have the service available yet. The package safely no-ops on iOS.
  Future<void> installHealthConnect() async {
    try {
      await _health.installHealthConnect();
    } catch (_) {
      // The settings card still gives the user a retry path through
      // [readTodaySteps] if the platform store cannot be opened.
    }
  }

  Future<HealthSyncResult> readTodaySteps() => readRecentSteps(days: 1);

  /// Silent dashboard read: never triggers the authorization dialog. Returns
  /// authorized=false when permission was never granted — the Settings card
  /// remains the only place that asks for access.
  Future<HealthSyncResult> peekTodaySteps() => _readRecent(days: 1, requestAccess: false);

  /// Reads a short, in-memory history for the progress surface.
  ///
  /// Health data is never copied into the app's local store. The upper bound
  /// keeps an accidental large request from making the platform bridge slow.
  Future<HealthSyncResult> readRecentSteps({int days = 7}) =>
      _readRecent(days: days, requestAccess: true);

  Future<HealthSyncResult> _readRecent({
    required int days,
    required bool requestAccess,
  }) async {
    final dayCount = days.clamp(1, 14).toInt();
    try {
      await _health.configure();
      if (!await _health.isHealthConnectAvailable()) {
        return const HealthSyncResult(
          available: false,
          authorized: false,
          message: 'سرویس سلامت روی این دستگاه نصب یا فعال نیست.',
        );
      }
      var authorized = await _health.hasPermissions(
        _types,
        permissions: _readPermissions,
      );
      if (authorized != true && requestAccess) {
        authorized = await _health.requestAuthorization(
          _types,
          permissions: _readPermissions,
        );
      }
      if (authorized != true) {
        return const HealthSyncResult(
          available: true,
          authorized: false,
          message: 'اجازه خواندن قدم‌ها داده نشد.',
        );
      }
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final start = DateTime(today.year, today.month, today.day - dayCount + 1);
      final points = await _health.getHealthDataFromTypes(
        types: _types,
        startTime: start,
        endTime: now,
      );
      final daily = summarizeDailyMetrics(
        startDate: start,
        endDate: today,
        points: points,
      );
      final ordered = daily.reversed.toList(growable: false);
      final todayMetrics = daily.isEmpty ? null : daily.last;
      return HealthSyncResult(
        available: true,
        authorized: true,
        steps: todayMetrics?.steps ?? 0,
        dailySteps: ordered,
        distanceMeters: todayMetrics?.distanceMeters,
        activeKcal: todayMetrics?.activeKcal,
        exerciseMinutes: todayMetrics?.exerciseMinutes,
      );
    } catch (_) {
      return const HealthSyncResult(
        available: true,
        authorized: false,
        message: 'خواندن داده سلامت انجام نشد؛ می‌توانی دوباره تلاش کنی.',
      );
    }
  }

  /// Groups numeric step records by local calendar day and fills missing days
  /// with zero so the UI can always render a stable seven-day history.
  static List<HealthDailySteps> summarizeDailySteps({
    required DateTime startDate,
    required DateTime endDate,
    required Iterable<HealthDataPoint> points,
  }) {
    return summarizeDailyMetrics(
      startDate: startDate,
      endDate: endDate,
      points: points.where((point) => point.type == HealthDataType.STEPS),
    );
  }

  /// Groups supported numeric activity records into the same stable daily
  /// rows used by the steps chart.
  static List<HealthDailySteps> summarizeDailyMetrics({
    required DateTime startDate,
    required DateTime endDate,
    required Iterable<HealthDataPoint> points,
  }) {
    final start = _dateOnly(startDate);
    final end = _dateOnly(endDate);
    if (end.isBefore(start)) return const [];

    final totals = <DateTime, List<double>>{};
    for (final point in points) {
      final value = point.value;
      if (value is! NumericHealthValue || value.numericValue <= 0) continue;
      final date = _dateOnly(point.dateFrom.toLocal());
      if (date.isBefore(start) || date.isAfter(end)) continue;
      final values = totals.putIfAbsent(date, () => [0, 0, 0, 0]);
      final numeric = value.numericValue.toDouble();
      switch (point.type) {
        case HealthDataType.STEPS:
          values[0] += numeric;
        case HealthDataType.DISTANCE_WALKING_RUNNING:
          values[1] += numeric;
        case HealthDataType.ACTIVE_ENERGY_BURNED:
          values[2] += numeric;
        case HealthDataType.EXERCISE_TIME:
          values[3] += numeric;
        default:
          break;
      }
    }

    final dayCount =
        DateTime.utc(
          end.year,
          end.month,
          end.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
        1;
    return List.generate(dayCount, (index) {
      final date = DateTime(start.year, start.month, start.day + index);
      final values = totals[date] ?? const [0.0, 0.0, 0.0, 0.0];
      return HealthDailySteps(
        date: date,
        steps: values[0].round(),
        distanceMeters: values[1],
        activeKcal: values[2],
        exerciseMinutes: values[3],
      );
    });
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
