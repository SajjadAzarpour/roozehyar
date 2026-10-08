/// «ماموریت‌ها» + «جوایز» (spec screens 25–26). Safe gamification only.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../domain/gamification/gamification.dart';
import '../../domain/gamification/rewards.dart';
import '../motion.dart';
import '../widgets/common.dart';
import '../widgets/garden_stage_artwork.dart';
import 'library_screen.dart';

class MissionsScreen extends StatelessWidget {
  const MissionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final daily = s.todaysMissions();
    final weekly = s.thisWeeksMissions();
    final totalXp = s.xp;
    final fasts = s.data.history.where((h) => h.completed).length;
    final badges = badgesFor(
      totalXp: totalXp,
      logsStreak7: s.logsStreak7,
      fastsCompleted: fasts,
      varietyGroups: s.varietyGroups,
      lessonsRead: s.totalLearningRead,
    );
    final stage = s.gardenStage;
    final rewards = rewardsFor(
      totalXp: totalXp,
      fastsCompleted: fasts,
      lessonsRead: s.totalLearningRead,
    );
    final gardenAsset = rewardById(s.data.activeGardenThemeId)?.asset;
    return Scaffold(
      appBar: PersianAppBar(
        title: 'ماموریت‌ها',
        subtitle: 'باغبان عادت‌هایت باش',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_missions',
        decorationAsset: 'page_decor_growth',
        child: ListView(
          key: const ValueKey('missions-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _MissionGardenHeader(
              daily: daily,
              totalXp: totalXp,
              stage: stage,
              gardenAsset: gardenAsset,
            ),
            const SizedBox(height: 12),
            const DecorDivider(label: 'ماموریت روزانه'),
            for (final m in daily)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _DailyMissionCard(mission: m),
              ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const ValueKey('missions-open-library'),
              onPressed: () => pushScoped(context, const LibraryScreen()),
              icon: const Icon(Icons.local_library_outlined, size: 21),
              label: Text(
                s.hasLibraryReadingToday
                    ? 'مطالعه بیشتر در کتابخانه'
                    : 'برای ماموریت امروز یک مطلب بخوان',
                textAlign: TextAlign.center,
              ),
            ),
            const WalkingHabitHint(),
            const SizedBox(height: 12),
            const DecorDivider(label: 'ماموریت هفتگی'),
            for (final w in weekly)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _WeeklyMissionCard(mission: w),
              ),
            const SizedBox(height: 12),
            const DecorDivider(label: 'نشان‌ها'),
            const Center(
              child: AppImage(
                'reward_trophy_shelf',
                height: 150,
                cacheWidth: 450,
                fallback: Icon(
                  Icons.emoji_events_outlined,
                  size: 64,
                  color: AppTheme.gold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SoftCard(
              child: Row(
                children: [
                  const AppImage('reward_chest', height: 84, width: 92),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'صندوقچه‌ها با عادت‌های پایدار باز می‌شوند. روی چیزی که '
                      'باز شده بزن تا فعال شود.',
                      style: TextStyle(fontSize: 13, height: 1.7),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'تم حلقه تایمر',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final (r, open) in rewards)
                        if (r.kind == RewardKind.timerTheme)
                          _TimerThemeDot(
                            reward: r,
                            open: open,
                            active:
                                s.data.activeTimerThemeId == r.id ||
                                (s.data.activeTimerThemeId == null &&
                                    r.id == 'timer-saffron'),
                          ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'تم‌های باغ',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  const AppImage(
                    'reward_scene_card_set',
                    height: 170,
                    width: double.infinity,
                    fit: BoxFit.contain,
                    cacheWidth: 900,
                  ),
                  for (final (r, open) in rewards)
                    if (r.kind == RewardKind.gardenTheme)
                      _GardenThemeRow(
                        reward: r,
                        open: open,
                        active:
                            s.data.activeGardenThemeId == r.id ||
                            (s.data.activeGardenThemeId == null &&
                                r.id == 'garden-classic'),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const SoftCard(
              child: Column(
                children: [
                  Text(
                    'همراهان باغ',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 6),
                  AppImage(
                    'reward_avatar_set',
                    height: 190,
                    width: double.infinity,
                    fit: BoxFit.contain,
                    cacheWidth: 800,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SoftCard(
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final b in badges)
                    Tooltip(
                      message: b.titleFa,
                      child: Container(
                        width: 66,
                        height: 66,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: b.earned
                              ? AppTheme.gold.withValues(alpha: 0.15)
                              : AppTheme.subtleSurface(context),
                          border: Border.all(
                            color: b.earned
                                ? AppTheme.gold
                                : AppTheme.subtleBorder(context),
                          ),
                        ),
                        child: Icon(
                          b.earned ? Icons.emoji_events : Icons.lock_outline,
                          color: b.earned
                              ? AppTheme.gold
                              : AppTheme.tertiaryText(context),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.teal.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'این‌جا چیزی برای رقابت نیست: نه جدول طولانی‌ترین فست، نه '
                'کمترین کالری. فقط عادت‌های پایدار جایزه می‌گیرند — و روز '
                'جاافتاده با فریز زنجیره جبران می‌شود.',
                style: TextStyle(fontSize: 12, height: 1.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyMissionCard extends StatelessWidget {
  const _DailyMissionCard({required this.mission});
  final DailyMission mission;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          MissionMarker(id: mission.id, done: mission.done, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mission.titleFa,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  mission.done ? 'انجام شد' : 'در مسیر انجام',
                  style: TextStyle(
                    fontSize: 11,
                    color: mission.done
                        ? colors.primary
                        : AppTheme.secondaryText(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Opacity(
            opacity: mission.done ? 1 : 0.45,
            child: const AppImage(
              'reward_leaf_coin',
              height: 30,
              width: 30,
              cacheWidth: 90,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyMissionCard extends StatelessWidget {
  const _WeeklyMissionCard({required this.mission});
  final WeeklyMission mission;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            mission.titleFa,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.7,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 5,
            children: [
              _MissionCount(
                icon: mission.done
                    ? Icons.check_circle_outline_rounded
                    : Icons.timelapse_rounded,
                text: '${Fmt.n(mission.progress)} از ${Fmt.n(mission.target)}',
              ),
              if (mission.done)
                Text(
                  'انجام شد',
                  style: TextStyle(fontSize: 11, color: colors.primary),
                ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: mission.ratio,
              minHeight: 8,
              color: colors.secondary,
              backgroundColor: colors.secondary.withValues(alpha: 0.1),
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionGardenHeader extends StatelessWidget {
  const _MissionGardenHeader({
    required this.daily,
    required this.totalXp,
    required this.stage,
    required this.gardenAsset,
  });

  final List<DailyMission> daily;
  final int totalXp;
  final int stage;
  final String? gardenAsset;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final completed = daily.where((mission) => mission.done).length;
    final gardenProgress = stage == 5 ? 1.0 : (totalXp % 150) / 150;
    final gardenDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'باغ من — مرحله ${Fmt.n(stage + 1)} از ۶',
          style: TextStyle(
            fontSize: 14,
            height: 1.6,
            fontWeight: FontWeight.w700,
            color: colors.primary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          stage == 5
              ? 'باغت به شکوفایی رسیده است'
              : '${Fmt.n(150 - totalXp % 150)} امتیاز تا مرحله بعد',
          style: TextStyle(
            fontSize: 11,
            color: AppTheme.secondaryText(context),
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            key: const ValueKey('garden-stage-progress'),
            value: gardenProgress,
            minHeight: 8,
            color: colors.primary,
            backgroundColor: colors.primary.withValues(alpha: 0.1),
          ),
        ),
      ],
    );
    return Column(
      children: [
        FadeSlideIn(
          dy: 10,
          child: SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ClipRRect(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  child: AppImage(
                    'persian_progress_path_v1',
                    height: 220,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    cacheWidth: 1100,
                    fallback: AppImage(
                      'garden_scene_full',
                      height: 220,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'قدم‌های کوچک، باغی بزرگ',
                        style: TextStyle(
                          fontSize: 22,
                          height: 1.5,
                          fontWeight: FontWeight.w800,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'هر عادت کوچک، باغ تو را زنده‌تر می‌کند.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.7,
                          color: AppTheme.secondaryText(context),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          _MissionCount(
                            key: const ValueKey('daily-mission-count'),
                            icon: Icons.check_circle_outline_rounded,
                            text:
                                '${Fmt.n(completed)} از ${Fmt.n(daily.length)} ماموریت امروز',
                          ),
                          _MissionCount(
                            icon: Icons.auto_awesome_outlined,
                            text: 'امتیاز تجربه: ${Fmt.n(totalXp)}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: daily.isEmpty ? 0 : completed / daily.length,
                          minHeight: 8,
                          color: colors.secondary,
                          backgroundColor: colors.secondary.withValues(
                            alpha: 0.1,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppImage(
                gardenAsset ?? 'missions_garden_steps',
                height: 160,
                width: double.infinity,
                cacheWidth: 900,
                fallback: Icon(
                  Icons.park_outlined,
                  size: 48,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final plant = GardenStageArtwork(
                    stage: stage,
                    height: 76,
                    width: 76,
                  );
                  if (constraints.maxWidth < 300 ||
                      MediaQuery.textScalerOf(context).scale(14) > 19) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(child: plant),
                        const SizedBox(height: 10),
                        gardenDetails,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      plant,
                      const SizedBox(width: 14),
                      Expanded(child: gardenDetails),
                    ],
                  );
                },
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  for (var i = 0; i <= 5; i++)
                    Expanded(
                      child: Semantics(
                        label: 'مرحله ${Fmt.n(i + 1)}',
                        selected: i == stage,
                        child: Opacity(
                          opacity: i <= stage ? 1 : 0.35,
                          child: GardenStageArtwork(
                            stage: i,
                            height: 40,
                            width: 40,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MissionCount extends StatelessWidget {
  const _MissionCount({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final tint = Theme.of(context).colorScheme.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: tint, size: 17),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              text,
              style: TextStyle(color: tint, fontSize: 11, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Colour swatch for one timer-ring theme: locked → muted padlock, unlocked →
/// tappable dot, active → gold ring + check.
class _TimerThemeDot extends StatelessWidget {
  const _TimerThemeDot({
    required this.reward,
    required this.open,
    required this.active,
  });

  final RewardDef reward;
  final bool open;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Tooltip(
      message: open ? reward.titleFa : '${reward.titleFa} — ${reward.hintFa}',
      child: InkWell(
        onTap: open && !active ? () => s.setTimerTheme(reward.id) : null,
        borderRadius: BorderRadius.circular(26),
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: open
                ? Color(reward.colorValue!)
                : AppTheme.subtleSurface(context),
            border: Border.all(
              color: active ? AppTheme.gold : AppTheme.subtleBorder(context),
              width: active ? 3 : 1,
            ),
          ),
          child: Icon(
            open
                ? (active ? Icons.check : Icons.palette_outlined)
                : Icons.lock_outline,
            size: 20,
            color: open ? Colors.white : AppTheme.tertiaryText(context),
          ),
        ),
      ),
    );
  }
}

/// One garden-theme row: preview, name/state, activate button when unlocked.
class _GardenThemeRow extends StatelessWidget {
  const _GardenThemeRow({
    required this.reward,
    required this.open,
    required this.active,
  });
  final RewardDef reward;
  final bool open;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final asset = reward.asset;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 64,
                height: 64,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: active
                        ? colors.primary
                        : AppTheme.subtleBorder(context),
                    width: active ? 2 : 1,
                  ),
                ),
                child: asset == null
                    ? Icon(Icons.grass_outlined, color: colors.primary)
                    : AppImage(
                        asset,
                        height: 64,
                        width: 64,
                        fit: BoxFit.cover,
                        fallback: Icon(
                          Icons.park_outlined,
                          color: colors.primary,
                        ),
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reward.titleFa,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      open
                          ? (active ? 'فعال' : 'آماده فعال‌سازی')
                          : reward.hintFa,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.6,
                        color: AppTheme.secondaryText(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Icon(
                open && active
                    ? Icons.check_circle
                    : (open ? Icons.palette_outlined : Icons.lock_outline),
                size: 18,
                color: open ? colors.primary : AppTheme.tertiaryText(context),
              ),
            ],
          ),
          if (open && !active)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                key: ValueKey('garden-activate-${reward.id}'),
                onPressed: () => s.setGardenTheme(reward.id),
                child: const Text('فعال‌سازی'),
              ),
            ),
        ],
      ),
    );
  }
}
