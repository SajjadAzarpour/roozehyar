/// Cosmetic reward unlocks (spec §7): fasting-timer ring themes and garden
/// decoration themes. Unlocks derive purely from sustainable-habit stats —
/// never restriction — following the garden-stage curve (150 XP per step).
/// Only the *selection* is persisted; unlocking itself stays derived so a
/// changed reward list can never corrupt saved data.
library;

enum RewardKind { timerTheme, gardenTheme }

class RewardDef {
  const RewardDef({
    required this.id,
    required this.titleFa,
    required this.kind,
    required this.hintFa,
    this.requiredXp = 0,
    this.requiredFasts = 0,
    this.requiredLessons = 0,
    this.colorValue,
    this.asset,
  });

  final String id;
  final String titleFa;
  final RewardKind kind;
  final String hintFa;
  final int requiredXp;
  final int requiredFasts;
  final int requiredLessons;

  /// ARGB accent for timer ring themes (null → app default).
  final int? colorValue;

  /// Overlay asset key for garden themes (null → plain garden card).
  final String? asset;

  bool unlocked({
    required int totalXp,
    required int fastsCompleted,
    required int lessonsRead,
  }) =>
      totalXp >= requiredXp &&
      fastsCompleted >= requiredFasts &&
      lessonsRead >= requiredLessons;
}

/// Fasting-timer ring palettes. The saffron default matches the brand accent.
const List<RewardDef> timerThemes = [
  RewardDef(
    id: 'timer-saffron',
    titleFa: 'زعفرانی (پیش‌فرض)',
    kind: RewardKind.timerTheme,
    hintFa: 'رنگ اصلی حلقه تایمر',
    colorValue: 0xFFC0392B,
  ),
  RewardDef(
    id: 'timer-emerald',
    titleFa: 'زمردی',
    kind: RewardKind.timerTheme,
    hintFa: 'با ۱۵۰ امتیاز تجربه باز می‌شود',
    requiredXp: 150,
    colorValue: 0xFF0E5B4F,
  ),
  RewardDef(
    id: 'timer-lajvard',
    titleFa: 'لاجوردی',
    kind: RewardKind.timerTheme,
    hintFa: 'با ۳۰۰ امتیاز تجربه باز می‌شود',
    requiredXp: 300,
    colorValue: 0xFF1D4E89,
  ),
  RewardDef(
    id: 'timer-golbehi',
    titleFa: 'گل‌بهی',
    kind: RewardKind.timerTheme,
    hintFa: 'با ۴۵۰ امتیاز تجربه باز می‌شود',
    requiredXp: 450,
    colorValue: 0xFFC2185B,
  ),
  RewardDef(
    id: 'timer-talaee',
    titleFa: 'طلایی',
    kind: RewardKind.timerTheme,
    hintFa: 'با ۶۰۰ امتیاز تجربه و ۱۰ فست کامل باز می‌شود',
    requiredXp: 600,
    requiredFasts: 10,
    colorValue: 0xFFB8860B,
  ),
];

/// Garden decoration themes layered over the garden card in Missions.
const List<RewardDef> gardenThemes = [
  RewardDef(
    id: 'garden-classic',
    titleFa: 'باغ کلاسیک',
    kind: RewardKind.gardenTheme,
    hintFa: 'باغ همیشگی‌ات',
  ),
  RewardDef(
    id: 'garden-ornament',
    titleFa: 'کاشی و ترنج',
    kind: RewardKind.gardenTheme,
    hintFa: 'با ۱۵۰ امتیاز تجربه باز می‌شود',
    requiredXp: 150,
    asset: 'garden_ornament_corner_pair',
  ),
  RewardDef(
    id: 'garden-sparkle',
    titleFa: 'شب‌تاب',
    kind: RewardKind.gardenTheme,
    hintFa: 'با ۳۰۰ امتیاز تجربه باز می‌شود',
    requiredXp: 300,
    asset: 'gold_sparkle_particles',
  ),
  RewardDef(
    id: 'garden-blossom',
    titleFa: 'بهاری',
    kind: RewardKind.gardenTheme,
    hintFa: 'با ۴۵۰ امتیاز تجربه باز می‌شود',
    requiredXp: 450,
    asset: 'garden_theme_blossom',
  ),
  RewardDef(
    id: 'garden-night',
    titleFa: 'باغ شبانه',
    kind: RewardKind.gardenTheme,
    hintFa: 'با ۷۵۰ امتیاز تجربه و مطالعه ۵ مطلب یا درس باز می‌شود',
    requiredXp: 750,
    requiredLessons: 5,
    asset: 'garden_theme_night',
  ),
];

RewardDef? rewardById(String? id) {
  for (final r in [...timerThemes, ...gardenThemes]) {
    if (r.id == id) return r;
  }
  return null;
}

/// Every reward with its unlocked state, in a stable display order.
List<(RewardDef, bool)> rewardsFor({
  required int totalXp,
  required int fastsCompleted,
  required int lessonsRead,
}) {
  return [
    for (final r in [...timerThemes, ...gardenThemes])
      (
        r,
        r.unlocked(
          totalXp: totalXp,
          fastsCompleted: fastsCompleted,
          lessonsRead: lessonsRead,
        ),
      ),
  ];
}

/// Accent color of the active timer theme, or null for the app default.
int? activeTimerThemeColor(String? themeId) => rewardById(themeId)?.colorValue;
