/// «دستور غذای من» hub (spec screen 17): list saved recipes, log one serving
/// (deterministic per-serving nutrition), or open the editor.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../data/food_recipes.dart';
import '../../data/models.dart';
import '../../domain/food/food.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import '../widgets/food_artwork.dart';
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
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_food',
        decorationAsset: 'page_decor_food',
        child: recipes.isEmpty
            ? ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                children: const [
                  FoodArtwork(
                    asset: 'custom_recipe_persian_pot',
                    label: 'دفتر دستورهای خانگی',
                    height: 290,
                  ),
                  SizedBox(height: 20),
                  SoftCard(
                    child: Text(
                      'هنوز دستوری ثبت نکرده‌ای.\nمواد اولیه و تعداد پرس غذای خانگی‌ات را اضافه کن.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 17, height: 1.8),
                    ),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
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
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    r.nameFa,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 20,
                                      height: 1.7,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'ویرایش',
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 20,
                                  ),
                                  onPressed: () => pushScoped(
                                    context,
                                    RecipeEditorScreen(initialRecipe: r),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'حذف دستور',
                                  icon: Icon(
                                    Icons.delete_outline,
                                    size: 20,
                                    color: AppTheme.tertiaryText(context),
                                  ),
                                  onPressed: () => s.deleteRecipe(r.uid),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            if (r.image != null)
                              FoodArtwork(
                                asset: r.image,
                                label: r.nameFa,
                                height: 240,
                                preparation: FoodPreparation.fromUserRecipe(
                                  r,
                                  s.foodById,
                                ),
                              )
                            else
                              _RecipeIngredientsArtwork(
                                ingredients: [
                                  for (final ingredient in r.ingredients)
                                    if (s.foodById(ingredient.foodId) != null)
                                      s.foodById(ingredient.foodId)!,
                                ],
                              ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              key: ValueKey('recipe-details-${r.uid}'),
                              onPressed: () => showFoodDetail(
                                context,
                                asset: r.image,
                                label: r.nameFa,
                                preparation: FoodPreparation.fromUserRecipe(
                                  r,
                                  s.foodById,
                                ),
                              ),
                              icon: const Icon(Icons.menu_book_rounded),
                              label: const Text('مواد اولیه و دستور تهیه'),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              '${Fmt.n(r.ingredients.length)} ماده · '
                              '${Fmt.n(r.servings)} پرس · '
                              'وزن نهایی ${Fmt.n(r.finalCookedWeight.round())} گرم',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.secondaryText(context),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'هر پرس ≈ ${Fmt.n(_perServing(s, r).perServing.kcal.round())} کیلوکالری',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Theme.of(context).colorScheme.primary,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.tonalIcon(
                                onPressed: () => _logServing(context, s, r),
                                icon: const Icon(
                                  Icons.restaurant_outlined,
                                  size: 20,
                                ),
                                label: const Text('ثبت یک پرس'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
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
    Motion.reveal();
    return showModalBottomSheet<MealType>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxWidth: 560,
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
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
      ),
    );
  }
}

/// A recipe without its own saved image shows its real ingredients. Their
/// labels make clear these are ingredients, not a photo of the finished dish.
class _RecipeIngredientsArtwork extends StatelessWidget {
  const _RecipeIngredientsArtwork({required this.ingredients});

  final List<Food> ingredients;

  @override
  Widget build(BuildContext context) {
    if (ingredients.isEmpty) {
      return const FoodArtwork(
        asset: null,
        label: 'تصویر دستور هنوز ثبت نشده',
        height: 180,
        preview: false,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'مواد اولیه این دستور',
          style: TextStyle(
            fontSize: 11,
            color: AppTheme.secondaryText(context),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final ingredient in ingredients.take(4))
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: SizedBox(
                    width: 156,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FoodArtwork(
                          food: ingredient,
                          asset: ingredient.image,
                          label: ingredient.nameFa,
                          height: 160,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          ingredient.nameFa,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 11, height: 1.6),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (ingredients.length > 4) ...[
          const SizedBox(height: 8),
          Text(
            'و ${Fmt.n(ingredients.length - 4)} ماده دیگر؛ همه را در ویرایش ببین.',
            style: TextStyle(
              fontSize: 10,
              color: AppTheme.secondaryText(context),
            ),
          ),
        ],
      ],
    );
  }
}
