/// Custom food + recipe creation (screens 15–17) and food details.
/// Unknown barcode products land here: editable and savable locally.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/persian/fa.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../data/food_db.dart';
import '../../domain/food/food.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class CustomFoodScreen extends StatefulWidget {
  const CustomFoodScreen({super.key, this.barcode, this.initialFood});
  final String? barcode;
  final UserFood? initialFood;
  @override
  State<CustomFoodScreen> createState() => _CustomFoodScreenState();
}

class _CustomFoodScreenState extends State<CustomFoodScreen> {
  final _name = TextEditingController();
  final _kcal = TextEditingController();
  final _p = TextEditingController();
  final _f = TextEditingController();
  final _c = TextEditingController();
  final _fb = TextEditingController();
  final _g = TextEditingController(text: '100');
  Confidence _conf = Confidence.estimated;

  @override
  void initState() {
    super.initState();
    final food = widget.initialFood;
    if (food == null) return;
    _name.text = food.nameFa;
    _kcal.text = '${food.per100.kcal}';
    _p.text = '${food.per100.protein}';
    _f.text = '${food.per100.fat}';
    _c.text = '${food.per100.carbs}';
    _fb.text = '${food.per100.fiber}';
    _g.text = '${food.defaultGrams}';
    _conf = food.confidence;
  }

  @override
  void dispose() {
    for (final c in [_name, _kcal, _p, _f, _c, _fb, _g]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final kcal = double.tryParse(Fa.normalize(_kcal.text));
    final protein = double.tryParse(Fa.normalize(_p.text));
    final fat = double.tryParse(Fa.normalize(_f.text));
    final carbs = double.tryParse(Fa.normalize(_c.text));
    final fiber = double.tryParse(Fa.normalize(_fb.text));
    final defaultGrams = double.tryParse(Fa.normalize(_g.text));
    final numbersValid = [
      kcal,
      protein,
      fat,
      carbs,
      fiber,
    ].every((value) => value != null && value >= 0);
    if (name.isEmpty ||
        !numbersValid ||
        defaultGrams == null ||
        defaultGrams <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('نام و مقادیر تغذیه‌ای معتبر وارد کن.')),
      );
      return;
    }
    final existing = widget.initialFood;
    final uf = UserFood(
      uid: existing?.uid ?? AppScope.of(context).newUid('uf'),
      nameFa: name,
      per100: Nutrients(
        kcal: kcal!,
        protein: protein!,
        fat: fat!,
        carbs: carbs!,
        fiber: fiber!,
        sodium: existing?.per100.sodium ?? 0,
        saturatedFat: existing?.per100.saturatedFat ?? 0,
        sugar: existing?.per100.sugar ?? 0,
      ),
      defaultGrams: defaultGrams,
      confidence: _conf,
      barcode: existing?.barcode ?? widget.barcode,
    );
    await AppScope.of(context).saveUserFood(uf);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PersianAppBar(
        title: widget.initialFood != null
            ? 'ویرایش غذای من'
            : widget.barcode != null
            ? 'محصول بارکد ناشناس'
            : 'غذای من',
        subtitle: 'قابل ویرایش و ذخیره روی همین گوشی',
        height: 96,
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_food',
        decorationAsset: 'page_decor_food',
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (widget.barcode != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'بارکد ${Fmt.n(widget.barcode!)} در کاتالوگ آفلاین نبود. '
                  'می‌توانی اطلاعاتش را وارد و ذخیره کنی.',
                  style: const TextStyle(fontSize: 13, height: 1.7),
                ),
              ),
            const AppImage('custom_recipe_persian_pot', height: 110),
            _tf('نام غذا', _name, icon: Icons.edit_outlined),
            _tf('کالری (هر ۱۰۰ گرم)', _kcal, num: true),
            Row(
              children: [
                Expanded(child: _tf('پروتئین g', _p, num: true)),
                const SizedBox(width: 8),
                Expanded(child: _tf('چربی g', _f, num: true)),
              ],
            ),
            Row(
              children: [
                Expanded(child: _tf('کربوهیدرات g', _c, num: true)),
                const SizedBox(width: 8),
                Expanded(child: _tf('فیبر g', _fb, num: true)),
              ],
            ),
            _tf('مقدار پیش‌فرض (گرم)', _g, num: true),
            const SizedBox(height: 10),
            Text(
              'دقت داده',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final cf in Confidence.values)
                  ChoiceChip(
                    label: Text(cf.labelFa),
                    selected: _conf == cf,
                    onSelected: (_) => setState(() => _conf = cf),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _save, child: const Text('ذخیره غذا')),
          ],
        ),
      ),
    );
  }

  Widget _tf(
    String label,
    TextEditingController c, {
    bool num = false,
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: TextField(
        controller: c,
        keyboardType: num
            ? const TextInputType.numberWithOptions(decimal: true)
            : null,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon != null ? Icon(icon) : null,
        ),
      ),
    );
  }
}

