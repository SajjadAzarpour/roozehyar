/// «دفترچه غذایی» — day picker + meals for the selected day (spec screen 9).
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/food/food.dart';
import '../../state/app_state.dart';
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

  Future<void> _deleteMeal(BuildContext context, AppState s, Meal meal) async {
    final removed = await s.removeMeal(meal.uid);
    if (!context.mounted || removed == null) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        content: Text('وعده ${meal.type.labelFa} حذف شد'),
        action: SnackBarAction(
          label: 'بازگردانی',
          onPressed: () => s.restoreMeal(removed),
        ),
      ),
    );
  }

  Widget _mealThumb(BuildContext context, AppState s, String foodId) {
    final image = s.foodById(foodId)?.image;
    if (image == null) {
      return SizedBox(
        height: 36,
        width: 36,
        child: Center(
          child: Icon(
            Icons.restaurant,
            size: 20,
            color: AppTheme.tertiaryText(context),
          ),
        ),
      );
    }
    return AppImage(
      image,
      height: 36,
      width: 36,
      cacheWidth: 108,
      fallback: Icon(
        Icons.restaurant,
        size: 20,
        color: AppTheme.tertiaryText(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final meals = s.data.mealsFor(_day.key);
    final total = meals.fold(Nutrients.zero, (a, m) => a + m.total);
    return Scaffold(
      appBar: PersianAppBar(
        title: 'دفترچه غذایی',
        subtitle: 'غذاهای امروز را ثبت و مرور کن',
      ),
      body: ConceptBackdrop(
        child: Column(
          children: [
            _dateStrip(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      _day.longFa,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${Fmt.n((total.kcal).round())} کیلوکالری',
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.teal,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: SoftCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ProgressRing(
                      size: 108,
                      stroke: 10,
                      value: s.targets.kcal <= 0
                          ? 0
                          : total.kcal / s.targets.kcal,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            Fmt.n(total.kcal.round()),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text('کالری', style: TextStyle(fontSize: 11)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'در مسیر بهتر شدن',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _DiaryMacroRow(
                            label: 'پروتئین',
                            value: total.protein,
                            target: s.targets.protein,
                            color: AppTheme.teal,
                          ),
                          const SizedBox(height: 6),
                          _DiaryMacroRow(
                            label: 'چربی',
                            value: total.fat,
                            target: s.targets.fat,
                            color: AppTheme.gold,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: meals.isEmpty
                  ? EmptyState(
                      image: 'empty_meal_cloche',
                      text: 'برای این روز چیزی ثبت نشده.',
                      action: FilledButton.icon(
                        onPressed: () => pushScoped(
                          context,
                          AddMealScreen(initialDateKey: _day.key),
                        ),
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
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 18,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.saffron.withValues(
                                      alpha: 0.16,
                                    ),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: const Icon(
                                    Icons.delete_outline,
                                    color: AppTheme.saffron,
                                  ),
                                ),
                                onDismissed: (_) {
                                  Motion.medium();
                                  _deleteMeal(context, s, meals[mi]);
                                },
                                child: SoftCard(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            meals[mi].type.labelFa,
                                            maxLines: 1,
                                            softWrap: false,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.emerald,
                                            ),
                                          ),
                                          Expanded(
                                            child: AnimatedNumberText(
                                              value: meals[mi].total.kcal,
                                              builder: (context, k) => Text(
                                                '${Fmt.n(k.round())} کیلوکالری',
                                                textAlign: TextAlign.end,
                                                maxLines: 1,
                                                softWrap: false,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            icon: Icon(
                                              Icons.edit_outlined,
                                              size: 18,
                                              color: AppTheme.tertiaryText(
                                                context,
                                              ),
                                            ),
                                            tooltip: 'ویرایش وعده',
                                            onPressed: () => pushScoped(
                                              context,
                                              AddMealScreen(
                                                editingMeal: meals[mi],
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            icon: Icon(
                                              Icons.delete_outline,
                                              size: 18,
                                              color: AppTheme.tertiaryText(
                                                context,
                                              ),
                                            ),
                                            tooltip: 'حذف وعده',
                                            onPressed: () {
                                              Motion.medium();
                                              _deleteMeal(
                                                context,
                                                s,
                                                meals[mi],
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                      for (final i in meals[mi].items)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 2,
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 2,
                                                ),
                                                child: _mealThumb(
                                                  context,
                                                  s,
                                                  i.foodId,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      i.nameFa,
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                      ),
                                                      maxLines: 2,
                                                      softWrap: true,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      '${Fmt.n(i.grams.round())} گرم · ${Fmt.n(i.nutrients.kcal.round())} کالری',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color:
                                                            AppTheme.secondaryText(
                                                              context,
                                                            ),
                                                      ),
                                                      maxLines: 1,
                                                      softWrap: false,
                                                      overflow:
                                                          TextOverflow.ellipsis,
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
      ),
      floatingActionButton: meals.isEmpty
          ? null
          : FloatingActionButton(
              heroTag: 'diary-add',
              backgroundColor: AppTheme.saffron,
              onPressed: () {
                Motion.light();
                pushScoped(context, AddMealScreen(initialDateKey: _day.key));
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
                      color: d == _day ? AppTheme.emerald : AppTheme.goldLight,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        Fmt.n(d.day),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: d == _day ? Colors.white : null,
                        ),
                      ),
                      Text(
                        d.weekdayName.substring(0, 2),
                        style: TextStyle(
                          fontSize: 11,
                          color: d == _day
                              ? Colors.white70
                              : AppTheme.secondaryText(context),
                        ),
                      ),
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

class _DiaryMacroRow extends StatelessWidget {
  const _DiaryMacroRow({
    required this.label,
    required this.value,
    required this.target,
    required this.color,
  });

  final String label;
  final double value;
  final double target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Row(
      children: [
        SizedBox(
          width: 52,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10),
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              minHeight: 7,
              value: ratio,
              color: color,
              backgroundColor: color.withValues(alpha: 0.14),
            ),
          ),
        ),
        const SizedBox(width: 5),
        SizedBox(
          width: 38,
          child: Text(
            Fmt.n(value.round()),
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
