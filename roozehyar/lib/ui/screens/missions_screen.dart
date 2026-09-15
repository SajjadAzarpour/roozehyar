/// «ماموریت‌ها» + «جوایز» (spec screens 25–26). Safe gamification only.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../domain/gamification/gamification.dart';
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
        logsStreak7: 0,
        fastsCompleted: fasts,
        varietyGroups: 0,
        lessonsRead: s.data.lessonsRead);
    final stage = s.gardenStage;
    return Scaffold(
      appBar: AppBar(title: const Text('ماموریت‌ها')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppImage('garden_stage_$stage', height: 96),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('امتیاز تجربه: ${Fmt.n(totalXp)}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 16)),
                          const SizedBox(height: 4),
                          Text('باغ من — مرحله ${Fmt.n(stage + 1)} از ۶',
                              style: const TextStyle(fontSize: 13)),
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
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Icon(
                      m.done ? Icons.eco : Icons.circle_outlined,
                      color: m.done ? AppTheme.emerald : Colors.black26),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(m.titleFa,
                          style: TextStyle(
                              decoration: m.done
                                  ? TextDecoration.lineThrough
                                  : null))),
                  if (m.done)
                    const Text('+', style: TextStyle(color: AppTheme.gold)),
                ],
              ),
            ),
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
                      Expanded(child: Text(w.titleFa, style: const TextStyle(fontSize: 14))),
                      Text('${Fmt.n(w.progress)}/${Fmt.n(w.target)}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                        value: w.ratio, minHeight: 8, color: AppTheme.teal),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          const DecorDivider(label: 'نشان‌ها'),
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
                            : Colors.black.withValues(alpha: 0.04),
                        border: Border.all(
                            color: b.earned ? AppTheme.gold : Colors.black12),
                      ),
                      child: Icon(
                        b.earned ? Icons.emoji_events : Icons.lock_outline,
                        color: b.earned ? AppTheme.gold : Colors.black26,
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
                style: TextStyle(fontSize: 12, height: 1.8)),
          ),
        ],
      ),
    );
  }
}
