/// «روند پیشرفت» + «اندازه‌های بدن» (spec screens 22–23). Weight chart with
/// Jalali axis, simple custom paint (no chart package → smaller APK, offline).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import '../widgets/garden_stage_artwork.dart';
import 'report_screen.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final weights = s.data.weights;
    return Scaffold(
      appBar: PersianAppBar(
        title: 'روند پیشرفت',
        subtitle: 'مسیرت را با ثبت‌های خودت مرور کن',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_progress',
        decorationAsset: 'page_decor_growth',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _JourneyOverview(state: s),
            const SizedBox(height: 12),
            _RecentActivity(state: s),
            const SizedBox(height: 12),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionHeading(
                    title: 'وزن (۳۰ ثبت اخیر)',
                    subtitle: 'خط مسیر، از وزن‌های ثبت‌شده‌ی تو',
                    icon: Icons.show_chart_rounded,
                  ),
                  const SizedBox(height: 12),
                  _WeightChart(weights: weights),
                  if (weights.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'آخرین: ${Fmt.n(weights.last.kg.toStringAsFixed(1))} کیلوگرم',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  for (final w in weights.reversed.take(4))
                    InkWell(
                      onTap: () => _editWeightEntry(context, s, w),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: _HistoryLine(
                          title: '${Fmt.n(w.kg.toStringAsFixed(1))} کیلوگرم',
                          detail: JalaliDate.fromKey(w.dateKey).shortFa,
                          icon: Icons.scale_outlined,
                          trailing: Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: AppTheme.tertiaryText(context),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _GardenGrowth(state: s),
            const SizedBox(height: 10),
            const _MeasurementsCard(),
            const SizedBox(height: 10),
            _ResponsiveTiles(
              children: [
                SoftCard(
                  onTap: () => _addWeight(context, s),
                  child: const Column(
                    children: [
                      Icon(Icons.scale_outlined, color: AppTheme.emerald),
                      SizedBox(height: 6),
                      Text('ثبت وزن', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                SoftCard(
                  onTap: () => _measurements(context, s),
                  child: const Column(
                    children: [
                      Icon(Icons.straighten, color: AppTheme.cobalt),
                      SizedBox(height: 6),
                      Text('اندازه‌های بدن', style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SoftCard(
              onTap: () => pushScoped(context, const ReportScreen()),
              child: Row(
                children: [
                  const AppImage(
                    'macro_nutrition_symbols',
                    height: 76,
                    width: 76,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'گزارش امروز',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Icon(Icons.chevron_left),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _SectionHeading(
                    title: 'پیشرفت فست',
                    subtitle: 'خلاصه‌ی فست‌هایی که ثبت کرده‌ای',
                    icon: Icons.timelapse_rounded,
                  ),
                  const SizedBox(height: 10),
                  _ResponsiveTiles(
                    regularColumns: 3,
                    children: [
                      _ProgressStat(
                        label: 'فست کامل',
                        value: Fmt.n(s.completedFastCount),
                        icon: Icons.check_circle_outline,
                      ),
                      _ProgressStat(
                        label: 'زنجیره فعلی',
                        value: '${Fmt.n(s.currentFastStreak)} روز',
                        icon: Icons.local_fire_department_outlined,
                      ),
                      _ProgressStat(
                        label: 'موفقیت',
                        value:
                            '${Fmt.n((s.fastCompletionRate * 100).round())}٪',
                        icon: Icons.insights_outlined,
                      ),
                    ],
                  ),
                  if (s.bestFastStreak > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'بهترین زنجیره ثبت‌شده: ${Fmt.n(s.bestFastStreak)} روز',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.secondaryText(context),
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Icon(
                          Icons.ac_unit,
                          size: 14,
                          color: AppTheme.secondaryText(context),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'فریز زنجیره: ${Fmt.n(s.availableFreezes)} '
                            'موجودی — روز جاافتاده را جبران می‌کند (هر ۷ فست '
                            'کامل یا هفته‌ی منظم ثبت غذا، یک فریز)',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.secondaryText(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'خلاصه فست‌ها',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  if (s.data.history.isEmpty)
                    const Text(
                      'هنوز فستی ثبت نشده.',
                      style: TextStyle(fontSize: 13),
                    )
                  else
                    for (final h in s.data.history.reversed.take(6))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: _HistoryLine(
                          title:
                              '${Fmt.n(h.actualHours.toStringAsFixed(1))} / ${Fmt.n(h.targetHours)} ساعت',
                          detail:
                              '${JalaliDate.fromKey(h.dateKey).shortFa} · ${h.completed ? 'کامل‌شده' : 'پایان زودتر'}',
                          icon: h.completed
                              ? Icons.check_circle_outline
                              : Icons.timelapse,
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

  void _addWeight(BuildContext context, AppState s) async {
    final c = TextEditingController(
      text: s.data.profile.body.weightKg.toString(),
    );
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('وزن جدید (کیلوگرم)'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('ثبت'),
          ),
        ],
      ),
    );
    final kg = double.tryParse(v ?? '');
    if (kg != null && kg > 20 && kg < 400) await s.updateWeight(kg);
  }

  /// Edit or delete an existing weight entry (tap a row in the weight card).
  Future<void> _editWeightEntry(
    BuildContext context,
    AppState s,
    WeightEntry w,
  ) async {
    final c = TextEditingController(text: w.kg.toString());
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ویرایش وزن (کیلوگرم)'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppTheme.saffron),
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: const Text('حذف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
    if (action == 'delete') {
      await s.deleteWeight(w.dateKey);
    } else if (action == 'save') {
      final kg = double.tryParse(c.text);
      if (kg != null && kg > 20 && kg < 400) await s.editWeight(w.dateKey, kg);
    }
  }

  void _measurements(BuildContext context, AppState s) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => AppScope(state: s, child: const _MeasurementSheet()),
    );
  }
}

class _JourneyOverview extends StatelessWidget {
  const _JourneyOverview({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => SoftCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          child: LayoutBuilder(
            builder: (context, constraints) => AppImage(
              'persian_progress_path_v1',
              key: const ValueKey('progress-garden-scene'),
              height: (constraints.maxWidth * .6).clamp(180.0, 240.0),
              width: double.infinity,
              fit: BoxFit.cover,
              cacheWidth: 1080,
              fallback: const AppImage(
                'progress_path_plant_steps',
                height: 180,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'داستان مسیر تو',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'مسیر پیشرفت تو',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 7),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _JourneyChip(
                    icon: Icons.scale_outlined,
                    label: '${Fmt.n(state.data.weights.length)} ثبت وزن',
                  ),
                  _JourneyChip(
                    icon: Icons.straighten_outlined,
                    label:
                        '${Fmt.n(state.data.measurements.length)} اندازه‌گیری',
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _JourneyChip extends StatelessWidget {
  const _JourneyChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _GardenGrowth extends StatelessWidget {
  const _GardenGrowth({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final stage = state.gardenStage;
    final full = stage == 5;
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'باغِ عادت‌های تو',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          'مرحله ${Fmt.n(stage + 1)} از ${Fmt.n(6)}',
          key: const ValueKey('progress-garden-stage'),
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${Fmt.n(state.xp)} امتیاز تجربه',
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.secondaryText(context),
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          label: full
              ? 'هر شش مرحله‌ی باغ باز شده'
              : '${Fmt.n(150 - state.xp % 150)} امتیاز تا مرحله بعد',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: full ? 1 : state.xp % 150 / 150,
              minHeight: 7,
              color: AppTheme.gold,
              backgroundColor: AppTheme.gold.withValues(alpha: .12),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          full
              ? 'هر شش مرحله‌ی باغ باز شده است.'
              : '${Fmt.n(150 - state.xp % 150)} امتیاز تا مرحله‌ی بعد',
          style: TextStyle(
            fontSize: 11,
            color: AppTheme.secondaryText(context),
          ),
        ),
      ],
    );
    return SoftCard(
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final stack =
                  constraints.maxWidth < 300 ||
                  MediaQuery.textScalerOf(context).scale(16) > 22;
              final image = GardenStageArtwork(
                stage: stage,
                key: const ValueKey('progress-current-garden'),
                height: 150,
                width: stack ? double.infinity : 140,
              );
              return stack
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [image, const SizedBox(height: 10), details],
                    )
                  : Row(
                      children: [
                        image,
                        const SizedBox(width: 16),
                        Expanded(child: details),
                      ],
                    );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (var index = 0; index < 6; index++) ...[
                if (index > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: index <= stage
                          ? Theme.of(context).colorScheme.primary
                          : AppTheme.subtleBorder(context),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'رشد این باغ با امتیازِ فعالیت‌های ثبت‌شده همراه است.',
            style: TextStyle(
              fontSize: 11,
              height: 1.6,
              color: AppTheme.secondaryText(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    required this.icon,
  });
  final String title, subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          icon,
          size: 22,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                height: 1.6,
                color: AppTheme.secondaryText(context),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _ResponsiveTiles extends StatelessWidget {
  const _ResponsiveTiles({required this.children, this.regularColumns = 2});
  final List<Widget> children;
  final int regularColumns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
      final columns = largeText
          ? (constraints.maxWidth >= 340 ? 2 : 1)
          : regularColumns;
      final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class _HistoryLine extends StatelessWidget {
  const _HistoryLine({
    required this.title,
    required this.detail,
    required this.icon,
    this.trailing,
  });
  final String title, detail;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            icon,
            size: 17,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                detail,
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.secondaryText(context),
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    ),
  );
}

/// A rolling seven-day view of actual meal records, including today.
class _RecentActivity extends StatelessWidget {
  const _RecentActivity({required this.state});
  final AppState state;
  static const _shortWeekdays = ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

  void _showDay(BuildContext context, JalaliDate day) {
    final meals = state.data.mealsFor(day.key);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                day.longFa,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                '${Fmt.n(meals.length)} وعده ثبت‌شده',
                style: TextStyle(color: AppTheme.secondaryText(context)),
              ),
              const SizedBox(height: 15),
              if (meals.isEmpty)
                const Text('در این روز غذایی ثبت نشده.')
              else
                for (final meal in meals.take(4))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.restaurant_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: Text(meal.type.labelFa),
                    subtitle: Text(
                      meal.items.map((item) => item.nameFa).join('، '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              if (meals.length > 4)
                Text(
                  'و ${Fmt.n(meals.length - 4)} وعده دیگر در این روز',
                  style: TextStyle(color: AppTheme.secondaryText(context)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = JalaliDate.fromDateTime(state.now);
    final days = List.generate(7, (index) => today.addDays(index - 6));
    final counts = <String, int>{};
    for (final meal in state.data.meals) {
      counts.update(meal.dateKey, (count) => count + 1, ifAbsent: () => 1);
    }
    final activeDays = days.where((day) => (counts[day.key] ?? 0) > 0).length;
    final mealCount = days.fold(
      0,
      (count, day) => count + (counts[day.key] ?? 0),
    );
    final tint = Theme.of(context).colorScheme.primary;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'ریتم هفت روز اخیر',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${Fmt.n(activeDays)} از ${Fmt.n(7)} روز',
                  key: const ValueKey('activity-active-days'),
                  style: TextStyle(
                    color: tint,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${Fmt.n(mealCount)} وعده ثبت‌شده · برای مرور، یک روز را لمس کن',
            key: const ValueKey('activity-meal-count'),
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.secondaryText(context),
              height: 1.6,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var index = 0; index < days.length; index++) ...[
                if (index > 0) const SizedBox(width: 5),
                Expanded(
                  child: _ActivityDay(
                    day: days[index],
                    count: counts[days[index].key] ?? 0,
                    weekday: _shortWeekdays[days[index].weekday],
                    isToday: index == 6,
                    onTap: () => _showDay(context, days[index]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _ActivityDay extends StatelessWidget {
  const _ActivityDay({
    required this.day,
    required this.count,
    required this.weekday,
    required this.isToday,
    required this.onTap,
  });
  final JalaliDate day;
  final int count;
  final String weekday;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = Theme.of(context).colorScheme.primary;
    final active = count > 0;
    final label =
        '${day.longFa}، ${Fmt.n(count)} وعده ثبت‌شده'
        '${isToday ? '، امروز' : ''}';
    return Semantics(
      label: label,
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('activity-${day.key}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Column(
                children: [
                  Text(
                    weekday,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 5),
                  AnimatedContainer(
                    height: 42,
                    width: double.infinity,
                    alignment: Alignment.center,
                    duration: Motion.reduced(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    curve: Curves.easeOut,
                    decoration: BoxDecoration(
                      color: active ? tint : tint.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isToday ? tint : tint.withValues(alpha: 0.06),
                        width: isToday ? 1.5 : 0.8,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        Fmt.n(day.day),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? Theme.of(context).colorScheme.onPrimary
                              : AppTheme.secondaryText(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    active ? Fmt.n(count) : '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressStat extends StatelessWidget {
  const _ProgressStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: .05),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppTheme.subtleBorder(context)),
    ),
    child: Column(
      children: [
        Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 7),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            color: AppTheme.secondaryText(context),
          ),
        ),
      ],
    ),
  );
}

/// Body-measurements history card (spec screen 23): per-metric trend chart,
/// latest values, waist-to-hip index and a short history. The measurements
/// are entered through [_MeasurementSheet]; this card finally gives them a
/// read side.
class _MeasurementsCard extends StatefulWidget {
  const _MeasurementsCard();
  @override
  State<_MeasurementsCard> createState() => _MeasurementsCardState();
}

class _MeasurementsCardState extends State<_MeasurementsCard> {
  static final _metrics =
      <({String labelFa, double? Function(BodyMeasurement) value})>[
        (labelFa: 'شکم', value: (m) => m.waistCm),
        (labelFa: 'باسن', value: (m) => m.hipCm),
        (labelFa: 'گردن', value: (m) => m.neckCm),
        (labelFa: 'بازو', value: (m) => m.armCm),
      ];
  int _selected = 0;

  void _openSheet() {
    final state = AppScope.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) =>
          AppScope(state: state, child: const _MeasurementSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final all = s.measurementsSorted;
    final latest = s.latestMeasurement;
    final metric = _metrics[_selected];
    final series = [
      for (final m in all)
        if (metric.value(m) != null) metric.value(m)!,
    ];
    final waist = latest?.waistCm;
    final hip = latest?.hipCm;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text(
                'اندازه‌های بدن (سانتی‌متر)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              TextButton.icon(
                onPressed: _openSheet,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('ثبت اندازه'),
              ),
            ],
          ),
          if (all.isEmpty)
            const Text(
              'هنوز اندازه‌ای ثبت نشده — دور شکم، باسن، گردن و بازو را '
              'می‌توانید در یک ردیف ثبت کنید.',
              style: TextStyle(fontSize: 13, height: 1.7),
            )
          else ...[
            _ResponsiveTiles(
              regularColumns: 2,
              children: [
                for (final m in _metrics)
                  _ProgressStat(
                    label: m.labelFa,
                    value: latest != null && m.value(latest) != null
                        ? Fmt.n(m.value(latest)!.toStringAsFixed(1))
                        : '—',
                    icon: Icons.straighten_outlined,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final (i, m) in _metrics.indexed)
                  ChoiceChip(
                    label: Text(
                      m.labelFa,
                      style: const TextStyle(fontSize: 12),
                    ),
                    selected: _selected == i,
                    onSelected: (_) => setState(() => _selected = i),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 130,
              width: double.infinity,
              child: CustomPaint(
                painter: _LineChartPainter(
                  values: series,
                  color: AppTheme.cobalt,
                  emptyMessageFa:
                      'برای «${metric.labelFa}» حداقل دو ثبت لازم است',
                ),
              ),
            ),
            if (waist != null && hip != null && hip > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'نسبت کمر به باسن: ${Fmt.n((waist / hip).toStringAsFixed(2))}'
                  ' — یک شاخص کلی است، نه تشخیص.',
                  style: const TextStyle(fontSize: 12, height: 1.7),
                ),
              ),
            const SizedBox(height: 8),
            for (final m in all.reversed.take(5))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: _HistoryLine(
                  title: [
                    if (m.waistCm != null)
                      'شکم ${Fmt.n(m.waistCm!.toStringAsFixed(1))}',
                    if (m.hipCm != null)
                      'باسن ${Fmt.n(m.hipCm!.toStringAsFixed(1))}',
                    if (m.neckCm != null)
                      'گردن ${Fmt.n(m.neckCm!.toStringAsFixed(1))}',
                    if (m.armCm != null)
                      'بازو ${Fmt.n(m.armCm!.toStringAsFixed(1))}',
                  ].join(' • '),
                  detail: JalaliDate.fromKey(m.dateKey).shortFa,
                  icon: Icons.straighten_outlined,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _MeasurementSheet extends StatefulWidget {
  const _MeasurementSheet();
  @override
  State<_MeasurementSheet> createState() => _MeasurementSheetState();
}

class _MeasurementSheetState extends State<_MeasurementSheet> {
  final _waist = TextEditingController();
  final _hip = TextEditingController();
  final _neck = TextEditingController();
  final _arm = TextEditingController();

  @override
  void dispose() {
    _waist.dispose();
    _hip.dispose();
    _neck.dispose();
    _arm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'اندازه‌های بدن (سانتی‌متر)',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const AppImage('leaf_person_silhouette', height: 130),
            TextField(
              controller: _waist,
              decoration: const InputDecoration(labelText: 'دور شکم'),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: _hip,
              decoration: const InputDecoration(labelText: 'دور باسن'),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: _neck,
              decoration: const InputDecoration(labelText: 'گردن'),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: _arm,
              decoration: const InputDecoration(labelText: 'بازو'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  await AppScope.of(context).addMeasurement(
                    BodyMeasurement(
                      dateKey: todayKey(),
                      waistCm: double.tryParse(_waist.text),
                      hipCm: double.tryParse(_hip.text),
                      neckCm: double.tryParse(_neck.text),
                      armCm: double.tryParse(_arm.text),
                    ),
                  );
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('ذخیره'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.weights});
  final List<WeightEntry> weights;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 160,
      width: double.infinity,
      child: CustomPaint(
        painter: _LineChartPainter(
          values: weights.map((e) => e.kg).toList(),
          color: Theme.of(context).colorScheme.primary,
          emptyMessageFa: 'حداقل دو ثبت وزن لازم است',
        ),
      ),
    );
  }
}

/// Shared trend painter for weight and body-measurement series. Draws the
/// last 30 values with an area fill and a leading dot.
class _LineChartPainter extends CustomPainter {
  _LineChartPainter({
    required this.values,
    required this.color,
    required this.emptyMessageFa,
  });
  final List<double> values;
  final Color color;
  final String emptyMessageFa;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) {
      final tp = TextPainter(textDirection: TextDirection.rtl);
      tp.text = TextSpan(
        text: emptyMessageFa,
        style: TextStyle(color: color.withValues(alpha: 0.5), fontSize: 12),
      );
      tp.layout();
      tp.paint(
        canvas,
        Offset(size.width / 2 - tp.width / 2, size.height / 2 - tp.height / 2),
      );
      return;
    }
    final recent = values.length > 30
        ? values.sublist(values.length - 30)
        : values;
    final minV = recent.reduce(math.min) - 1;
    final maxV = recent.reduce(math.max) + 1;
    final xStep = size.width / (recent.length - 1);
    double y(double v) =>
        size.height - (v - minV) / (maxV - minV) * size.height;

    final path = Path();
    for (var i = 0; i < recent.length; i++) {
      final pt = Offset(i * xStep, y(recent[i]));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.12));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      Offset(size.width, y(recent.last)),
      4,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_LineChartPainter old) => true;
}
