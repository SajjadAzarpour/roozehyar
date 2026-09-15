/// Custom food + recipe creation (screens 15–17) and food details.
/// Unknown barcode products land here: editable and savable locally.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/models.dart';
import '../../data/food_db.dart';
import '../../domain/food/food.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class CustomFoodScreen extends StatefulWidget {
  const CustomFoodScreen({super.key, this.barcode});
  final String? barcode;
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
  void dispose() {
    for (final c in [_name, _kcal, _p, _f, _c, _fb, _g]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('نام غذا را وارد کن.')));
      return;
    }
    final uf = UserFood(
      uid: AppScope.of(context).newUid('uf'),
      nameFa: name,
      per100: Nutrients(
        kcal: double.tryParse(_kcal.text) ?? 0,
        protein: double.tryParse(_p.text) ?? 0,
        fat: double.tryParse(_f.text) ?? 0,
        carbs: double.tryParse(_c.text) ?? 0,
        fiber: double.tryParse(_fb.text) ?? 0,
      ),
      defaultGrams: double.tryParse(_g.text) ?? 100,
      confidence: _conf,
      barcode: widget.barcode,
    );
    await AppScope.of(context).saveUserFood(uf);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.barcode != null ? 'محصول بارکد ناشناس' : 'غذای من')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.barcode != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('بارکد ${Fmt.n(widget.barcode!)} در کاتالوگ آفلاین نبود. '
                  'می‌توانی اطلاعاتش را وارد و ذخیره کنی.',
                  style: const TextStyle(fontSize: 13, height: 1.7)),
            ),
          const AppImage('custom_recipe_persian_pot', height: 110),
          _tf('نام غذا', _name, icon: Icons.edit_outlined),
          _tf('کالری (هر ۱۰۰ گرم)', _kcal, num: true),
          Row(children: [
            Expanded(child: _tf('پروتئین g', _p, num: true)),
            const SizedBox(width: 8),
            Expanded(child: _tf('چربی g', _f, num: true)),
          ]),
          Row(children: [
            Expanded(child: _tf('کربوهیدرات g', _c, num: true)),
            const SizedBox(width: 8),
            Expanded(child: _tf('فیبر g', _fb, num: true)),
          ]),
          _tf('مقدار پیش‌فرض (گرم)', _g, num: true),
          const SizedBox(height: 10),
          Text('دقت داده', style: const TextStyle(fontWeight: FontWeight.w600)),
          Wrap(
            spacing: 8,
            children: [
              for (final cf in Confidence.values)
                ChoiceChip(
                    label: Text(cf.labelFa),
                    selected: _conf == cf,
                    onSelected: (_) => setState(() => _conf = cf)),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: const Text('ذخیره غذا')),
        ],
      ),
    );
  }

  Widget _tf(String label, TextEditingController c,
      {bool num = false, IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: TextField(
        controller: c,
        keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : null,
        decoration: InputDecoration(labelText: label, prefixIcon: icon != null ? Icon(icon) : null),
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
    final userFood = AppScope.of(context).data.userFoods
        .where((f) => f.asFood().id == foodId)
        .firstOrNull;
    final f = food ?? userFood?.asFood();
    if (f == null) {
      return const Scaffold(body: EmptyState(image: 'empty_meal_cloche', text: 'غذا پیدا نشد.'));
    }
    final n = f.per100;
    return Scaffold(
      appBar: AppBar(title: Text(f.nameFa)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
              child: AppImage(f.image ?? 'macro_nutrition_symbols', height: 140)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${Fmt.n(n.kcal.round())} کیلوکالری در ۱۰۰ گرم',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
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
                _r('۱ واحد پیش‌فرض',
                    '${Fmt.n(f.defaultGrams)} گرم · ${Fmt.n(f.forGrams(f.defaultGrams).kcal.round())} کیلوکالری'),
                _r('یک قاشق غذاخوری',
                    '≈ ${Fmt.n(12 * n.kcal / 100)} kcal'),
                _r('یک کفگیر', '≈ ${Fmt.n(60 * n.kcal / 100)} kcal'),
                _r('یک کاسه', '≈ ${Fmt.n(250 * n.kcal / 100)} kcal'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text('منبع: دیتاست آفلاین نسخه $foodDatasetVersion — داده‌ها '
              'تخمینی/مرورشده‌اند و قابل ویرایش‌اند.',
              style: const TextStyle(fontSize: 11, color: Colors.black54)),
        ],
      ),
    );
  }

  Widget _r(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(k), Text(v, style: const TextStyle(fontWeight: FontWeight.w600))],
        ),
      );
}
