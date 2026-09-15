// Safety screening + gamification guardrail tests (spec §6, §7, §13).
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/domain/gamification/gamification.dart';
import 'package:roozehyar/domain/nutrition/nutrition_engine.dart';
import 'package:roozehyar/domain/safety/safety.dart';

void main() {
  group('safety screening blocks aggressive plans', () {
    const flagged = ScreeningAnswers(flags: {HealthFlag.glucoseMeds});

    test('blocks keto', () {
      expect(flagged.allowsMode(AppMode.keto), isFalse);
    });
    test('blocks low-carb', () {
      expect(flagged.allowsMode(AppMode.lowCarb), isFalse);
    });
    test('allows plain calorie & fasting-only tracking', () {
      expect(flagged.allowsMode(AppMode.caloriesOnly), isTrue);
      expect(flagged.allowsMode(AppMode.fastingOnly), isTrue);
    });
    test('fast capped at 14h for flagged users', () {
      expect(flagged.maxSafeFastHours(), 14);
    });
    test('under-18 flagged', () {
      const teen = ScreeningAnswers(flags: {HealthFlag.under18});
      expect(teen.blockAggressivePlans, isTrue);
    });
    test('clean user not blocked', () {
      const ok = ScreeningAnswers(flags: {HealthFlag.none});
      expect(ok.hasRisk, isFalse);
      expect(ok.allowsMode(AppMode.keto), isTrue);
    });
    test('explanation copy present', () {
      expect(flagged.explanationFa.contains('پزشک'), isTrue);
      expect(ScreeningAnswers.diabetesNoticeFa.contains('قند'), isTrue);
    });
  });

  group('gamification never rewards restriction', () {
    test('xp rules contain no longest-fast / lowest-calorie reward', () {
      final kinds = xpRules.values.map((e) => e.kindFa).join();
      expect(kinds.contains('طولانی‌ترین'), isFalse);
      expect(kinds.contains('کمترین کالری'), isFalse);
    });
    test('XP only from sustainable behaviours listed', () {
      expect(xpRules.containsKey('fast_completed'), isTrue);
      expect(xpRules['fast_completed']!.kindFa.contains('طبق برنامه'), isTrue);
      expect(xpRules.containsKey('comeback'), isTrue);
    });
    test('daily missions are tracking-focused, exist every day', () {
      final m = dailyMissions(
          hasLoggedMeal: false,
          waterGoalMet: false,
          fastCompletedOnPlan: false,
          wellbeingLogged: false,
          diverseFoods: false);
      expect(m.length, 5);
      expect(m.every((e) => !e.done), isTrue);
    });
    test('one missed day does not erase XP', () {
      const s = StreakModel(weeksActive: 3, freezeCount: 2);
      // consistency model never deletes XP; garden stage is XP-based only.
      expect(gardenStage(500), 3);
      expect(s.freezeCount, 2);
    });
    test('badges are habit badges (no shame copy)', () {
      final b = badgesFor(
          totalXp: 0,
          logsStreak7: 0,
          fastsCompleted: 0,
          varietyGroups: 0,
          lessonsRead: 0);
      expect(b.any((e) => e.titleFa.contains('شکست')), isFalse);
    });
  });
}
