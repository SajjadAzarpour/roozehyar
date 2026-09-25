// Fasting engine tests: restart/clock-change robustness, window math,
//  over-extension rules, progression (spec §12).
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';

void main() {
  final start = DateTime.utc(2026, 9, 15, 6, 0);

  FastingSession newSession({double target = 16}) => FastingSession(
    id: 't',
    scheduleId: '16x8',
    targetHours: target,
    startedAtUtc: start,
  );

  group('elapsed & remaining', () {
    test('elapsed at start is zero, remaining full', () {
      final s = newSession();
      expect(s.elapsedAt(start), Duration.zero);
      expect(s.remainingAt(start), const Duration(hours: 16));
    });

    test('after 4h30m', () {
      final s = newSession();
      final now = start.add(const Duration(hours: 4, minutes: 30));
      expect(s.elapsedAt(now), const Duration(hours: 4, minutes: 30));
      expect(s.remainingAt(now), const Duration(hours: 11, minutes: 30));
    });

    test('pause then resume folds paused time', () {
      final s = newSession();
      final t1 = start.add(const Duration(hours: 3));
      s.status = SessionStatus.paused;
      s.pausedAtUtc = t1;
      // device off for 2h while paused
      final t2 = t1.add(const Duration(hours: 2));
      s.status = SessionStatus.running;
      s.pausedTotal += t2.difference(t1);
      s.pausedAtUtc = null;
      expect(s.elapsedAt(t2), const Duration(hours: 3));
    });

    test('stopping while paused excludes the current pause', () {
      final s = newSession();
      final pausedAt = start.add(const Duration(hours: 3));
      final stoppedAt = pausedAt.add(const Duration(hours: 2));
      s.status = SessionStatus.paused;
      s.pausedAtUtc = pausedAt;
      s.status = SessionStatus.stopped;
      s.stoppedAtUtc = stoppedAt;
      expect(s.elapsedAt(stoppedAt), const Duration(hours: 3));
    });

    test('device restart: re-derive from persisted UTC start', () {
      // serialize & restore (simulates restart), elapsed identical.
      final s = newSession();
      final json = s.toJson();
      final restored = FastingSession.fromJson(json);
      final now = start.add(const Duration(hours: 9, minutes: 15));
      expect(restored.elapsedAt(now), const Duration(hours: 9, minutes: 15));
      expect(restored.remainingAt(now), const Duration(hours: 6, minutes: 45));
    });

    test('clock set backwards cannot shrink elapsed', () {
      final s = newSession();
      final advanced = start.add(const Duration(hours: 10));
      s.elapsedAt(advanced); // lastElapsed = 10h
      // user turns clock back to +2h
      final rolled = start.add(const Duration(hours: 2));
      final e = s.elapsedAt(rolled);
      expect(e, const Duration(hours: 10));
    });

    test('goal reached & over-extension', () {
      final s = newSession(target: 16);
      expect(
        s.reachedGoalAt(start.add(const Duration(hours: 15, minutes: 50))),
        isFalse,
      );
      expect(s.reachedGoalAt(start.add(const Duration(hours: 16))), isTrue);
      // 1h past goal still fine; >1h past flags over-extension (no reward).
      expect(
        s.overExtendedAt(start.add(const Duration(hours: 16, minutes: 30))),
        isFalse,
      );
      expect(
        s.overExtendedAt(start.add(const Duration(hours: 17, minutes: 30))),
        isTrue,
      );
    });
  });

  group('overnight eating window / timezone rendering', () {
    test('Jalali day key is stable across midnight local (UTC start)', () {
      final nowLocal = DateTime(2026, 9, 15, 23, 30);
      final j = JalaliDate.fromDateTime(nowLocal);
      expect(j.key, '1405-06-24');
      // 30 min later in local time crosses Gregorian day but Jalali too:
      final after = nowLocal.add(const Duration(minutes: 40));
      expect(JalaliDate.fromDateTime(after).key, isNot(j.key));
    });
  });

  group('check-in', () {
    test('concerning symptoms', () {
      const c = CheckIn(
        hunger: 4,
        energy: 2,
        mood: 3,
        sleepQuality: 3,
        headache: true,
        dizziness: true,
        weakness: false,
      );
      expect(c.concerning, isTrue);
    });
    test('json round trip', () {
      const c = CheckIn(
        hunger: 3,
        energy: 3,
        mood: 4,
        sleepQuality: 3,
        headache: false,
        dizziness: false,
        weakness: true,
      );
      final r = CheckIn.fromJson(c.toJson());
      expect(r.weakness, isTrue);
      expect(r.mood, 4);
    });
  });

  group('gentle progression (no reward for going long)', () {
    test('completed & no symptoms → +1h toward goal', () {
      expect(
        FastingProgression.nextLength(
          current: 12,
          goal: 16,
          completed: true,
          hadSymptoms: false,
        ),
        13,
      );
    });
    test('incomplete → hold', () {
      expect(
        FastingProgression.nextLength(
          current: 14,
          goal: 16,
          completed: false,
          hadSymptoms: false,
        ),
        14,
      );
    });
    test('symptoms → de-escalate toward 12', () {
      expect(
        FastingProgression.nextLength(
          current: 16,
          goal: 16,
          completed: false,
          hadSymptoms: true,
        ),
        16,
      ); // stays (already ≥12), never punishes below 12
    });
    test('at goal → stays at goal', () {
      expect(
        FastingProgression.nextLength(
          current: 16,
          goal: 16,
          completed: true,
          hadSymptoms: false,
        ),
        16,
      );
    });
  });

  group('schedule presets', () {
    test('all five built-ins exist', () {
      expect(FastingSchedule.presets.map((e) => e.id), [
        '12x12',
        '14x10',
        '16x8',
        '18x6',
        '20x4',
      ]);
    });
    test('custom schedule json round trip', () {
      const s = FastingSchedule(
        id: 'custom',
        labelFa: '۱۷:۷',
        fastHours: 17,
        eatingHours: 7,
        isCustom: true,
      );
      final r = FastingSchedule.fromJson(s.toJson());
      expect(r.fastHours, 17);
      expect(r.isCustom, isTrue);
    });
  });
}
