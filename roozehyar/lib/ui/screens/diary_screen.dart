/// «دفترچه غذایی» — an illustrated journal for the selected day.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../data/food_recipes.dart';
import '../../domain/food/food.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import '../widgets/food_artwork.dart';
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

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final meals = state.data.mealsFor(_day.key);
    final total = meals.fold(Nutrients.zero, (sum, meal) => sum + meal.total);
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      appBar: const PersianAppBar(
        title: 'دفترچه غذایی',
        subtitle: 'هر وعده، یک صفحه از روز تو',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_food',
        decorationAsset: 'page_decor_food',
        child: ListView(
          key: const ValueKey('diary-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 106),
          children: [
            _dateStrip(context),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _day.longFa,
                  style: TextStyle(
                    color: primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '${Fmt.n(meals.length)} وعده ثبت‌شده',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.secondaryText(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _daySummary(context, state, total),
            const SizedBox(height: 20),
            if (meals.isEmpty)
              EmptyState(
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
            else
              for (var i = 0; i < meals.length; i++)
                FadeSlideIn(
                  index: i,
                  dy: 14,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Dismissible(
                      key: ValueKey('meal-${meals[i].uid}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: AlignmentDirectional.centerEnd,
                        padding: const EdgeInsetsDirectional.only(end: 18),
                        decoration: BoxDecoration(
                          color: AppTheme.saffron.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Icon(
                          Icons.delete_outline,
                          color: AppTheme.saffron,
                        ),
                      ),
                      onDismissed: (_) {
                        _deleteMeal(context, state, meals[i]);
                      },
                      child: _mealCard(context, state, meals[i]),
                    ),
                  ),
                ),
          ],
        ),
      ),
      floatingActionButton: meals.isEmpty
          ? null
          : FloatingActionButton.extended(
              heroTag: 'diary-add',
              backgroundColor: primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              onPressed: () {
                pushScoped(context, AddMealScreen(initialDateKey: _day.key));
              },
              icon: const Icon(Icons.add),
              label: const Text('ثبت غذا'),
            ),
    );
  }

  Widget _daySummary(BuildContext context, AppState state, Nutrients total) {
    final colors = Theme.of(context).colorScheme;
    final ring = ProgressRing(
      size: 132,
      stroke: 9,
      value: state.targets.kcal <= 0 ? 0 : total.kcal / state.targets.kcal,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                Fmt.n(total.kcal.round()),
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  color: colors.primary,
                ),
              ),
            ),
          ),
          const Text('کالری', style: TextStyle(fontSize: 11)),
        ],
      ),
    );
    final macros = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'در مسیر بهتر شدن',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 4),
        Text(
          'انتخاب‌های تو، در یک نگاه',
          style: TextStyle(
            fontSize: 11,
            color: AppTheme.secondaryText(context),
          ),
        ),
        const SizedBox(height: 12),
        _DiaryMacroRow(
          label: 'پروتئین',
          value: total.protein,
          target: state.targets.protein,
          color: colors.secondary,
        ),
        const SizedBox(height: 10),
        _DiaryMacroRow(
          label: 'چربی',
          value: total.fat,
          target: state.targets.fat,
          color: colors.primary,
        ),
        const SizedBox(height: 10),
        _DiaryMacroRow(
          label: 'کربو خالص',
          value: total.netCarbs,
          target: state.targets.netCarbs,
          color: colors.tertiary,
        ),
      ],
    );
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 330 ||
              MediaQuery.textScalerOf(context).scale(14) > 19) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: ring),
                const SizedBox(height: 18),
                macros,
              ],
            );
          }
          return Row(
            children: [
              ring,
              const SizedBox(width: 18),
              Expanded(child: macros),
            ],
          );
        },
      ),
    );
  }

  Widget _mealCard(BuildContext context, AppState state, Meal meal) {
    final colors = Theme.of(context).colorScheme;
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meal.type.labelFa,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AnimatedNumberText(
                      value: meal.total.kcal,
                      builder: (_, value) => Text(
                        '${Fmt.n(value.round())} کیلوکالری',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colors.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'ویرایش وعده',
                icon: Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: AppTheme.secondaryText(context),
                ),
                onPressed: () =>
                    pushScoped(context, AddMealScreen(editingMeal: meal)),
              ),
              IconButton(
                tooltip: 'حذف وعده',
                icon: Icon(
                  Icons.delete_outline,
                  size: 19,
                  color: AppTheme.secondaryText(context),
                ),
                onPressed: () {
                  _deleteMeal(context, state, meal);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < meal.items.length; index++) ...[
            if (index > 0) ...[
              const SizedBox(height: 14),
              Divider(height: 1, color: AppTheme.subtleBorder(context)),
              const SizedBox(height: 14),
            ],
            _mealFoodArtwork(state, meal.items[index], index == 0 ? 190 : 120),
            const SizedBox(height: 12),
            Text(
              meal.items[index].nameFa,
              style: const TextStyle(
                fontSize: 16,
                height: 1.6,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [
                _diaryDetail(
                  context,
                  Icons.scale_outlined,
                  '${Fmt.n(meal.items[index].grams.round())} گرم',
                ),
                _diaryDetail(
                  context,
                  Icons.local_fire_department_outlined,
                  '${Fmt.n(meal.items[index].nutrients.kcal.round())} کالری',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _mealFoodArtwork(AppState state, MealItem item, double height) {
    final food = state.foodById(item.foodId);
    UserRecipe? recipe;
    for (final candidate in state.data.recipes) {
      if (item.foodId == 'recipe:${candidate.uid}') {
        recipe = candidate;
        break;
      }
    }
    return FoodArtwork(
      food: food,
      asset: food?.image ?? recipe?.image,
      label: item.nameFa,
      height: height,
      preparation: recipe == null
          ? null
          : FoodPreparation.fromUserRecipe(recipe, state.foodById),
    );
  }

  Widget _diaryDetail(BuildContext context, IconData icon, String label) {
    final tint = Theme.of(context).colorScheme.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: tint),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 11, color: tint, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateStrip(BuildContext context) {
    final start = _day.addDays(-6);
    final days = List.generate(13, (i) => start.addDays(i));
    final colors = Theme.of(context).colorScheme;
    final scale = MediaQuery.textScalerOf(context);
    final dayWidth = (scale.scale(14) * 2 + 24).clamp(58.0, 120.0);
    return SizedBox(
      height: (scale.scale(14) + scale.scale(11)) * 1.6 + 30,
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
                  width: dayWidth,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: d == _day
                        ? colors.primary
                        : Theme.of(context).cardColor,
                    border: Border.all(
                      color: d == _day
                          ? colors.primary
                          : AppTheme.subtleBorder(context),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        Fmt.n(d.day),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          fontWeight: FontWeight.w700,
                          color: d == _day ? colors.onPrimary : null,
                        ),
                      ),
                      Text(
                        d.weekdayName.substring(0, 2),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.4,
                          color: d == _day
                              ? colors.onPrimary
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 3,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
            ),
            Text(
              '${Fmt.n(value.round())} از ${Fmt.n(target.round())} گرم',
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        TweenedDouble(
          value: ratio,
          builder: (_, fill, __) => ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              minHeight: 7,
              value: fill,
              color: color,
              backgroundColor: color.withValues(alpha: 0.14),
            ),
          ),
        ),
      ],
    );
  }
}
