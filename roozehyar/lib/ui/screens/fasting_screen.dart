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
        sceneAsset: 'page_scene_fasting',
        decorationAsset: 'page_decor_fasting',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            if (session == null)
              _startView(context, s, sched)
            else
              _runningView(context, s, session),
            const SizedBox(height: 20),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionHeading(
                    context,
                    icon: Icons.calendar_month_rounded,
                    title: 'تقویم فست',
                    subtitle: 'ساعت‌های فست این هفته',
                  ),
                  const SizedBox(height: 18),
                  _weekStrip(context, s),
                  const SizedBox(height: 14),
                  Text(
                    'هر روز یک فرصت تازه است؛ روزهای ثبت‌نشده هم بخشی از مسیرند.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.6,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                ],
              ),
            ),
            if (s.data.history.isNotEmpty) ...[
              const SizedBox(height: 14),
              _recentHistory(context, s),
            ],
            const SizedBox(height: 14),
            SoftCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppImage(
                    'herbal_tea_glass',
                    height: 68,
                    width: 68,
                    cacheWidth: 204,
                    fallback: Icon(Icons.spa_outlined, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'یک یادآوری مهربان',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'در فست: آب، چای بدون قند و دمنوش آزاد است. '
                          '${CheckIn.safetyMessageFa}',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.7,
                            color: AppTheme.secondaryText(context),
                          ),
                        ),
                      ],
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
    final recommended = s.nextFastHours.clamp(
      0.0,
      sched.fastHours.clamp(0.0, s.data.profile.screening.maxSafeFastHours()),
    );
    final usesGentleProgression = recommended < sched.fastHours;
    final projectedFinish = s.now.add(
      Duration(minutes: (recommended * 60).round()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FastingHero(
          center: _GardenReadout(
            icon: Icons.nights_stay_outlined,
            value: Fmt.n(recommended),
            label: 'ساعت فست پیشنهادی',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _HeroBadge(
                icon: Icons.nightlight_round,
                label: 'آماده یک شروع آرام',
              ),
              const SizedBox(height: 12),
              Text(
                'با ریتم خودت',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'پیشنهاد ملایم امروز: ${Fmt.n(recommended)} ساعت فست',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.7,
                  color: AppTheme.secondaryText(context),
                ),
              ),
              const SizedBox(height: 18),
              _planLane(context, recommended, sched.eatingHours),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _detailPair(
          context,
          _DetailTile(
            icon: Icons.tune_rounded,
            label: 'برنامه انتخابی',
            value: sched.labelFa,
            footnote: '${Fmt.n(sched.fastHours)} ساعت فست',
          ),
          _DetailTile(
            icon: Icons.wb_twilight_rounded,
            label: 'اگر الان شروع کنی',
            value: Fmt.timeOfDay(projectedFinish),
            footnote: _dateLabel(projectedFinish, s.now),
          ),
        ),
        const SizedBox(height: 14),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (usesGentleProgression) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.eco_outlined,
                      color: Theme.of(context).colorScheme.primary,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'هدف انتخابی تو ${Fmt.n(sched.fastHours)} ساعت است؛ با افزایش تدریجی جلو می‌رویم.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.7,
                          color: AppTheme.secondaryText(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              FilledButton.icon(
                onPressed: () {
                  s.startFast(targetHoursOverride: recommended);
                },
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('شروع فست پیشنهادی'),
              ),
              if (usesGentleProgression)
                TextButton(
                  onPressed: () =>
                      s.startFast(targetHoursOverride: sched.fastHours),
                  child: const Text('شروع مستقیم برنامه انتخابی'),
                ),
              TextButton.icon(
                onPressed: () {
                  Motion.selection();
                  _pickSchedule(context, s);
                },
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('تغییر برنامه فست'),
              ),
            ],
          ),
        ),
      ],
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
    final paused = session.status == SessionStatus.paused;
    final finishAt = s.now.add(remaining);
    final schedule = _sessionSchedule(s, session);
    // Unlocked cosmetic timer theme (spec §7); null → app default accent.
    final themeArgb = activeTimerThemeColor(s.data.activeTimerThemeId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FastingHero(
          center: _GardenReadout(
            icon: paused
                ? Icons.pause_rounded
                : done
                ? Icons.check_rounded
                : Icons.hourglass_bottom_rounded,
            value: Fmt.clock(elapsed),
            label: 'زمان سپری‌شده',
          ),
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _HeroBadge(
                      icon: paused
                          ? Icons.pause_circle_outline_rounded
                          : done
                          ? Icons.check_circle_outline_rounded
                          : Icons.nightlight_round,
                      label: paused
                          ? 'توقف موقت'
                          : done
                          ? 'به هدف رسیدی 🎉'
                          : 'در حال فست',
                    ),
                    _HeroBadge(
                      icon: Icons.flag_outlined,
                      label: 'هدف ${Fmt.n(session.targetHours)} ساعت',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  key: const ValueKey('fasting-live-progress'),
                  value: progress,
                  minHeight: 7,
                  color: done || themeArgb == null
                      ? Theme.of(context).colorScheme.primary
                      : Color(themeArgb),
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.10),
                  semanticsLabel: 'پیشرفت فست',
                  semanticsValue: '${Fmt.n((progress * 100).round())} درصد',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                paused
                    ? 'زمان‌سنج متوقف است؛ زمان توقف در فست حساب نمی‌شود.'
                    : done
                    ? (over
                          ? 'بیش از برنامه'
                          : 'تمام شد؛ زمان ثبت پایان فست است.')
                    : '${Fmt.n((progress * 100).round())}٪ از برنامه‌ات گذشته',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.secondaryText(context),
                  fontSize: 12,
                  height: 1.7,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _detailPair(
          context,
          _DetailTile(
            icon: Icons.timelapse_rounded,
            label: 'زمان باقی‌مانده',
            value: Fmt.clock(remaining),
            footnote: done ? 'به هدف رسیدی' : 'تا هدف برنامه',
          ),
          _DetailTile(
            icon: Icons.wb_twilight_rounded,
            label: 'پایان پیش‌بینی‌شده',
            value: paused ? 'پس از ادامه' : Fmt.timeOfDay(finishAt),
            footnote: paused
                ? 'با ادامه، ساعت تازه می‌شود'
                : done
                ? 'آماده پایان فست'
                : _dateLabel(finishAt, s.now),
          ),
        ),
        const SizedBox(height: 14),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sectionHeading(
                context,
                icon: Icons.auto_awesome_outlined,
                title: 'ریتم برنامه امروز',
                subtitle: 'برنامه ${schedule.labelFa}',
              ),
              const SizedBox(height: 18),
              _planLane(context, session.targetHours, schedule.eatingHours),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final pauseButton = OutlinedButton.icon(
                    onPressed: () {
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
                  );
                  final endButton = FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.saffron,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      if (!done) Motion.reveal();
                      _endFast(context, s, session, done);
                    },
                    icon: const Icon(Icons.stop),
                    label: const Text('پایان فست'),
                  );
                  final largeText =
                      MediaQuery.textScalerOf(context).scale(16) > 20;
                  if (constraints.maxWidth < 360 || largeText) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        pauseButton,
                        const SizedBox(height: 12),
                        endButton,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: pauseButton),
                      const SizedBox(width: 12),
                      Expanded(child: endButton),
                    ],
                  );
                },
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

  FastingSchedule _sessionSchedule(AppState s, FastingSession session) {
    for (final custom in s.data.profile.customSchedules) {
      if (custom.id == session.scheduleId) return custom;
    }
    return FastingSchedule.byId(session.scheduleId) ?? s.currentSchedule();
  }

  String _dateLabel(DateTime date, DateTime now) {
    final day = JalaliDate.fromDateTime(date);
    final today = JalaliDate.fromDateTime(now);
    if (day == today) return 'امروز · پایان پیشنهادی';
    if (day == today.addDays(1)) return 'فردا · پایان پیشنهادی';
    return '${Fmt.n(day.day)} ${day.monthName} · پایان پیشنهادی';
  }

  Widget _detailPair(BuildContext context, Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 340 ||
            MediaQuery.textScalerOf(context).scale(14) > 19) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 10), second],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: 10),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  Widget _sectionHeading(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                color: AppTheme.secondaryText(context),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _planLane(
    BuildContext context,
    double fastHours,
    double eatingHours, {
    bool onHero = false,
  }) {
    final textColor = onHero
        ? const Color(0xFFE2EDE6)
        : AppTheme.secondaryText(context);
    final total = fastHours + eatingHours;
    final ratio = total > 0 ? (fastHours / total).clamp(0.0, 1.0) : 0.5;
    final fastingColor = onHero
        ? const Color(0xFF76B9A4)
        : Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Row(
            children: [
              Expanded(
                flex: (ratio * 1000).round().clamp(1, 999),
                child: ColoredBox(
                  color: fastingColor,
                  child: const SizedBox(height: 7),
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                flex: ((1 - ratio) * 1000).round().clamp(1, 999),
                child: const ColoredBox(
                  color: AppTheme.goldLight,
                  child: SizedBox(height: 7),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            _LaneLabel(
              color: fastingColor,
              textColor: textColor,
              label: '${Fmt.n(fastHours)} ساعت فست',
            ),
            _LaneLabel(
              color: AppTheme.goldLight,
              textColor: textColor,
              label: 'پنجره غذا خوردن ${Fmt.n(eatingHours)} ساعته',
            ),
          ],
        ),
      ],
    );
  }

  Widget _recentHistory(BuildContext context, AppState s) {
    final recent = s.data.history.reversed.take(3).toList(growable: false);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionHeading(
            context,
            icon: Icons.history_rounded,
            title: 'آخرین ثبت‌ها',
            subtitle: 'مرور کوتاه مسیر خودت',
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < recent.length; i++) ...[
            if (i > 0) const Divider(height: 22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.07),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    recent[i].completed
                        ? Icons.check_rounded
                        : Icons.favorite_border_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 17,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        JalaliDate.fromKey(recent[i].dateKey).shortFa,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text(
                            Fmt.durationFa(
                              Duration(
                                minutes: (recent[i].actualHours * 60).round(),
                              ),
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            recent[i].completed
                                ? 'کامل شد'
                                : 'زودتر پایان یافت',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.secondaryText(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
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
      if (earlyReason == null) return;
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
    if (done) Celebration.burst(context, count: 110, sound: false);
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
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxWidth: 560,
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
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
    final today = JalaliDate.fromDateTime(s.now);
    final sat = today.saturdayOfWeek;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: _dayDot(
              context,
              sat.addDays(i),
              _completedOn(s, sat.addDays(i).key),
              sat.addDays(i) == today,
            ),
          ),
      ],
    );
  }

  bool _completedOn(AppState s, String key) =>
      s.data.history.any((h) => h.dateKey == key && h.completed);

  Widget _dayDot(BuildContext context, JalaliDate d, bool done, bool today) {
    final label = const ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];
    final idx = d.weekday;
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      label: '${d.longFa}، ${done ? 'فست کامل شده' : 'فست کامل ثبت نشده'}',
      selected: today,
      excludeSemantics: true,
      child: Column(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done
                  ? primary
                  : today
                  ? primary.withValues(alpha: 0.1)
                  : Colors.transparent,
              border: Border.all(
                color: done || today ? primary : AppTheme.subtleBorder(context),
                width: today ? 1.5 : 0.7,
              ),
            ),
            child: done
                ? Icon(
                    Icons.check,
                    color: Theme.of(context).colorScheme.onPrimary,
                    size: 18,
                  )
                : Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Text(
                          Fmt.n(d.day),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: today
                                ? FontWeight.w800
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 4),
          Text(
            label[idx],
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.secondaryText(context),
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              color: today ? primary : Colors.transparent,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }

  void _pickSchedule(BuildContext context, AppState s) async {
    final current = s.currentSchedule();
    final sched = await showModalBottomSheet<FastingSchedule>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxWidth: 560,
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'انتخاب برنامه فست',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                child: Text(
                  'برنامه‌ای را انتخاب کن که با روزت هماهنگ باشد؛ پیشنهاد ملایم روزانه جداگانه نمایش داده می‌شود.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.7,
                    color: AppTheme.secondaryText(ctx),
                  ),
                ),
              ),
              ...[
                for (final p in FastingSchedule.presets)
                  ListTile(
                    selected: p.id == current.id,
                    selectedTileColor: Theme.of(
                      ctx,
                    ).colorScheme.primary.withValues(alpha: 0.09),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    title: Text(p.labelFa),
                    subtitle: Text(
                      '${Fmt.n(p.fastHours.toInt())} ساعت فست · '
                      '${Fmt.n(p.eatingHours.toInt())} ساعت غذا خوردن',
                    ),
                    trailing: p.id == current.id
                        ? const Icon(Icons.check_circle_rounded)
                        : const Icon(Icons.circle_outlined),
                    onTap: () => Navigator.pop(ctx, p),
                  ),
              ],
            ],
          ),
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