/// Food details (screen 15): per-100 values, household conversions, source
/// confidence.
class FoodDetailScreen extends StatelessWidget {
  const FoodDetailScreen({super.key, required this.foodId});
  final String foodId;

  @override
  Widget build(BuildContext context) {
    final food = AppState.foods.where((f) => f.id == foodId).firstOrNull;
    final userFood = AppScope.of(
      context,
    ).data.userFoods.where((f) => f.asFood().id == foodId).firstOrNull;
    final f = food ?? userFood?.asFood();
    if (f == null) {
      return const Scaffold(
        body: EmptyState(image: 'empty_meal_cloche', text: 'غذا پیدا نشد.'),
      );
    }
    final n = f.per100;
    return Scaffold(
      appBar: PersianAppBar(
        title: f.nameFa,
        subtitle: f.group.labelFa,
        height: 96,
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_food',
        decorationAsset: 'page_decor_food',
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: AppImage(
                f.image ?? 'macro_nutrition_symbols',
                height: 140,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${Fmt.n(n.kcal.round())} کیلوکالری در ۱۰۰ گرم',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                ConfidenceChip(level: f.confidence),
              ],
            ),
            const SizedBox(height: 12),
            SoftCard(
              child: Column(
                children: [
                  _r('پروتئین', '${Fmt.n(n.protein.round())} g'),
                  _r('چربی', '${Fmt.n(n.fat.round())} g'),
                  _r('کربوهیدرات کل', '${Fmt.n(n.carbs.round())} g'),
                  _r('فیبر', '${Fmt.n(n.fiber.round())} g'),
                  _r('کربوهیدرات خالص', '${Fmt.n(n.netCarbs.round())} g'),
                  if (n.sugar > 0) _r('قند', '${Fmt.n(n.sugar.round())} g'),
                  if (n.sodium > 0) _r('سدیم', '${Fmt.n(n.sodium.round())} mg'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const DecorDivider(label: 'واحدهای رایج'),
            SoftCard(
              child: Column(
                children: [
                  _r(
                    '۱ واحد پیش‌فرض',
                    '${Fmt.n(f.defaultGrams)} گرم · ${Fmt.n(f.forGrams(f.defaultGrams).kcal.round())} کیلوکالری',
                  ),
                  _r('یک قاشق غذاخوری', '≈ ${Fmt.n(12 * n.kcal / 100)} kcal'),
                  _r('یک کفگیر', '≈ ${Fmt.n(60 * n.kcal / 100)} kcal'),
                  _r('یک کاسه', '≈ ${Fmt.n(250 * n.kcal / 100)} kcal'),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'منبع: دیتاست آفلاین نسخه $foodDatasetVersion — داده‌ها '
              'تخمینی/مرورشده‌اند و قابل ویرایش‌اند.',
              style: TextStyle(
                fontSize: 11,
                color: AppTheme.tertiaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _r(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );
}

/// Manager for locally created foods. Keeping this separate from the entry
/// form makes saved custom foods discoverable and editable after creation.
class UserFoodsScreen extends StatelessWidget {
  const UserFoodsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final foods = s.data.userFoods;
    return Scaffold(
      appBar: const PersianAppBar(
        title: 'غذاهای من',
        subtitle: 'غذاهای سفارشی و محصولات بارکدی',
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'user-food-add',
        onPressed: () => pushScoped(context, const CustomFoodScreen()),
        icon: const Icon(Icons.add),
        label: const Text('غذای جدید'),
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_food',
        decorationAsset: 'page_decor_food',
        child: foods.isEmpty
            ? EmptyState(
                image: 'custom_recipe_persian_pot',
                text: 'هنوز غذای سفارشی نساخته‌ای.',
                action: FilledButton.icon(
                  onPressed: () =>
                      pushScoped(context, const CustomFoodScreen()),
                  icon: const Icon(Icons.add),
                  label: const Text('ساخت غذا'),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: foods.length,
                itemBuilder: (context, index) {
                  final food = foods[index];
                  final n = food.per100;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SoftCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          const AppImage(
                            'custom_recipe_persian_pot',
                            height: 44,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  food.nameFa,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  '${Fmt.n(n.kcal.round())} kcal · '
                                  '${Fmt.n(n.protein.round())}g پروتئین در ۱۰۰ گرم',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.secondaryText(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'ویرایش',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => pushScoped(
                              context,
                              CustomFoodScreen(initialFood: food),
                            ),
                          ),
                          IconButton(
                            tooltip: 'حذف',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(context, s, food),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, AppState s, UserFood food) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف غذای سفارشی؟'),
        content: Text('«${food.nameFa}» از فهرست غذاهای من حذف می‌شود.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed == true) await s.deleteUserFood(food.uid);
  }
}
