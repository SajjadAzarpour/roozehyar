/// «ماموریت‌ها» + «جوایز» (spec screens 25–26). Safe gamification only.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../domain/gamification/gamification.dart';
import '../../domain/gamification/rewards.dart';
import '../widgets/common.dart';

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
      lessonsRead: s.data.lessonsRead,
    );
    final stage = s.gardenStage;
    final rewards = rewardsFor(
      totalXp: totalXp,
      fastsCompleted: fasts,
      lessonsRead: s.data.lessonsRead,
    );
    final gardenAsset = rewardById(s.data.activeGardenThemeId)?.asset;
    return Scaffold(
      appBar: PersianAppBar(
        title: 'ماموریت‌ها',
        subtitle: 'باغبان عادت‌هایت باش',
      ),
      body: ConceptBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRect(
                    child: AspectRatio(
                      aspectRatio: 2.4,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const AppImage(
                            'garden_scene_full',
                            width: double.infinity,
                            fit: BoxFit.cover,
                            cacheWidth: 960,
                            fallback: Icon(
                              Icons.park_outlined,
                              size: 48,
                              color: AppTheme.emerald,
                            ),
                          ),
                          if (gardenAsset != null)
                            AppImage(
                              gardenAsset,
                              fit: BoxFit.cover,
                              cacheWidth: 960,
                              fallback: const SizedBox.shrink(),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      AppImage('garden_stage_$stage', height: 96),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'امتیاز تجربه: ${Fmt.n(totalXp)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'باغ من — مرحله ${Fmt.n(stage + 1)} از ۶',
                              style: const TextStyle(fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ((totalXp % 150) / 150),
                                minHeight: 8,
                                color: AppTheme.gold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'هر عادت کوچک، باغ تو را زنده‌تر می‌کند.',
                          style: TextStyle(fontSize: 13, height: 1.7),
                        ),
                      ),
                      const AppImage('cute_pebble_mascot', height: 72),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (var i = 0; i <= 5; i++)
                        Opacity(
                          opacity: i <= stage ? 1 : 0.35,
                          child: AppImage('garden_stage_$i', height: 40),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const DecorDivider(label: 'ماموریت روزانه'),
            for (final m in daily)
              SoftCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    MissionMarker(id: m.id, done: m.done),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        m.titleFa,
                        style: TextStyle(
                          decoration: m.done
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                    if (m.done)
                      const Text('+', style: TextStyle(color: AppTheme.gold)),
                  ],
                ),
              ),
            const WalkingHabitHint(),
            const SizedBox(height: 12),
            const DecorDivider(label: 'ماموریت هفتگی'),
            for (final w in weekly)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            w.titleFa,
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                        Text(
                          '${Fmt.n(w.progress)}/${Fmt.n(w.target)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: w.ratio,
                        minHeight: 8,
                        color: AppTheme.teal,
                      ),
                    ),
                  ],
                ),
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
                            active: s.data.activeTimerThemeId == r.id ||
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
                  for (final (r, open) in rewards)
                    if (r.kind == RewardKind.gardenTheme)
                      _GardenThemeRow(
                        reward: r,
                        open: open,
                        active: s.data.activeGardenThemeId == r.id ||
                            (s.data.activeGardenThemeId == null &&
                                r.id == 'garden-classic'),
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
            color: open ? Color(reward.colorValue!) : AppTheme.subtleSurface(context),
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
            color: open
                ? Colors.white
                : AppTheme.tertiaryText(context),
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
    final asset = reward.asset;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: active ? AppTheme.gold : AppTheme.subtleBorder(context),
                width: active ? 2 : 1,
              ),
            ),
            child: asset == null
                ? const Icon(Icons.grass_outlined, color: AppTheme.emerald)
                : AppImage(
                    asset,
                    fit: BoxFit.cover,
                    fallback: const Icon(
                      Icons.park_outlined,
                      color: AppTheme.emerald,
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(reward.titleFa, style: const TextStyle(fontSize: 13)),
                Text(
                  open
                      ? (active ? 'فعال' : 'آماده فعال‌سازی')
                      : reward.hintFa,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.secondaryText(context),
                  ),
                ),
              ],
            ),
          ),
          if (!open)
            Icon(Icons.lock_outline,
                size: 18, color: AppTheme.tertiaryText(context))
          else if (active)
            const Icon(Icons.check_circle, size: 20, color: AppTheme.gold)
          else
            TextButton(
              onPressed: () => s.setGardenTheme(reward.id),
              child: const Text('فعال‌سازی'),
            ),
        ],
      ),
    );
  }
}
