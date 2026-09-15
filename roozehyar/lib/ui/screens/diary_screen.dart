/// «دفترچه غذایی» — day picker + meals for the selected day (spec screen 9).
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/food/food.dart';
import '../motion.dart';
import '../widgets/common.dart';
import 'add_meal_screen.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});
  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  JalaliDate _day = JalaliDate.today();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final meals = s.data.mealsFor(_day.key);
    final total = meals.fold(Nutrients.zero, (a, m) => a + m.total);
    return Scaffold(
      appBar: AppBar(title: Text('دفترچه غذایی')),
      body: Column(
        children: [
          _dateStrip(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_day.longFa, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                Text('${Fmt.n((total.kcal).round())} کیلوکالری',
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.teal)),
              ],
            ),
          ),
          Expanded(
            child: meals.isEmpty
                ? EmptyState(
                    image: 'empty_meal_cloche',
                    text: 'برای این روز چیزی ثبت نشده.',
                    action: FilledButton.icon(
                      onPressed: () => pushScoped(context, const AddMealScreen()),
                      icon: const Icon(Icons.add),
                      label: const Text('ثبت غذا'),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (var mi = 0; mi < meals.length; mi++) ...[
                        FadeSlideIn(
                          index: mi,
                          dy: 14,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Dismissible(
                              key: ValueKey('meal-${meals[mi].uid}'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: AlignmentDirectional.centerEnd,
                                padding: const EdgeInsetsDirectional.only(end: 18),
                                decoration: BoxDecoration(
                                  color: AppTheme.saffron.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: const Icon(Icons.delete_outline,
                                    color: AppTheme.saffron),
                              ),
                              onDismissed: (_) {
                                Motion.medium();
                                s.removeMeal(meals[mi].uid);
                              },
                              child: SoftCard(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(meals[mi].type.labelFa,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700, color: AppTheme.emerald)),
                                        const Spacer(),
                                        AnimatedNumberText(
                                          value: meals[mi].total.kcal,
                                          builder: (context, k) => Text('${Fmt.n(k.round())} کیلوکالری',
                                              style: const TextStyle(fontWeight: FontWeight.w700)),
                                        ),
                                        IconButton(
                                            icon: const Icon(Icons.delete_outline,
                                                size: 18, color: Colors.black38),
                                            onPressed: () {
                                              Motion.medium();
                                              s.removeMeal(meals[mi].uid);
                                            }),
                                      ],
                                    ),
                                    for (final i in meals[mi].items)
                                      Padding(
                                        padding: const EdgeInsets.symmetric(vertical: 2),
                                        child: Row(
                                          children: [
                                            Text(i.nameFa, style: const TextStyle(fontSize: 13)),
                                            const Spacer(),
                                            Text('${Fmt.n(i.grams.round())} گرم · ${Fmt.n(i.nutrients.kcal.round())} کالری',
                                                style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 90),
                    ],
                  ),
          ),
        ],
      ),
      floatingActionButton: meals.isEmpty
          ? null
          : FloatingActionButton(
              heroTag: 'diary-add',
              backgroundColor: AppTheme.saffron,
              onPressed: () {
                Motion.light();
                pushScoped(context, const AddMealScreen());
              },
              child: const Icon(Icons.add, color: Colors.white),
            ),
    );
  }

  Widget _dateStrip(BuildContext context) {
    final start = _day.addDays(-6);
    final days = List.generate(13, (i) => start.addDays(i));
    return SizedBox(
      height: 78,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          for (final d in days)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _day = d),
                child: Container(
                  width: 58,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: d == _day
                        ? AppTheme.emerald
                        : Theme.of(context).cardColor,
                    border: Border.all(
                        color: d == _day ? AppTheme.emerald : AppTheme.goldLight),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(Fmt.n(d.day),
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: d == _day ? Colors.white : null)),
                      Text(d.weekdayName.substring(0, 2),
                          style: TextStyle(
                              fontSize: 11,
                              color: d == _day ? Colors.white70 : Colors.black54)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
