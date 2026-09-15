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
      appBar: AppBar(title: const Text('روند پیشرفت')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('وزن (۹۰ روز اخیر)',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                _WeightChart(weights: weights),
                if (weights.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                        'آخرین: ${Fmt.n(weights.last.kg.toStringAsFixed(1))} کیلوگرم',
                        style: const TextStyle(fontSize: 13)),
                  ),
              ],
            ),
          ),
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
                    child: Text('گزارش امروز',
                        style: TextStyle(fontWeight: FontWeight.w700))),
                const Icon(Icons.chevron_left),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('خلاصه فست‌ها',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (s.data.history.isEmpty)
                  const Text('هنوز فستی ثبت نشده.',
                      style: TextStyle(fontSize: 13))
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
                                  : Colors.black38),
                          const SizedBox(width: 8),
                          Text(JalaliDate.fromKey(h.dateKey).shortFa,
                              style: const TextStyle(fontSize: 13)),
                          const Spacer(),
                          Text(
                              '${Fmt.n(h.actualHours.toStringAsFixed(1))} / ${Fmt.n(h.targetHours)} ساعت',
                              style: const TextStyle(fontSize: 13)),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _addWeight(BuildContext context, AppState s) async {
    final c = TextEditingController(
        text: s.data.profile.body.weightKg.toString());
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('وزن جدید (کیلوگرم)'),
        content: TextField(
            controller: c,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('ثبت')),
        ],
      ),
    );
    final kg = double.tryParse(v ?? '');
    if (kg != null && kg > 20 && kg < 400) await s.updateWeight(kg);
  }

  void _measurements(BuildContext context, AppState s) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => const _MeasurementSheet(),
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
          20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('اندازه‌های بدن (سانتی‌متر)',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const AppImage('leaf_person_silhouette', height: 90),
          TextField(controller: _waist, decoration: const InputDecoration(labelText: 'دور شکم'), keyboardType: TextInputType.number),
          TextField(controller: _hip, decoration: const InputDecoration(labelText: 'دور باسن'), keyboardType: TextInputType.number),
          TextField(controller: _neck, decoration: const InputDecoration(labelText: 'گردن'), keyboardType: TextInputType.number),
          TextField(controller: _arm, decoration: const InputDecoration(labelText: 'بازو'), keyboardType: TextInputType.number),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () async {
                await AppScope.of(context).addMeasurement(BodyMeasurement(
                  dateKey: todayKey(),
                  waistCm: double.tryParse(_waist.text),
                  hipCm: double.tryParse(_hip.text),
                  neckCm: double.tryParse(_neck.text),
                  armCm: double.tryParse(_arm.text),
                ));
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
        painter: _ChartPainter(weights, Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.entries, this.color);
  final List<WeightEntry> entries;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (entries.length < 2) {
      final tp = TextPainter(textDirection: TextDirection.rtl);
      tp.text = TextSpan(
          text: 'حداقل دو ثبت وزن لازم است',
          style: TextStyle(color: color.withValues(alpha: 0.5), fontSize: 12));
      tp.layout();
      tp.paint(canvas,
          Offset(size.width / 2 - tp.width / 2, size.height / 2 - tp.height / 2));
      return;
    }
    final recent = entries.length > 30 ? entries.sublist(entries.length - 30) : entries;
    final minV = recent.map((e) => e.kg).reduce(math.min) - 1;
    final maxV = recent.map((e) => e.kg).reduce(math.max) + 1;
    final xStep = size.width / (recent.length - 1);
    double y(double v) =>
        size.height - (v - minV) / (maxV - minV) * size.height;

    final path = Path();
    for (var i = 0; i < recent.length; i++) {
      final pt = Offset(i * xStep, y(recent[i].kg));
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
    canvas.drawPath(
        fill, Paint()..color = color.withValues(alpha: 0.12));
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round);
    final last = recent.last;
    canvas.drawCircle(Offset(size.width, y(last.kg)), 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}
