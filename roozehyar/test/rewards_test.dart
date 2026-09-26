// Reward unlocks and streak freeze (spec §7): cosmetics unlock from
// sustainable habits only, and freeze bridges missed days without punishing.
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/domain/gamification/gamification.dart';
import 'package:roozehyar/domain/gamification/rewards.dart';

void main() {
  group('reward unlocks', () {
    test('defaults are unlocked at zero stats', () {
      final byId = {
        for (final (r, open)
            in rewardsFor(totalXp: 0, fastsCompleted: 0, lessonsRead: 0))
          r.id: open,
      };
      expect(byId['timer-saffron'], isTrue);
      expect(byId['garden-classic'], isTrue);
      expect(byId['timer-emerald'], isFalse);
      expect(byId['garden-blossom'], isFalse);
    });

    test('150 XP opens the first theme step', () {
      final byId = {
        for (final (r, open)
            in rewardsFor(totalXp: 150, fastsCompleted: 0, lessonsRead: 0))
          r.id: open,
      };
      expect(byId['timer-emerald'], isTrue);
      expect(byId['garden-ornament'], isTrue);
      expect(byId['timer-lajvard'], isFalse);
    });

    test('golden timer needs 10 completed fasts, not just XP', () {
      bool goldenOpen(int xp, int fasts) => rewardsFor(
            totalXp: xp,
            fastsCompleted: fasts,
            lessonsRead: 0,
          ).firstWhere((e) => e.$1.id == 'timer-talaee').$2;
      expect(goldenOpen(600, 9), isFalse);
      expect(goldenOpen(600, 10), isTrue);
    });

    test('night garden needs 5 lessons too', () {
      bool nightOpen(int xp, int lessons) => rewardsFor(
            totalXp: xp,
            fastsCompleted: 0,
            lessonsRead: lessons,
          ).firstWhere((e) => e.$1.id == 'garden-night').$2;
      expect(nightOpen(750, 4), isFalse);
      expect(nightOpen(750, 5), isTrue);
    });

    test('every reward has a Persian title and locked hint', () {
      for (final r in [...timerThemes, ...gardenThemes]) {
        expect(r.titleFa, isNotEmpty, reason: r.id);
        expect(r.hintFa, isNotEmpty, reason: r.id);
      }
    });

    test('activeTimerThemeColor resolves known ids only', () {
      expect(activeTimerThemeColor('timer-lajvard'), 0xFF1D4E89);
      expect(activeTimerThemeColor(null), isNull);
      expect(activeTimerThemeColor('nope'), isNull);
      expect(activeTimerThemeColor('garden-sparkle'), isNull,
          reason: 'garden themes are not timer colors');
    });
  });

  group('streak freeze', () {
    test('one token per 7 completed fasts, capped at 3', () {
      expect(freezeTokensEarned(0, 0), 0);
      expect(freezeTokensEarned(6, 0), 0);
      expect(freezeTokensEarned(7, 0), 1);
      expect(freezeTokensEarned(21, 0), 3);
      expect(freezeTokensEarned(100, 0), 3);
    });

    test('logged weeks also earn tokens — fasts and weeks take the max', () {
      expect(freezeTokensEarned(0, 7), 1);
      expect(freezeTokensEarned(14, 7), 2);
      // Whichever path is further along earns more.
      expect(freezeTokensEarned(0, 21), 3);
      expect(freezeTokensEarned(21, 0), 3);
      expect(freezeTokensEarned(7, 21), 3);
    });

    test('activeLoggedWeeks counts weeks with 3+ distinct logged days', () {
      const week1 = ['1405-06-14', '1405-06-15', '1405-06-16'];
      const week2 = ['1405-06-21', '1405-06-22', '1405-06-23'];
      const week3 = ['1405-06-28', '1405-06-29'];
      expect(activeLoggedWeeks([...week1]), 1);
      expect(activeLoggedWeeks([...week1, ...week2]), 2);
      // Two logged days in a week is not a consistent week.
      expect(activeLoggedWeeks(week3), 0);
      // Duplicates and the full bundle all collapse correctly.
      expect(
        activeLoggedWeeks([...week1, ...week1, ...week3]),
        1,
      );
      expect(activeLoggedWeeks(const []), 0);
    });

    test('unfinished today still reads zero — no token wasted', () {
      const today = JalaliDate(1405, 6, 20);
      final (streak, frozen) = streakWithFreeze(
        done: (key) => key == '1405-06-19',
        today: today,
        tokens: 2,
        maxLookback: 30,
      );
      expect(streak, 0);
      expect(frozen, isEmpty);
    });

    test('a missed day is bridged when a token exists', () {
      const today = JalaliDate(1405, 6, 20);
      final done = {today.key, '1405-06-18', '1405-06-17'};
      final (streak, frozen) = streakWithFreeze(
        done: done.contains,
        today: today,
        tokens: 1,
        maxLookback: 30,
      );
      expect(streak, 3);
      expect(frozen, ['1405-06-19']);
    });

    test('without tokens the same gap breaks the streak', () {
      const today = JalaliDate(1405, 6, 20);
      final done = {today.key, '1405-06-18', '1405-06-17'};
      final (streak, frozen) = streakWithFreeze(
        done: done.contains,
        today: today,
        tokens: 0,
        maxLookback: 30,
      );
      expect(streak, 1);
      expect(frozen, isEmpty);
    });

    test('two gaps consume two tokens; a third gap breaks the run', () {
      const today = JalaliDate(1405, 6, 25);
      final done = {
        '1405-06-25',
        '1405-06-23',
        '1405-06-21',
        '1405-06-20',
      };
      final (streak, frozen) = streakWithFreeze(
        done: done.contains,
        today: today,
        tokens: 2,
        maxLookback: 30,
      );
      // 25 done, 24 frozen, 23 done, 22 frozen, 21+20 done, 19 gap → stop.
      expect(streak, 4);
      expect(frozen, ['1405-06-24', '1405-06-22']);
    });
  });
}
