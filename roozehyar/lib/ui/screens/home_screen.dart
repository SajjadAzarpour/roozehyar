/// «امروز» — daily dashboard: kcal ring, macro bars, water, fasting status,
/// next-meal suggestion, missions mini. (spec §8 screen 5)
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/gamification/rewards.dart';
import '../../domain/recommendation/recommender.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import 'add_meal_screen.dart';
import 'fasting_screen.dart';
import 'missions_screen.dart';
import 'suggestion_screen.dart';
import 'wellbeing_screen.dart';

bool missionsOutstanding(AppState s) {
  final m = s.todaysMissions();
  return m.isNotEmpty && m.any((e) => !e.done);
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final today = JalaliDate.today();
    final totals = s.todayTotals;
    final t = s.targets;
    final ratio = t.kcal <= 0 ? 0.0 : totals.kcal / t.kcal;
    final water = s.data.waterFor(todayKey());
    final over = totals.kcal > t.kcal + 60;
    // Unlocked cosmetic timer theme also tints the home calorie ring.
    final themeArgb = activeTimerThemeColor(s.data.activeTimerThemeId);
    final ringColor = over
        ? AppTheme.saffron
        : themeArgb == null
            ? null
            : Color(themeArgb);

    return Scaffold(
      appBar: PersianAppBar(
        title: 'امروز',
        subtitle: today.longFa,
        lead: Padding(
          padding: const EdgeInsetsDirectional.only(start: 12),
          child: CircleAvatar(
            radius: 17,
            backgroundColor: AppTheme.goldLight.withValues(alpha: 0.25),
            child: AppImage('leaf_brand_emblem', height: 24),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: IconButton(
              tooltip: 'ماموریت‌ها',
              icon: Badge(
                isLabelVisible: missionsOutstanding(s),
                backgroundColor: AppTheme.goldLight,
                child: const Icon(Icons.eco, color: Colors.white),
              ),
              onPressed: () => pushScoped(context, const MissionsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-meal-fab',
        backgroundColor: AppTheme.saffron,
        foregroundColor: Colors.white,
        onPressed: () {
          Motion.light();
          pushScoped(context, const AddMealScreen());
        },
        icon: const Icon(Icons.add),
        label: const Text('ثبت غذا'),
      ),
      body: ConceptBackdrop(
        child: RefreshIndicator(
          onRefresh: () async {},
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              ConceptHero(
                asset: 'fasting_timer_crescent_clock',
                title: s.isFastingNow ? 'فست من' : 'صبح بخیر، آماده‌ای؟',
                subtitle: s.isFastingNow
                    ? 'آرام و پیوسته پیش برو؛ بدن تو ریتم خودش را دارد.'
                    : 'یک شروع ملایم برای ثبت غذا، آب و حال امروزت.',
                center: s.isFastingNow
                    ? Text(
                        Fmt.clock(s.sessionElapsed),
                        style: const TextStyle(
                          color: AppTheme.emeraldDark,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
                action: FilledButton.icon(
                  onPressed: () => pushScoped(context, const FastingScreen()),
                  icon: Icon(
                    s.isFastingNow
                        ? Icons.visibility_outlined
                        : Icons.play_arrow,
                  ),
                  label: Text(s.isFastingNow ? 'مشاهده فست' : 'شروع فست'),
                ),
              ),
              const SizedBox(height: 12),
              if (over)
                _banner(
                  'کالری امروز از هدف رد شد؛ یک پیاده‌روی آرام و یک وعده '
                  'سبزیجات‌دار پیشنهاد می‌شود.',
                  AppTheme.saffron,
                ),
              SoftCard(
                stagger: 1,
                child: Column(
                  children: [
                    ProgressRing(
                      value: ratio,
                      color: ringColor,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedNumberText(
                            value: totals.kcal,
                            builder: (context, k) => Text(
                              Fmt.n(k.round().toString()),
                              style: const TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            'از ${Fmt.n(t.kcal.round())}',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.secondaryText(context),
                            ),
                          ),
                          Text(
                            totals.kcal > t.kcal
                                ? 'بیش از هدف: ${Fmt.n((totals.kcal - t.kcal).round())}'
                                : '${Fmt.n((t.kcal - totals.kcal).round())} باقی‌مانده',
                            style: TextStyle(
                              fontSize: 12,
                              color: totals.kcal > t.kcal
                                  ? AppTheme.saffron
                                  : AppTheme.teal,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    MacroBar(
                      label: 'پروتئین',
                      value: totals.protein,
                      target: t.protein,
                      color: AppTheme.cobalt,
                    ),
                    const SizedBox(height: 8),
                    MacroBar(
                      label: 'چربی',
                      value: totals.fat,
                      target: t.fat,
                      color: AppTheme.gold,
                    ),
                    const SizedBox(height: 8),
                    MacroBar(
                      label: 'کربو خالص',
                      value: totals.netCarbs,
                      target: t.netCarbs,
                      color: AppTheme.teal,
                    ),
                    const SizedBox(height: 8),
                    MacroBar(
                      label: 'فیبر',
                      value: totals.fiber,
                      target: t.fiber,
                      color: AppTheme.emerald,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              FadeSlideIn(
                index: 2,
                child: Row(
                  children: [
                    Expanded(
                      child: StatTile(
                        title: 'آب',
                        value:
                            '${Fmt.n((water / 1000).toStringAsFixed(1))} لیتر',
                        sub:
                            'هدف ${Fmt.n((t.waterMl / 1000).toStringAsFixed(1))} لیتر',
                        color: AppTheme.cobalt,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: StatTile(
                        title: 'امتیاز تجربه',
                        value: Fmt.n(s.xp),
                        sub: 'باغ مرحله ${Fmt.n(s.gardenStage + 1)}',
                        color: AppTheme.gold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              SoftCard(
                stagger: 3,
                child: Row(
                  children: [
                    const AppImage(
                      'mission_water_drop',
                      height: 32,
                      width: 32,
                      cacheWidth: 96,
                      fallback: Icon(
                        Icons.water_drop_outlined,
                        color: AppTheme.cobalt,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: (water / (t.waterMl <= 0 ? 1 : t.waterMl)).clamp(
                          0,
                          1,
                        ),
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        color: AppTheme.cobalt,
                      ),
                    ),
                    const SizedBox(width: 10),
                    TextButton(
                      onPressed: () {
                        Motion.light();
                        s.addWater(250);
                      },
                      child: Text('+${Fmt.n(250)} میلی‌لیتر'),
                    ),
                    TextButton(
                      onPressed: () {
                        Motion.light();
                        s.addWater(500);
                      },
                      child: Text('+${Fmt.n(500)} میلی‌لیتر'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const DecorDivider(label: 'وعده بعدی'),
              FadeSlideIn(index: 4, child: _Suggestions(state: s)),
              const SizedBox(height: 14),
              const DecorDivider(label: 'ماموریت امروز'),
              FadeSlideIn(index: 5, child: _MissionsMini(state: s)),
              const SizedBox(height: 14),
              SoftCard(
                stagger: 6,
                onTap: () => pushScoped(context, const WellbeingScreen()),
                child: Row(
                  children: [
                    const AppImage('wellbeing_mood_orbs', height: 52),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'حال امروز من',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Icon(Icons.chevron_left),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _banner(String text, Color color) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: color.withValues(alpha: 0.4)),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 13, height: 1.6),
    ),
  );
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final sugg = suggestNextMeal(
      mode: s.data.profile.mode,
      consumedToday: s.todayTotals,
      targets: s.targets,
      db: AppState.foods,
      allergensFa: s.data.profile.allergensFa,
      budget: s.data.profile.budget,
    );
    if (sugg.isEmpty) {
      return const SoftCard(
        child: Text(
          'فعلاً پیشنهادی مطابق هدف امروزت پیدا نشد.',
          style: TextStyle(fontSize: 13),
        ),
      );
    }
    return SoftCard(
      onTap: () => pushScoped(context, const SuggestionScreen()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final g in sugg.take(2))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  if (g.food.image != null)
                    AppImage(g.food.image!, height: 40)
                  else
                    const AppImage('macro_nutrition_symbols', height: 40),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          g.food.nameFa,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          g.reasonFa,
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.secondaryText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    Fmt.n(g.kcal.round().toString()),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.teal,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MissionsMini extends StatelessWidget {
  const _MissionsMini({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final missions = state.todaysMissions();
    return SoftCard(
      child: Column(
        children: [
          for (final m in missions)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  MissionMarker(id: m.id, done: m.done, size: 28),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      m.titleFa,
                      style: TextStyle(
                        fontSize: 13,
                        decoration: m.done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const WalkingHabitHint(),
        ],
      ),
    );
  }
}
