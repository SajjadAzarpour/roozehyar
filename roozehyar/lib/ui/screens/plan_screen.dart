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
import '../widgets/common.dart';
import 'add_meal_screen.dart';

class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  /// Deterministic weekly plan: pick dinner/lunch per weekday by hash of the
  /// date so it is stable across sessions without storage.
  List<({JalaliDate day, List<Food> meals})> _plan(AppState s) {
    final today = JalaliDate.today();
    final sat = today.saturdayOfWeek;
    // Sort by id so adding foods to the dataset never reshuffles existing
    // weeks — the hash picks below depend on candidate order.
    final db = AppState.foods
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
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: PersianAppBar(
          title: 'برنامه هفته',
          subtitle: 'سفره هفتگی با لیست خرید ایرانی',
          height: 88,
          bottom: TabBar(
            indicatorColor: AppTheme.goldLight,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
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
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const ConceptHero(
                    asset: 'grocery_basket',
                    title: 'برنامه غذایی هفته',
                    subtitle: 'سفره‌ای ساده، ایرانی و هماهنگ با هدف تو.',
                    height: 206,
                  ),
                  const SizedBox(height: 10),
                  for (final p in plan)
                    SoftCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                p.day.weekdayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.emerald,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${Fmt.n(p.day.day)} ${p.day.monthName}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.secondaryText(context),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          for (final f in p.meals)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 1),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.circle,
                                    size: 6,
                                    color: AppTheme.gold,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      f.nameFa,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  if (f.confidence != Confidence.high)
                                    Text(
                                      '~${Fmt.n(f.per100.kcal.round())}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.tertiaryText(context),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: () =>
                                  pushScoped(context, const AddMealScreen()),
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text(
                                'ثبت همین وعده',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            ConceptBackdrop(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const SoftCard(
                    child: Row(
                      children: [
                        AppImage(
                          'shopping_ingredient_mini_set',
                          height: 76,
                          width: 150,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'مواد لازم هفته را یک‌جا ببین و بعد از خرید علامت بزن.',
                            style: TextStyle(fontSize: 13, height: 1.7),
                          ),
                        ),
                      ],
                    ),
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
