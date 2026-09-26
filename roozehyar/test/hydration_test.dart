// Hydration reminder planner (spec §5.10): waking-hours grid normally, only
// the maghrib→fajr window in Ramadan, never past times, capped slot count.
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/domain/hydration/hydration.dart';

void main() {
  final day0 = DateTime(2026, 9, 25);

  group('waking-hours mode', () {
    test('fills today and tomorrow inside the default window', () {
      final now = day0.add(const Duration(hours: 10));
      final slots = planHydrationReminders(now: now, intervalMin: 120);
      expect(slots, isNotEmpty);
      expect(slots.first.atLocal, day0.add(const Duration(hours: 12)));
      for (final s in slots) {
        expect(s.atLocal.isAfter(now), isTrue);
        final minuteOfDay = s.atLocal.hour * 60 + s.atLocal.minute;
        expect(minuteOfDay, greaterThanOrEqualTo(8 * 60));
        // Last fire must land strictly before the 22:00 window end.
        expect(minuteOfDay, lessThan(22 * 60));
      }
    });

    test('never schedules in the past', () {
      final now = day0.add(const Duration(hours: 23));
      final slots = planHydrationReminders(now: now, intervalMin: 120);
      expect(slots, isNotEmpty);
      expect(slots.first.atLocal.day, day0.day + 1);
      expect(slots.first.atLocal.hour, 10);
    });

    test('slots extend several days ahead (survives missed app openings)',
        () {
      final now = day0.add(const Duration(hours: 23));
      final slots = planHydrationReminders(now: now, intervalMin: 180);
      expect(slots, isNotEmpty);
      final last = slots.last.atLocal;
      final spanDays = DateTime(last.year, last.month, last.day)
          .difference(DateTime(day0.year, day0.month, day0.day))
          .inDays;
      expect(spanDays, greaterThanOrEqualTo(4),
          reason: '6-day horizon should outlive a couple of closed days');
    });

    test('overnight waking window is supported', () {
      final now = day0.add(const Duration(hours: 21));
      final slots = planHydrationReminders(
        now: now,
        intervalMin: 180,
        wakeMinuteOfDay: 20 * 60,
        sleepMinuteOfDay: 4 * 60,
      );
      expect(slots.first.atLocal, day0.add(const Duration(hours: 23)));
      for (final s in slots) {
        final minuteOfDay = s.atLocal.hour * 60 + s.atLocal.minute;
        // Fire only inside the 20:00→04:00 waking window, never midday.
        expect(minuteOfDay >= 20 * 60 || minuteOfDay < 4 * 60, isTrue,
            reason: 'slot at ${s.atLocal}');
      }
    });
  });

  group('ramadan mode', () {
    test('only fires between maghrib and fajr', () {
      final maghrib = day0.add(const Duration(hours: 18));
      final fajr = day1Fajr();
      final slots = planHydrationReminders(
        now: day0.add(const Duration(hours: 12)),
        intervalMin: 120,
        ramadanActive: true,
        windows: [(start: maghrib, end: fajr)],
      );
      expect(slots, isNotEmpty);
      for (final s in slots) {
        expect(s.atLocal.isAfter(maghrib), isTrue,
            reason: 'no reminder while fasting');
        expect(s.atLocal.isBefore(fajr), isTrue,
            reason: 'no reminder after fajr');
      }
      expect(slots.first.atLocal, maghrib.add(const Duration(hours: 2)));
      final hours = slots.map((s) => s.atLocal.hour).toList();
      expect(hours, everyElement(isNot(12)), reason: 'no midday nudges');
    });

    test('no slots when no windows provided', () {
      final slots = planHydrationReminders(
        now: day0,
        intervalMin: 120,
        ramadanActive: true,
      );
      expect(slots, isEmpty);
    });
  });

  test('skipSlotsBefore keeps only the after-goal slots (dry-fast opt-out)',
      () {
    final slots = planHydrationReminders(
      now: day0,
      intervalMin: 120,
    );
    final goal = day0.add(const Duration(hours: 16));
    final kept = skipSlotsBefore(slots, goal);
    expect(kept.length, lessThan(slots.length));
    expect(kept.length, slots.where((s) => s.atLocal.isAfter(goal)).length);
    expect(kept.every((s) => s.atLocal.isAfter(goal)), isTrue);
  });

  test('slot cap and id/body rotation', () {
    final slots = planHydrationReminders(
      now: day0,
      intervalMin: 30,
      wakeMinuteOfDay: 0,
      sleepMinuteOfDay: 23 * 60,
    );
    expect(slots.length, lessThanOrEqualTo(maxHydrationSlots));
    expect(slots.first.id, hydrationBaseId);
    expect(
      slots.map((s) => s.id).toList(),
      equals([
        for (var i = 0; i < slots.length; i++) hydrationBaseId + i,
      ]),
    );
    expect(hydrationBodiesFa, isNotEmpty);
  });

  test('settings round-trip through JSON', () {
    final d = AppData.initial().copyWith(
      hydrationEnabled: true,
      hydrationIntervalMin: 90,
      hydrationSkipFast: true,
    );
    final back = AppData.fromJson(d.toJson());
    expect(back.hydrationEnabled, isTrue);
    expect(back.hydrationIntervalMin, 90);
    expect(back.hydrationSkipFast, isTrue);
    // Lenient defaults for files written before the feature existed.
    final legacy = AppData.fromJson({'profile': d.profile.toJson()});
    expect(legacy.hydrationEnabled, isFalse);
    expect(legacy.hydrationIntervalMin, 120);
    expect(legacy.hydrationSkipFast, isFalse);
  });
}

DateTime day1Fajr() => DateTime(2026, 9, 26, 5, 0);
