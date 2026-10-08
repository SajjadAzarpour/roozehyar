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
      distinctFoodGroups: groups.length,
    );
    final week = List.generate(
      7,
      (index) => JalaliDate.today().addDays(index - 6),
    );
    final weekTotals = [for (final date in week) s.data.totalsFor(date.key)];
    final loggedDays = weekTotals.where((value) => value.kcal > 0).length;
    final weekKcal = weekTotals.fold<double>(
      0,
      (sum, value) => sum + value.kcal,
    );
    final weekProtein = weekTotals.fold<double>(
      0,
      (sum, value) => sum + value.protein,
    );
    final weekWater = [
      for (final date in week) s.data.waterFor(date.key),
    ].fold<int>(0, (sum, value) => sum + value);
    final completedFasts = s.data.history
        .where((history) => week.any((date) => date.key == history.dateKey))
        .where((history) => history.completed)
        .length;
    return Scaffold(
      appBar: const PersianAppBar(
        title: 'گزارش امروز',
        subtitle: 'جمع‌بندی روزانه کالری و ماکروها',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_food',
        decorationAsset: 'page_decor_food',
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ConceptHero(
              asset: 'report_macro_ring_scene',
              title: 'گزارش امروز',
              subtitle: 'جمع‌بندی روزانه کالری و ماکروها',
              height: 290,
              center: Text(
                '${Fmt.n(meals.length.toString())} وعده ثبت شده',
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? AppTheme.goldLight
                      : AppTheme.emeraldDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              JalaliDate.today().longFa,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppTheme.emerald,
              ),
            ),
            const DecorDivider(),
            SoftCard(
              child: Column(
                children: [
                  MacroBar(
                    label: 'کالری',
                    value: total.kcal,
                    target: t.kcal,
                    color: AppTheme.saffron,
                    unit: '',
                  ),
                  const SizedBox(height: 8),
                  MacroBar(
                    label: 'پروتئین',
                    value: total.protein,
                    target: t.protein,
                    color: AppTheme.cobalt,
                  ),
                  const SizedBox(height: 8),
                  MacroBar(
                    label: 'چربی',
                    value: total.fat,
                    target: t.fat,
                    color: AppTheme.gold,
                  ),
                  const SizedBox(height: 8),
                  MacroBar(
                    label: 'کربو خالص',
                    value: total.netCarbs,
                    target: t.netCarbs,
                    color: AppTheme.teal,
                  ),
                  const SizedBox(height: 8),
                  MacroBar(
                    label: 'فیبر',
                    value: total.fiber,
                    target: t.fiber,
                    color: AppTheme.emerald,
                  ),
                  const SizedBox(height: 8),
                  MacroBar(
                    label: 'آب',
                    value: s.data.waterFor(day).toDouble(),
                    target: t.waterMl,
                    color: AppTheme.cobalt,
                    unit: ' میلی‌لیتر',
                  ),
                ],
              ),
            ),
            if (uncertain)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.blur_circular,
                      size: 16,
                      color: AppTheme.gold,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'برخی مقادیر تخمینی‌اند؛ اعداد را با خطای طبیعی بخوان.',
                        style: TextStyle(fontSize: 12),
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
                    'کیفیت رژیم امروز',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  if (quality.ok)
                    const Text(
                      '✅ امروزت هم تعادل داشت هم تنوع.',
                      style: TextStyle(fontSize: 13, height: 1.7),
                    )
                  else
                    for (final i in quality.issuesFa)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '• $i',
                          style: const TextStyle(fontSize: 13, height: 1.6),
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
                    'روند هفت روز اخیر',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _ReportStat(
                          label: 'روزهای ثبت‌شده',
                          value: '${Fmt.n(loggedDays)} از ۷',
                        ),
                      ),
                      Expanded(
                        child: _ReportStat(
                          label: 'میانگین کالری',
                          value: loggedDays == 0
                              ? '—'
                              : Fmt.n((weekKcal / loggedDays).round()),
                        ),
                      ),
                      Expanded(
                        child: _ReportStat(
                          label: 'فست کامل',
                          value: Fmt.n(completedFasts),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _ReportStat(
                    label: 'پروتئین هفته',
                    value: '${Fmt.n(weekProtein.round())} گرم',
                  ),
                  const SizedBox(height: 4),
                  _ReportStat(
                    label: 'آب هفته',
                    value: '${Fmt.n(weekWater)} میلی‌لیتر',
                  ),
                  const SizedBox(height: 10),
                  for (var index = 0; index < week.length; index++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 42,
                            child: Text(
                              week[index].weekdayName.substring(0, 2),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: LinearProgressIndicator(
                                minHeight: 7,
                                value: t.kcal <= 0
                                    ? 0
                                    : (weekTotals[index].kcal / t.kcal).clamp(
                                        0.0,
                                        1.0,
                                      ),
                                color: AppTheme.saffron,
                                backgroundColor: AppTheme.saffron.withValues(
                                  alpha: 0.14,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 46,
                            child: Text(
                              Fmt.n(weekTotals[index].kcal.round()),
                              textAlign: TextAlign.end,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const DecorDivider(label: 'وعده‌ها'),
            for (final m in meals)
              SoftCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Text(
                      m.type.labelFa,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        m.items.map((e) => e.nameFa).join('، '),
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.secondaryText(context),
                        ),
                      ),
                    ),
                    Text(
                      Fmt.n(m.total.kcal.round().toString()),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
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
      ),
    );
  }

  Future<void> _exportCsv(
    BuildContext context,
    AppState s,
    String day,
    Nutrients total,
  ) async {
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
      'roozehyar-report-${JalaliDate.fromKey(day).key}.csv',
      rows.join('\n'),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            file == null ? 'ذخیره ناموفق بود.' : 'فایل ذخیره شد: $file',
          ),
        ),
      );
    }
  }
}

class _ReportStat extends StatelessWidget {
  const _ReportStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(fontSize: 11, color: AppTheme.secondaryText(context)),
      ),
      const SizedBox(height: 2),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
    ],
  );
}

extension on MealItem {
  String dateCsv(String d) => d;
}
