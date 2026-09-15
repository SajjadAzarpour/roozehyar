/// «دستور غذای من» (spec screen 17) — custom recipe builder using the
/// deterministic recipe engine (yield, per-serving, confidence propagation).
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/persian/fa.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/food/food.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../domain/parser/food_parser.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class RecipeEditorScreen extends StatefulWidget {
  const RecipeEditorScreen({super.key});
  @override
  State<RecipeEditorScreen> createState() => _RecipeEditorScreenState();
}

class _RecipeEditorScreenState extends State<RecipeEditorScreen> {
  final _name = TextEditingController();
  final _weight = TextEditingController(text: '1200');
  final _servings = TextEditingController(text: '4');
  final _ingredients = <({Food food, double grams})>[];

  AppState get s => AppScope.of(context);

  RecipeTotals get _totals => computeRecipe(
        ingredients: _ingredients,
        finalCookedWeight: double.tryParse(_weight.text) ?? 1200,
        servings: int.tryParse(_servings.text) ?? 4,
      );

  @override
  void dispose() {
    _name.dispose();
    _weight.dispose();
    _servings.dispose();
    super.dispose();
  }

  Future<void> _addIngredient() async {
    final picked = await showModalBottomSheet<Food>(
      context: context,
      builder: (ctx) => _FoodPicker(state: s),
    );
    if (picked == null || !mounted) return;
    final g = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _GramsSheet(food: picked),
    );
    if (g != null && g > 0) {
      setState(() => _ingredients.add((food: picked, grams: g)));
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _ingredients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('نام و حداقل یک ماده لازم است.')));
      return;
    }
    await s.saveRecipe(UserRecipe(
      uid: s.newUid('rec'),
      nameFa: name,
      ingredients:
          [for (final i in _ingredients) (foodId: i.food.id, grams: i.grams)],
      finalCookedWeight: double.tryParse(_weight.text) ?? 1200,
      servings: int.tryParse(_servings.text) ?? 4,
    ));
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('دستور غذا ذخیره شد.')));
  }

  @override
  Widget build(BuildContext context) {
    final t = _totals;
    return Scaffold(
      appBar: AppBar(title: const Text('دستور غذای من')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(child: AppImage('custom_recipe_persian_pot', height: 120)),
          TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'نام دستور')),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: TextField(
                      controller: _weight,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'وزن نهایی پخته (گرم)'))),
              const SizedBox(width: 10),
              Expanded(
                  child: TextField(
                      controller: _servings,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'تعداد پرس'))),
            ],
          ),
          const SizedBox(height: 10),
          const DecorDivider(label: 'مواد اولیه'),
          if (_ingredients.isEmpty)
            const Padding(
              padding: EdgeInsets.all(10),
              child: Text('هنوز ماده‌ای اضافه نشده.',
                  style: TextStyle(color: Colors.black45)),
            ),
          for (final i in _ingredients)
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                      child: Text(
                          '${i.food.nameFa} — ${Fmt.n(i.grams.round())} گرم',
                          style: const TextStyle(fontSize: 14))),
                  IconButton(
                      icon: const Icon(Icons.remove_circle_outline,
                          size: 20, color: AppTheme.saffron),
                      onPressed: () =>
                          setState(() => _ingredients.remove(i))),
                ],
              ),
            ),
          OutlinedButton.icon(
              onPressed: _addIngredient,
              icon: const Icon(Icons.add),
              label: const Text('افزودن ماده')),
          const SizedBox(height: 14),
          if (_ingredients.isNotEmpty)
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('هر پرس:',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 6),
                      Text(
                          '${Fmt.n(t.perServing.kcal.round())} کیلوکالری · '
                          'پروتئین ${Fmt.n(t.perServing.protein.round())} · '
                          'چربی ${Fmt.n(t.perServing.fat.round())} · '
                          'کربو ${Fmt.n(t.perServing.netCarbs.round())} گرم',
                          style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                          'کالری هر پرس تقریباً '
                          '${t.perServing.kcal.round()}'
                          ' (تخمینی؛ به روغن و دستور بستگی دارد)',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black54)),
                      const Spacer(),
                      ConfidenceChip(level: t.confidence),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('ذخیره دستور')),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

class _FoodPicker extends StatefulWidget {
  const _FoodPicker({required this.state});
  final AppState state;
  @override
  State<_FoodPicker> createState() => _FoodPickerState();
}

class _FoodPickerState extends State<_FoodPicker> {
  final _ctrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _ctrl,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                  hintText: 'جست‌وجوی ماده اولیه',
                  prefixIcon: Icon(Icons.search)),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final f in _results().take(30))
                    ListTile(
                      dense: true,
                      title: Text(f.nameFa),
                      subtitle: Text('${Fmt.n(f.per100.kcal.round())} کیلوکالری در ۱۰۰ گرم'),
                      onTap: () => Navigator.pop(context, f),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Food> _results() {
    final q = Fa.normalize(_ctrl.text);
    final db = AppState.foods;
    if (q.isEmpty) {
      return db;
    }
    return searchFoods(q, db);
  }
}

class _GramsSheet extends StatefulWidget {
  const _GramsSheet({required this.food});
  final Food food;
  @override
  State<_GramsSheet> createState() => _GramsSheetState();
}

class _GramsSheetState extends State<_GramsSheet> {
  late final TextEditingController _c =
      TextEditingController(text: widget.food.defaultGrams.round().toString());

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${widget.food.nameFa} — چند گرم؟',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          TextField(
              controller: _c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('انصراف'))),
              const SizedBox(width: 10),
              Expanded(
                  child: FilledButton(
                      onPressed: () =>
                          Navigator.pop(context, double.tryParse(_c.text)),
                      child: const Text('افزودن'))),
            ],
          ),
        ],
      ),
    );
  }
}
