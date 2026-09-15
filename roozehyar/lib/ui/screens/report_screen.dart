/// «گزارش امروز» — daily nutrition report with range/confidence display and
/// CSV export placeholder (local files only). (spec screen 18)
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/food/food.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/local_files.dart';

class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final day = todayKey();
    final meals = s.data.mealsFor(day);
    final total = meals.fold<Nutrients>(Nutrients.zero, (a, m) => a + m.total);
    final t = s.targets;
    final groups = <FoodGroup>{};
    var uncertain = false;
    for (final m in meals) {
      for (final i in m.items) {
        if (i.confidence != Confidence.high) uncertain = true;
        final f = s.foodById(i.foodId);
        if (f != null) groups.add(f.group);
      }
    }
    final quality = assessDayQuality(
        consumed: total,
        targets: t,
        distinctFoodGroups: groups.length);
    return Scaffold(
      appBar: AppBar(title: const Text('گزارش امروز')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(JalaliDate.today().longFa,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: AppTheme.emerald)),
          const DecorDivider(),
          SoftCard(
            child: Column(
              children: [
                MacroBar(label: 'کالری', value: total.kcal, target: t.kcal, color: AppTheme.saffron, unit: ''),
                const SizedBox(height: 8),
                MacroBar(label: 'پروتئین', value: total.protein, target: t.protein, color: AppTheme.cobalt),
                const SizedBox(height: 8),
                MacroBar(label: 'چربی', value: total.fat, target: t.fat, color: AppTheme.gold),
                const SizedBox(height: 8),
                MacroBar(label: 'کربو خالص', value: total.netCarbs, target: t.netCarbs, color: AppTheme.teal),
                const SizedBox(height: 8),
                MacroBar(label: 'فیبر', value: total.fiber, target: t.fiber, color: AppTheme.emerald),
                const SizedBox(height: 8),
                MacroBar(label: 'آب', value: s.data.waterFor(day).toDouble(), target: t.waterMl, color: AppTheme.cobalt, unit: ' میلی‌لیتر'),
              ],
            ),
          ),
          if (uncertain)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  const Icon(Icons.blur_circular, size: 16, color: AppTheme.gold),
                  const SizedBox(width: 6),
                  const Expanded(
                      child: Text(
                          'برخی مقادیر تخمینی‌اند؛ اعداد را با خطای طبیعی بخوان.',
                          style: TextStyle(fontSize: 12))),
                ],
              ),
            ),
          const SizedBox(height: 12),
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('کیفیت رژیم امروز',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (quality.ok)
                  const Text('✅ امروزت هم تعادل داشت هم تنوع.',
                      style: TextStyle(fontSize: 13, height: 1.7))
                else
                  for (final i in quality.issuesFa)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text('• $i',
                          style: const TextStyle(fontSize: 13, height: 1.6)),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const DecorDivider(label: 'وعده‌ها'),
          for (final m in meals)
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Text(m.type.labelFa,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text(
                          m.items.map((e) => e.nameFa).join('، '),
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black54))),
                  Text(Fmt.n(m.total.kcal.round().toString()),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _exportCsv(context, s, day, total),
            icon: const Icon(Icons.download),
            label: const Text('خروجی CSV (محلی)'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportCsv(
      BuildContext context, AppState s, String day, Nutrients total) async {
    final rows = <String>[
      'date,meal,food,grams,kcal,protein,fat,carbs,fiber',
      for (final m in s.data.mealsFor(day))
        for (final i in m.items)
          '${i.dateCsv(day)},${m.type.name},${i.nameFa},${i.grams.toStringAsFixed(0)},'
              '${i.nutrients.kcal.toStringAsFixed(0)},'
              '${i.nutrients.protein.toStringAsFixed(1)},'
              '${i.nutrients.fat.toStringAsFixed(1)},'
              '${i.nutrients.carbs.toStringAsFixed(1)},'
              '${i.nutrients.fiber.toStringAsFixed(1)}',
    ];
    final file = await saveLocalText(
        'roozehyar-report-${JalaliDate.fromKey(day).key}.csv', rows.join('\n'));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(file == null
              ? 'ذخیره ناموفق بود.'
              : 'فایل ذخیره شد: $file')));
    }
  }
}

extension on MealItem {
  String dateCsv(String d) => d;
}
