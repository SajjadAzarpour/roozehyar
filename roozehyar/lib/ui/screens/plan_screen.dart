/// «برنامه غذایی هفته» + «لیست خرید» — deterministic weekly plan from the
/// local database, and an offline shopping list derived from it.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/persian/fa.dart';
import '../../core/ui/theme.dart';
import '../../domain/food/food.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import '../widgets/food_artwork.dart';
import 'add_meal_screen.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _WeekDayButton extends StatelessWidget {
  const _WeekDayButton({
    super.key,
    required this.day,
    required this.selected,
    required this.onTap,
  });

  final JalaliDate day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      selected: selected,
      child: SizedBox(
        width: MediaQuery.textScalerOf(context).scale(14) > 19 ? 126 : 92,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            backgroundColor: selected
                ? primary
                : Theme.of(context).colorScheme.surface,
            foregroundColor: selected
                ? Theme.of(context).colorScheme.onPrimary
                : AppTheme.secondaryText(context),
            side: BorderSide(
              color: selected ? primary : AppTheme.subtleBorder(context),
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(day.weekdayName, style: const TextStyle(fontSize: 11)),
              const SizedBox(height: 5),
              Text(
                Fmt.n(day.day),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 18,
                height: 3,
                decoration: BoxDecoration(
                  color: selected
                      ? Theme.of(context).colorScheme.onPrimary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanMealCard extends StatelessWidget {
  const _PlanMealCard({required this.food});

  final Food food;

  @override
  Widget build(BuildContext context) {
    final nutrition = food.forGrams(food.defaultGrams);
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          food.group.labelFa,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          food.nameFa,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17,
            height: 1.7,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '≈ ${Fmt.n(nutrition.kcal.round())} کیلوکالری',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          '${Fmt.n(food.defaultGrams.round())} گرم · ${food.confidence.labelFa}',
          style: TextStyle(
            fontSize: 10,
            color: AppTheme.secondaryText(context),
            height: 1.7,
          ),
        ),
      ],
    );
    return SoftCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked =
                  constraints.maxWidth < 280 ||
                  MediaQuery.textScalerOf(context).scale(14) > 19;
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FoodArtwork(
                      food: food,
                      asset: food.image,
                      label: food.nameFa,
                      height: 200,
                    ),
                    const SizedBox(height: 14),
                    details,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  FoodArtwork(
                    food: food,
                    asset: food.image,
                    label: food.nameFa,
                    width: (constraints.maxWidth * 0.46).clamp(130, 220),
                    height: 180,
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: details),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => pushScoped(context, const AddMealScreen()),
              icon: const Icon(Icons.add, size: 16),
              label: const Text(
                'ثبت همین وعده',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanScreenState extends State<PlanScreen> {
  String? _selectedDayKey;
  late final _weekController = ScrollController(onAttach: _positionWeek);
  bool _weekPositioned = false;

  void _positionWeek(ScrollPosition position) {
    if (_weekPositioned) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !position.hasContentDimensions ||
          !_weekController.positions.contains(position)) {
        return;
      }
      _weekPositioned = true;
      final day = JalaliDate.fromKey(_selectedDayKey ?? JalaliDate.today().key);
      final cellWidth = MediaQuery.textScalerOf(context).scale(14) > 19
          ? 134.0
          : 100.0;
      position.jumpTo(
        (day.weekday * cellWidth).clamp(0.0, position.maxScrollExtent),
      );
    });
  }

  @override
  void dispose() {
    _weekController.dispose();
    super.dispose();
  }

  /// Deterministic weekly plan: pick dinner/lunch per weekday by hash of the
  /// date so it is stable across sessions without storage.
  List<({JalaliDate day, List<Food> meals})> _plan(AppState s) {
    final today = JalaliDate.today();
    final sat = today.saturdayOfWeek;
    // Sort by id so adding foods to the dataset never reshuffles existing
    // weeks — the hash picks below depend on candidate order.
    final db =
        AppState.foods
            .where(
              (f) =>
                  f.ketoFriendly ||
                  (f.group == FoodGroup.stew ||
                      f.group == FoodGroup.kebab ||
                      f.group == FoodGroup.egg ||
                      f.group == FoodGroup.vegetable),
            )
            .toList()
          ..sort((a, b) => a.id.compareTo(b.id));
    final perMode = <Food>[];
    if (s.data.profile.mode == AppMode.keto ||
        s.data.profile.mode == AppMode.lowCarb) {
      perMode.addAll(db.where((f) => f.ketoFriendly));
    } else {
      perMode.addAll(db);
    }
    if (perMode.isEmpty) perMode.addAll(db);
    final exclude = s.data.profile.allergensFa
        .map(
          (a) => AppState.foods
              .where(
                (f) =>
                    Fa.normalize(f.nameFa).contains(Fa.normalize(a)) ||
                    f.aliases.any(
                      (al) => Fa.normalize(al).contains(Fa.normalize(a)),
                    ),
              )
              .map((f) => f.id)
              .toSet(),
        )
        .fold(<String>{}, (a, b) => {...a, ...b});
    final result = <({JalaliDate day, List<Food> meals})>[];
    for (var i = 0; i < 7; i++) {
      final d = sat.addDays(i);
      final h = d.epochDay;
      final lunch = perMode[(h * 7 + 3) % perMode.length];
      var dinner = perMode[(h * 11 + 5) % perMode.length];
      if (dinner.id == lunch.id && perMode.length > 1) {
        dinner = perMode[(h * 11 + 6) % perMode.length];
      }
      final veg = perMode.where((f) => f.group == FoodGroup.vegetable).toList();
      final salad = veg.isNotEmpty ? veg[h % veg.length] : null;
      result.add((
        day: d,
        meals: [
          if (!exclude.contains(lunch.id)) lunch,
          if (!exclude.contains(dinner.id)) dinner,
          if (salad != null && !exclude.contains(salad.id)) salad,
        ],
      ));
    }
    return result;
  }

  Map<String, double> _shoppingList(
    List<({JalaliDate day, List<Food> meals})> plan,
  ) {
    final items = <String, double>{};
    for (final p in plan) {
      for (final f in p.meals) {
        items[f.nameFa] = (items[f.nameFa] ?? 0) + f.defaultGrams;
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final plan = _plan(s);
    final list = _shoppingList(plan);
    final shoppingWeek = JalaliDate.today().saturdayOfWeek.key;
    final selected = plan.firstWhere(
      (p) => p.day.key == (_selectedDayKey ?? JalaliDate.today().key),
      orElse: () => plan.first,
    );
    final dayNutrition = selected.meals.fold<Nutrients>(
      Nutrients.zero,
      (sum, food) => sum + food.forGrams(food.defaultGrams),
    );
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: PersianAppBar(
          title: 'برنامه هفته',
          subtitle: 'سفره هفتگی با لیست خرید ایرانی',
          height: 88,
          bottom: TabBar(
            indicatorColor: AppTheme.emerald,
            labelColor: Theme.of(context).brightness == Brightness.dark
                ? AppTheme.goldLight
                : AppTheme.emeraldDark,
            unselectedLabelColor: AppTheme.secondaryText(context),
            labelStyle: const TextStyle(
              fontFamily: 'Vazirmatn',
              fontWeight: FontWeight.w700,
            ),
            tabs: const [
              Tab(text: 'برنامه'),
              Tab(text: 'لیست خرید'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ConceptBackdrop(
              sceneAsset: 'page_scene_food',
              decorationAsset: 'page_decor_food',
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const FoodArtwork(
                    asset: 'persian_table_editorial_v1',
                    label: 'سفره ایرانی',
                    height: 210,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'برنامه غذایی هفته',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'سفره‌ای ساده، ایرانی و هماهنگ با هدف تو.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.secondaryText(context),
                      height: 1.7,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SingleChildScrollView(
                    controller: _weekController,
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final p in plan)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: _WeekDayButton(
                              key: ValueKey('plan-day-${p.day.key}'),
                              day: p.day,
                              selected: p.day == selected.day,
                              onTap: () {
                                Motion.selection();
                                setState(() => _selectedDayKey = p.day.key);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'سفره ${selected.day.weekdayName}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${Fmt.n(selected.day.day)} ${selected.day.monthName}',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.secondaryText(context),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (selected.meals.isEmpty)
                    const SoftCard(
                      child: Text(
                        'برای این روز گزینه‌ای مطابق حساسیت‌های غذایی‌ات پیدا نشد.',
                        style: TextStyle(height: 1.8),
                      ),
                    ),
                  for (final f in selected.meals)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _PlanMealCard(food: f),
                    ),
                  if (selected.meals.isNotEmpty)
                    SoftCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'مجموع پیشنهادهای این روز',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 16,
                            runSpacing: 10,
                            children: [
                              Text(
                                '≈ ${Fmt.n(dayNutrition.kcal.round())} کیلوکالری',
                              ),
                              Text(
                                '${Fmt.n(dayNutrition.netCarbs.round())} گرم کربو خالص',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    'مقادیر برای سهم پیشنهادی هر غذا هستند؛ هنگام ثبت می‌توانی مقدار واقعی را تنظیم کنی.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.8,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                ],
              ),
            ),

            ConceptBackdrop(
              sceneAsset: 'page_scene_food',
              decorationAsset: 'page_decor_food',
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const FoodArtwork(
                    asset: 'shopping_ingredient_mini_set',
                    label: 'لیست خرید این هفته',
                    height: 190,
                    preview: false,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'مواد لازم هفته را یک‌جا ببین و بعد از خرید علامت بزن.',
                    style: TextStyle(fontSize: 13, height: 1.7),
                  ),
                  const SizedBox(height: 10),
                  const DecorDivider(label: 'لیست خرید این هفته'),
                  for (final e in list.entries)
                    CheckboxListTile(
                      value: s.isShoppingChecked('$shoppingWeek|${e.key}'),
                      onChanged: (v) => s.setShoppingChecked(
                        '$shoppingWeek|${e.key}',
                        v == true,
                      ),
                      title: Text(e.key),
                      subtitle: Text('≈ ${Fmt.n(e.value.round())} گرم'),
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'لیست بر اساس وعده‌های پیشنهادی ساخته شد.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).hintColor,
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
}
