/// «فست من» — fasting timer with start/pause/stop/correct, elapsed+remaining,
/// eating-window countdown, gentle check-in, no rewards for over-extension.
/// (spec §8 screens 6–8, §5.2)
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../domain/fasting/fasting.dart';
import '../../domain/gamification/rewards.dart';
import '../../domain/safety/safety.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import 'fast_checkin_screen.dart';

class FastingScreen extends StatelessWidget {
  const FastingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final sched = s.currentSchedule();
    final session = s.activeSession;

    return Scaffold(
      appBar: PersianAppBar(
        title: 'فست من',
        subtitle: session == null
            ? 'برنامه ${sched.labelFa} — پنجره غذا خوردن ${Fmt.n(sched.eatingHours)} ساعته'
            : session.status == SessionStatus.paused
            ? 'متوقف شده — هر وقت خواستی ادامه بده'
            : 'در حال فست',
      ),
      body: ConceptBackdrop(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            if (session == null)
              _startView(context, s, sched)
            else
              _runningView(context, s, session),
            const SizedBox(height: 16),
            const DecorDivider(label: 'تقویم فست'),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ساعت‌های فست این هفته',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  _weekStrip(context, s),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppImage('herbal_tea_glass', height: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'در فست: آب، چای بدون قند و دمنوش آزاد است. '
                      '${CheckIn.safetyMessageFa}',
                      style: const TextStyle(fontSize: 12, height: 1.7),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _startView(BuildContext context, AppState s, FastingSchedule sched) {
    final recommended = s.nextFastHours;
    final usesGentleProgression = recommended < sched.fastHours;
    return SoftCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const AppImage('fasting_start_phases_clock', height: 160),
          const SizedBox(height: 10),
          Text(
            'برنامه: ${sched.labelFa}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'پنجره غذا خوردن ${Fmt.n(sched.eatingHours)} ساعته',
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.secondaryText(context),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'پیشنهاد ملایم امروز: ${Fmt.n(recommended)} ساعت فست',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppTheme.teal,
            ),
          ),
          if (usesGentleProgression)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'هدف انتخابی تو ${Fmt.n(sched.fastHours)} ساعت است؛ با افزایش تدریجی جلو می‌رویم.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.secondaryText(context),
                ),
              ),
            ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                Motion.medium();
                s.startFast(targetHoursOverride: recommended);
              },
              icon: const Icon(Icons.play_arrow),
              label: const Text('شروع فست پیشنهادی'),
            ),
          ),
          if (usesGentleProgression)
            TextButton(
              onPressed: () =>
                  s.startFast(targetHoursOverride: sched.fastHours),
              child: const Text('شروع مستقیم برنامه انتخابی'),
            ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.center,
            child: TextButton(
              onPressed: () {
                Motion.selection();
                _pickSchedule(context, s);
              },
              child: const Text('تغییر برنامه فست'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _runningView(
    BuildContext context,
    AppState s,
    FastingSession session,
  ) {
    final elapsed = session.elapsedAt(s.now.toUtc());
    final remaining = session.remainingAt(s.now.toUtc());
    final targetMin = (session.targetHours * 60).round();
    final progress = (elapsed.inSeconds / (targetMin * 60)).clamp(0.0, 1.0);
    final done = session.reachedGoalAt(s.now.toUtc());
    final over = session.overExtendedAt(s.now.toUtc());
    // Unlocked cosmetic timer theme (spec §7); null → app default accent.
    final themeArgb = activeTimerThemeColor(s.data.activeTimerThemeId);

    return Column(
      children: [
        SoftCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(
                done ? 'به هدف رسیدی 🎉' : 'در حال فست',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.teal,
                ),
              ),
              if (done) ...[
                const SizedBox(height: 8),
                const AppImage('fasting_end_sunrise_crescent', height: 104),
              ],
              const SizedBox(height: 16),
              ProgressRing(
                value: progress,
                color: done
                    ? AppTheme.gold
                    : themeArgb == null
                        ? null
                        : Color(themeArgb),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      Fmt.clock(elapsed),
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      done
                          ? (over ? 'بیش از برنامه — زودتر نباش!' : 'تمام شد')
                          : '${Fmt.clock(remaining)} تا پایان',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.secondaryText(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Motion.selection();
                      if (session.status == SessionStatus.paused) {
                        s.resumeFast();
                      } else {
                        s.pauseFast();
                      }
                    },
                    icon: Icon(
                      session.status == SessionStatus.paused
                          ? Icons.play_arrow
                          : Icons.pause,
                    ),
                    label: Text(
                      session.status == SessionStatus.paused
                          ? 'ادامه'
                          : 'توقف موقت',
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.saffron,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Motion.light();
                      _endFast(context, s, session, done);
                    },
                    icon: const Icon(Icons.stop),
                    label: const Text('پایان فست'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  Motion.selection();
                  _correct(context, s);
                },
                child: const Text('اصلاح زمان فست'),
              ),
            ],
          ),
        ),
        if (over)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.gold.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.gold.withValues(alpha: 0.5)),
            ),
            child: const Text(
              'ما فست طولانی‌تر از برنامه را پاداش نمی‌دهیم؛ به بدنت رحم کن و '
              'وقتش وعده‌ات را بخور.',
              style: TextStyle(fontSize: 13, height: 1.6),
            ),
          ),
      ],
    );
  }

  void _endFast(
    BuildContext context,
    AppState s,
    FastingSession session,
    bool done,
  ) async {
    String? earlyReason;
    if (!done) {
      earlyReason = await _askEarlyReason(context);
    }
    if (!context.mounted) return;
    final checkIn = await pushScoped<CheckIn>(
      context,
      const FastCheckinScreen(),
    );
    if (checkIn == null) return;
    await s.stopFast(
      checkIn: checkIn,
      endedEarly: !done,
      endReasonFa: earlyReason,
    );
    if (!context.mounted) return;
    if (done) Celebration.burst(context, count: 110);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: done ? AppTheme.emerald : null,
        duration: const Duration(milliseconds: 2600),
        content: Text(
          done
              ? 'عالی! فست کامل شد و ${Fmt.n(15)} امتیاز گرفتی. 🎉'
              : 'فست ثبت شد. مهم تداوم و راحتی خودته، نه کامل‌بودن.',
        ),
      ),
    );
    if (checkIn.concerning && context.mounted) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('مراقب خودت باش'),
          content: const Text(
            '${CheckIn.safetyMessageFa}\n\n'
            '${SafetyCopy.notice}',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('باشه'),
            ),
          ],
        ),
      );
    }
  }

  Future<String?> _askEarlyReason(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'چرا زودتر تموم کردی؟ (بدون قضاوت — فقط برای خودت)',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            for (final r in const [
              'گرسنه بودم',
              'سردرد یا ضعف داشتم',
              'مهمونی/دعوت بود',
              'انرژی لازم داشتم',
              'حوصله‌اش نبود — اشکالی نداره',
            ])
              ListTile(title: Text(r), onTap: () => Navigator.of(ctx).pop(r)),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  void _correct(BuildContext context, AppState s) async {
    final m = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('اصلاح زمان'),
        children: [
          for (final opt in [
            ('۱۵ دقیقه بیشتر', 15),
            ('۳۰ دقیقه بیشتر', 30),
            ('۱۵ دقیقه کمتر', -15),
            ('۳۰ دقیقه کمتر', -30),
          ])
            ListTile(
              title: Text(opt.$1),
              onTap: () => Navigator.pop(ctx, opt.$2),
            ),
        ],
      ),
    );
    if (m != null) await s.correctFastTime(deltaMinutes: m);
  }

  Widget _weekStrip(BuildContext context, AppState s) {
    final today = JalaliDate.today();
    final sat = today.saturdayOfWeek;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          _dayDot(
            context,
            sat.addDays(i),
            _completedOn(s, sat.addDays(i).key),
            sat.addDays(i) == today,
          ),
      ],
    );
  }

  bool _completedOn(AppState s, String key) =>
      s.data.history.any((h) => h.dateKey == key && h.completed);

  Widget _dayDot(BuildContext context, JalaliDate? d, bool done, bool today) {
    final label = const ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
    final idx = d?.weekday ?? 0;
    return Column(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done
                ? AppTheme.emerald
                : today
                ? AppTheme.goldLight.withValues(alpha: 0.4)
                : Colors.transparent,
            border: Border.all(
              color: done ? AppTheme.emerald : AppTheme.subtleBorder(context),
            ),
          ),
          child: done
              ? const Icon(Icons.check, color: Colors.white, size: 18)
              : null,
        ),
        const SizedBox(height: 4),
        Text(label[idx], style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  void _pickSchedule(BuildContext context, AppState s) async {
    final sched = await showModalBottomSheet<FastingSchedule>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'انتخاب برنامه فست',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
            ...[
              for (final p in FastingSchedule.presets)
                ListTile(
                  title: Text(p.labelFa),
                  onTap: () => Navigator.pop(ctx, p),
                ),
            ],
          ],
        ),
      ),
    );
    if (sched != null) {
      final maxHours = s.data.profile.screening.maxSafeFastHours();
      if (sched.fastHours > maxHours) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'به‌دلیل شرایط سلامت، حداکثر ${Fmt.n(maxHours)} ساعت.',
              ),
            ),
          );
        }
        return;
      }
      await s.setSchedule(sched.id);
    }
  }
}
