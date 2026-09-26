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
import '../widgets/common.dart';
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
        subtitle: 'تغییرات آهسته و پایدار، نه نوسان‌های سریع',
      ),
      body: ConceptBackdrop(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SoftCard(
              child: Row(
                children: [
                  AppImage(
                    'progress_path_scene',
                    height: 112,
                    width: 112,
                    cacheWidth: 336,
                    fallback: Icon(
                      Icons.show_chart,
                      size: 48,
                      color: AppTheme.teal,
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'هر قدم کوچک، بخشی از مسیر توست',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        height: 1.7,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'وزن (۳۰ ثبت اخیر)',
                    style: TextStyle(fontWeight: FontWeight.w700),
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
                        child: Row(
                          children: [
                            Text(
                              JalaliDate.fromKey(w.dateKey).shortFa,
                              style: const TextStyle(fontSize: 13),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${Fmt.n(w.kg.toStringAsFixed(1))} کیلوگرم',
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.edit_outlined,
                              size: 14,
                              color: AppTheme.tertiaryText(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const _MeasurementsCard(),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: SoftCard(
                    onTap: () => _addWeight(context, s),
                    child: const Column(
                      children: [
                        Icon(Icons.scale_outlined, color: AppTheme.emerald),
                        SizedBox(height: 6),
                        Text('ثبت وزن', style: TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SoftCard(
                    onTap: () => _measurements(context, s),
                    child: const Column(
                      children: [
                        Icon(Icons.straighten, color: AppTheme.cobalt),
                        SizedBox(height: 6),
                        Text('اندازه‌های بدن', style: TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SoftCard(
              onTap: () => pushScoped(context, const ReportScreen()),
              child: Row(
                children: [
                  const AppImage('macro_nutrition_symbols', height: 52),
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
                  const Text(
                    'پیشرفت فست',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ProgressStat(
                          label: 'فست کامل',
                          value: Fmt.n(s.completedFastCount),
                          icon: Icons.check_circle_outline,
                        ),
                      ),
                      Expanded(
                        child: _ProgressStat(
                          label: 'زنجیره فعلی',
                          value: '${Fmt.n(s.currentFastStreak)} روز',
                          icon: Icons.local_fire_department_outlined,
                        ),
                      ),
                      Expanded(
                        child: _ProgressStat(
                          label: 'موفقیت',
                          value:
                              '${Fmt.n((s.fastCompletionRate * 100).round())}٪',
                          icon: Icons.insights_outlined,
                        ),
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
                        child: Row(
                          children: [
                            Icon(
                              h.completed
                                  ? Icons.check_circle
                                  : Icons.timelapse,
                              size: 16,
                              color: h.completed
                                  ? AppTheme.emerald
                                  : AppTheme.tertiaryText(context),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              JalaliDate.fromKey(h.dateKey).shortFa,
                              style: const TextStyle(fontSize: 13),
                            ),
                            const Spacer(),
                            Text(
                              '${Fmt.n(h.actualHours.toStringAsFixed(1))} / ${Fmt.n(h.targetHours)} ساعت',
                              style: const TextStyle(fontSize: 13),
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
      builder: (ctx) => const _MeasurementSheet(),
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
  Widget build(BuildContext context) => Column(
    children: [
      Icon(icon, size: 20, color: AppTheme.teal),
      const SizedBox(height: 4),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      Text(
        label,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11, color: AppTheme.secondaryText(context)),
      ),
    ],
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
  static final _metrics = <({String labelFa, double? Function(BodyMeasurement) value})>[
    (labelFa: 'شکم', value: (m) => m.waistCm),
    (labelFa: 'باسن', value: (m) => m.hipCm),
    (labelFa: 'گردن', value: (m) => m.neckCm),
    (labelFa: 'بازو', value: (m) => m.armCm),
  ];
  int _selected = 0;

  void _openSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => const _MeasurementSheet(),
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
          Row(
            children: [
              const Expanded(
                child: Text(
                  'اندازه‌های بدن (سانتی‌متر)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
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
            Row(
              children: [
                for (final m in _metrics)
                  Expanded(
                    child: _ProgressStat(
                      label: m.labelFa,
                      value: latest != null && m.value(latest) != null
                          ? Fmt.n(m.value(latest)!.toStringAsFixed(1))
                          : '—',
                      icon: Icons.straighten_outlined,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final (i, m) in _metrics.indexed)
                  ChoiceChip(
                    label: Text(m.labelFa, style: const TextStyle(fontSize: 12)),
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
                  emptyMessageFa: 'برای «${metric.labelFa}» حداقل دو ثبت لازم است',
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
                child: Row(
                  children: [
                    Text(
                      JalaliDate.fromKey(m.dateKey).shortFa,
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        [
                          if (m.waistCm != null)
                            'شکم ${Fmt.n(m.waistCm!.toStringAsFixed(1))}',
                          if (m.hipCm != null)
                            'باسن ${Fmt.n(m.hipCm!.toStringAsFixed(1))}',
                          if (m.neckCm != null)
                            'گردن ${Fmt.n(m.neckCm!.toStringAsFixed(1))}',
                          if (m.armCm != null)
                            'بازو ${Fmt.n(m.armCm!.toStringAsFixed(1))}',
                        ].join(' • '),
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'اندازه‌های بدن (سانتی‌متر)',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const AppImage('leaf_person_silhouette', height: 90),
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
