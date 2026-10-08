/// Safe gamification (spec §7). Rewards sustainable behaviour, never
/// restriction. No leaderboards, no lowest-calorie competitions, no shame copy,
/// no losing all progress after one missed day. Chain freeze for travel/illness.
library;

import '../../core/jalali/jalali.dart';

class XpEvent {
  const XpEvent(this.kindFa, this.xp);
  final String kindFa;
  final int xp;
}

/// Actions that earn XP — all sustainable behaviours from the spec.
const Map<String, XpEvent> xpRules = {
  'meal_logged': XpEvent('ثبت وعده غذایی', 8),
  'fast_completed': XpEvent('اتمام فست طبق برنامه', 15),
  'protein_goal': XpEvent('رسیدن به هدف پروتئین', 10),
  'fibre_goal': XpEvent('رسیدن به هدف فیبر', 10),
  'wellbeing_logged': XpEvent('ثبت حال و خواب', 6),
  'variety': XpEvent('تنوع غذایی روز', 8),
  'water_goal': XpEvent('رسیدن به هدف آب', 6),
  'lesson_done': XpEvent('خواندن یک درس یادگیری', 12),
  'article_read': XpEvent('مطالعه یک مطلب تازه از کتابخانه', 12),
  'comeback': XpEvent('بازگشت بعد از غیبت', 10),
};

class DailyMission {
  const DailyMission({
    required this.id,
    required this.titleFa,
    required this.done,
  });
  final String id;
  final String titleFa;
  final bool done;
}

/// Daily missions generated deterministically from the day's actual logs so
/// the list always exists and rewards tracking, not restriction.
List<DailyMission> dailyMissions({
  required bool hasLoggedMeal,
  required bool waterGoalMet,
  required bool fastCompletedOnPlan,
  required bool wellbeingLogged,
  required bool diverseFoods,
  bool libraryArticleReadToday = false,
}) {
  return [
    DailyMission(
      id: 'log_one',
      titleFa: 'حداقل یک وعده رو ثبت کن',
      done: hasLoggedMeal,
    ),
    DailyMission(
      id: 'water',
      titleFa: 'هدف آب روزت رو کامل کن',
      done: waterGoalMet,
    ),
    DailyMission(
      id: 'fast_plan',
      titleFa: 'فست رو طبق برنامه تموم کن (نه بیشتر)',
      done: fastCompletedOnPlan,
    ),
    DailyMission(
      id: 'wellbeing',
      titleFa: 'حال امروزت رو بنویس',
      done: wellbeingLogged,
    ),
    DailyMission(
      id: 'diverse',
      titleFa: '۳ گروه غذایی مختلف بخور',
      done: diverseFoods,
    ),
    DailyMission(
      id: 'read_article',
      titleFa: 'یک مطلب کوتاه از کتابخانه بخوان',
      done: libraryArticleReadToday,
    ),
  ];
}

class WeeklyMission {
  const WeeklyMission({
    required this.id,
    required this.titleFa,
    required this.progress,
    required this.target,
  });
  final String id;
  final String titleFa;
  final int progress;
  final int target;
  bool get done => progress >= target;
  double get ratio => (progress / target).clamp(0.0, 1.0);
}

List<WeeklyMission> weeklyMissions({
  required int daysLogged,
  required int fastsCompleted,
  required int vegServings,
}) {
  return [
    WeeklyMission(
      id: 'w_log',
      titleFa: '۵ روز ثبت غذا در هفته',
      progress: daysLogged,
      target: 5,
    ),
    WeeklyMission(
      id: 'w_fast',
      titleFa: '۳ فست کامل طبق برنامه',
      progress: fastsCompleted,
      target: 3,
    ),
    WeeklyMission(
      id: 'w_veg',
      titleFa: '۱۰ وعده سبزی/سالاد',
      progress: vegServings,
      target: 10,
    ),
  ];
}