/// The garden frames real data at ordinary text sizes. Accessible text sizes
/// keep the full illustration and move that same reading into the card below.
class _FastingHero extends StatelessWidget {
  const _FastingHero({required this.center, required this.child});

  final _GardenReadout center;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return FadeSlideIn(
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF182B24) : AppTheme.marble,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppTheme.gold.withValues(alpha: 0.24)),
          boxShadow: [
            BoxShadow(
              color: AppTheme.emeraldDark.withValues(alpha: dark ? 0.2 : 0.14),
              blurRadius: 22,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final height = (width / 1.08).clamp(220.0, 370.0);
                  final separate =
                      width < 300 ||
                      MediaQuery.textScalerOf(context).scale(14) > 19;
                  // The source is 3:2. Account for its centered cover crop so
                  // the timer stays inside the crescent's blank opening.
                  final paintedWidth = width > height * 1.5
                      ? width
                      : height * 1.5;
                  final paintedHeight = paintedWidth / 1.5;
                  final centerY =
                      paintedHeight * 0.43 - (paintedHeight - height) / 2;
                  final openingWidth = (paintedWidth * 0.31 - 24).clamp(
                    96.0,
                    250.0,
                  );
                  return Column(
                    children: [
                      SizedBox(
                        width: width,
                        height: height,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            AppImage(
                              'persian_fasting_garden_v1',
                              key: const ValueKey('fasting-garden-artwork'),
                              width: width,
                              height: height,
                              fit: BoxFit.cover,
                              cacheWidth:
                                  (paintedWidth *
                                          MediaQuery.devicePixelRatioOf(
                                            context,
                                          ))
                                      .clamp(600, 1536)
                                      .round(),
                              fallback: const Icon(
                                Icons.nights_stay_outlined,
                                size: 88,
                                color: AppTheme.emerald,
                              ),
                            ),
                            if (!separate)
                              Positioned(
                                left: (width - openingWidth) / 2,
                                top: centerY - height * 0.15,
                                width: openingWidth,
                                height: height * 0.30,
                                child: Center(child: center),
                              ),
                          ],
                        ),
                      ),
                      if (separate)
                        Padding(
                          key: const ValueKey('fasting-accessible-reading'),
                          padding: const EdgeInsets.fromLTRB(22, 20, 22, 0),
                          child: _GardenReadout(
                            icon: center.icon,
                            value: center.value,
                            label: center.label,
                            onArt: false,
                          ),
                        ),
                    ],
                  );
                },
              ),
              Padding(padding: const EdgeInsets.all(22), child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class _GardenReadout extends StatelessWidget {
  const _GardenReadout({
    required this.icon,
    required this.value,
    required this.label,
    this.onArt = true,
  });
  final IconData icon;
  final String value;
  final String label;
  final bool onArt;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label، $value',
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: onArt ? 18 : 22,
          color: onArt
              ? AppTheme.emeraldDark
              : Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            textDirection: TextDirection.ltr,
            maxLines: 1,
            style: TextStyle(
              fontSize: onArt ? 28 : 34,
              height: 1.2,
              fontWeight: FontWeight.w800,
              color: onArt
                  ? AppTheme.emeraldDark
                  : Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: onArt ? 11 : 13,
            color: onArt
                ? AppTheme.ink.withValues(alpha: 0.78)
                : AppTheme.secondaryText(context),
          ),
        ),
      ],
    ),
  );
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
      border: Border.all(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
      ),
      borderRadius: BorderRadius.circular(13),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ],
    ),
  );
}

class _DetailTile extends StatelessWidget {
  const _DetailTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.footnote,
  });

  final IconData icon;
  final String label;
  final String value;
  final String footnote;

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.secondaryText(context),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          footnote,
          style: TextStyle(
            fontSize: 10,
            height: 1.5,
            color: AppTheme.secondaryText(context),
          ),
        ),
      ],
    ),
  );
}

class _LaneLabel extends StatelessWidget {
  const _LaneLabel({
    required this.color,
    required this.textColor,
    required this.label,
  });

  final Color color;
  final Color textColor;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          label,
          style: TextStyle(fontSize: 11, height: 1.5, color: textColor),
        ),
      ),
    ],
  );
}
