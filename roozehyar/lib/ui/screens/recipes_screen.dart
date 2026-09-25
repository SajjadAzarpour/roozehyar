/// «دستور غذای من» hub (spec screen 17): list saved recipes, log one serving
/// (deterministic per-serving nutrition), or open the editor.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'recipe_editor_screen.dart';

class RecipesScreen extends StatelessWidget {
  const RecipesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final recipes = s.data.recipes;
    return Scaffold(
      appBar: const PersianAppBar(
        title: 'دستور غذای من',
        subtitle: 'غذاهای ترکیبی خانگی',
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'recipe-add',
        backgroundColor: AppTheme.saffron,
        foregroundColor: Colors.white,
        onPressed: () => pushScoped(context, const RecipeEditorScreen()),
        icon: const Icon(Icons.add),
        label: const Text('دستور جدید'),
      ),
      body: recipes.isEmpty
          ? const EmptyState(
              image: 'custom_recipe_persian_pot',
              text: 'هنوز دستوری نساخته‌ای.\nقورمه‌سبزی مامان رو کدگذاری کن!',
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final r in recipes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: SoftCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const AppImage('serving_ladle_stew', height: 42),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  r.nameFa,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'ویرایش',
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                onPressed: () => pushScoped(
                                  context,
                                  RecipeEditorScreen(initialRecipe: r),
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                  color: AppTheme.tertiaryText(context),
                                ),
                                onPressed: () => s.deleteRecipe(r.uid),
                              ),
                            ],
                          ),
                          Text(
                            '${Fmt.n(r.ingredients.length)} ماده · '
                            '${Fmt.n(r.servings)} پرس · '
                            'وزن نهایی ${Fmt.n(r.finalCookedWeight.round())} گرم',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.secondaryText(context),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(
                                'هر پرس ≈ ${Fmt.n(_perServing(s, r).perServing.kcal.round())} کیلوکالری',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.teal,
                                ),
                              ),
                              const Spacer(),
                              FilledButton.tonal(
                                onPressed: () => _logServing(context, s, r),
                                child: const Text('ثبت یک پرس'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  RecipeTotals _perServing(AppState s, UserRecipe r) => computeRecipe(
    ingredients: [
      for (final i in r.ingredients)
        if (s.foodById(i.foodId) != null)
          (food: s.foodById(i.foodId)!, grams: i.grams),
    ],
    finalCookedWeight: r.finalCookedWeight,
    servings: r.servings,
  );

  Future<void> _logServing(
    BuildContext context,
    AppState s,
    UserRecipe r,
  ) async {
    final type = await _pickMealType(context);
    if (type == null || !context.mounted) return;
    final t = _perServing(s, r);
    final worst = t.confidence;
    final item = MealItem(
      uid: s.newUid('mi'),
      foodId: 'recipe:${r.uid}',
      nameFa: '${r.nameFa} (۱ پرس)',
      grams: (r.finalCookedWeight / (r.servings < 1 ? 1 : r.servings)),
      nutrients: t.perServing,
      confidence: worst,
    );
    await s.logMeal(
      Meal(
        uid: s.newUid('meal'),
        dateKey: todayKey(),
        type: type,
        items: [item],
        loggedAtUtc: DateTime.now().toUtc(),
      ),
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('پرس ثبت شد.')));
  }

  Future<MealType?> _pickMealType(BuildContext context) {
    return showModalBottomSheet<MealType>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'این پرس برای کدام وعده است؟',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
            for (final type in MealType.values)
              ListTile(
                leading: const Icon(Icons.restaurant_outlined),
                title: Text(type.labelFa),
                onTap: () => Navigator.pop(ctx, type),
              ),
          ],
        ),
      ),
    );
  }
}