/// Consistency score is weekly & forgiving — never a punishing streak that
/// resets everything. `chainsFreezes` are earned (1 per 7 logged days, cap 3)
/// and auto-applied to missed days when returning.
class StreakModel {
  const StreakModel({required this.weeksActive, required this.freezeCount});
  final int weeksActive; // completed calendar weeks with >=3 logged days
  final int freezeCount;

  static StreakModel of({
    required int loggedDaysThisWeek,
    required int priorWeeksActive,
    required int priorFreezes,
    required bool missedYesterday,
  }) {
    var weeks = priorWeeksActive;
    var freezes = priorFreezes;
    if (loggedDaysThisWeek >= 3) weeks += 1;
    // earn a freeze every 7 cumulative logged weeks, cap 3
    final earned = (weeks ~/ 7).clamp(0, 3);
    if (earned > freezes - _spentFor(missedYesterday)) freezes = earned;
    return StreakModel(weeksActive: weeks, freezeCount: freezes.clamp(0, 3));
  }

  static int _spentFor(bool missed) => missed ? 1 : 0;
}

/// Garden growth stage from XP (0..5 plants). Cosmetic only.
int gardenStage(int xp) => (xp ~/ 150).clamp(0, 5);

/// Streak-freeze economy (spec §7, فریز زنجیره): one token per 7 completed
/// fasts OR per 7 consistently-logged weeks (weeks with ≥3 logged days),
/// whichever earns more, capped at 3. Fully derived from history — no extra
/// persisted state that could desync, and never a punishment. The logged-week
/// path keeps meal-tracking-only users (no fasting mode) in the economy.
int freezeTokensEarned(int completedFasts, int activeLoggedWeeks) =>
    (completedFasts ~/ 7 > activeLoggedWeeks ~/ 7
            ? completedFasts ~/ 7
            : activeLoggedWeeks ~/ 7)
        .clamp(0, 3);

/// Calendar Jalali weeks (Saturday-anchored) containing ≥3 distinct logged
/// days.
int activeLoggedWeeks(Iterable<String> dateKeys) {
  final perWeek = <String, Set<String>>{};
  for (final key in dateKeys.toSet()) {
    perWeek
        .putIfAbsent(JalaliDate.fromKey(key).saturdayOfWeek.key, () => {})
        .add(key);
  }
  return perWeek.values.where((days) => days.length >= 3).length;
}

/// Walk backwards from [today] counting consecutive done days. A single
/// missed day is bridged with one freeze token (up to [tokens] times), but
/// only *after* the first done day — so an unfinished today still reads as a
/// zero streak, exactly like before. Returns the streak and the Jalali keys
/// of the days that were frozen.
(int, List<String>) streakWithFreeze({
  required bool Function(String dateKey) done,
  required JalaliDate today,
  required int tokens,
  required int maxLookback,
}) {
  var streak = 0;
  final frozen = <String>[];
  var seenDone = false;
  for (var i = 0; i < maxLookback; i++) {
    final key = today.addDays(-i).key;
    if (done(key)) {
      streak++;
      seenDone = true;
    } else if (seenDone && frozen.length < tokens) {
      frozen.add(key); // travel/illness/rest — bridge, don't punish
    } else {
      break;
    }
  }
  return (streak, frozen);
}

/// Badges — earned for sustainable habits only.
class Badge {
  const Badge(this.id, this.titleFa, this.earned);
  final String id;
  final String titleFa;
  final bool earned;
}

List<Badge> badgesFor({
  required int totalXp,
  required int logsStreak7,
  required int fastsCompleted,
  required int varietyGroups,
  required int lessonsRead,
}) {
  return [
    Badge('first_logs', 'هفته اولِ منظم', logsStreak7 >= 7),
    Badge('garden_100', 'باغبان نوپا', totalXp >= 100),
    Badge('garden_500', 'باغ بزرگ', totalXp >= 500),
    Badge('fast_10', 'ده فست کامل', fastsCompleted >= 10),
    Badge('variety_20', 'گشت‌وگذار در طعم‌ها', varietyGroups >= 20),
    Badge('learner_5', 'کنجکاو', lessonsRead >= 5),
  ];
}
