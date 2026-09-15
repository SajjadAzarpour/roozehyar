/// «ثبت غذا» — smart Persian text entry + search + portion editor + custom
/// food + barcode (bundled catalogue, editable unknowns). (spec §8 10–16)
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../core/persian/fa.dart';
import '../../data/food_db.dart';
import '../../data/models.dart';
import '../../domain/food/food.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../domain/parser/food_parser.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import 'custom_food_screen.dart';

class AddMealScreen extends StatefulWidget {
  const AddMealScreen({super.key, this.initialType});
  final MealType? initialType;
  @override
  State<AddMealScreen> createState() => _AddMealScreenState();
}

class _AddMealScreenState extends State<AddMealScreen> {
  final _textCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  late MealType _type = widget.initialType ?? MealType.lunch;
  final List<_DraftItem> _draft = [];
  bool _searching = false;

  @override
  void dispose() {
    _textCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  AppState get s => AppScope.of(context);

  Future<void> _parseSmart() async {
    final raw = _textCtrl.text.trim();
    if (raw.isEmpty) return;
    final db = [...AppState.foods, ...s.data.userFoods.map((e) => e.asFood())];
    final parsed = parseFoodText(raw, db, servingUnits,
        calibration: s.data.profile.calibration);
    if (parsed.matches.isEmpty) {
      _showSearchFor(raw);
      return;
    }
    for (final m in parsed.matches) {
      if (m.needsClarification) {
        final grams = await _portionEditor(m.food, m.grams);
        if (grams == null) continue;
        _draft.add(_draftItemFromFood(m.food, grams));
      } else {
        _draft.add(_draftItemFromFood(m.food, m.grams));
      }
    }
    if (parsed.unmatchedWords.isNotEmpty) {
      _showSearchFor(parsed.unmatchedWords.join(' '));
    }
    setState(() => _textCtrl.clear());
  }

  void _showSearchFor(String q) {
    _searchCtrl.text = q;
    setState(() => _searching = true);
  }

  Future<double?> _portionEditor(Food food, double suggestedGrams) async {
    final g = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _PortionSheet(food: food, grams: suggestedGrams),
    );
    return g;
  }

  _DraftItem _draftItemFromFood(Food f, double grams) {
    final item = MealItem(
      uid: s.newUid('mi'),
      foodId: f.id,
      nameFa: f.nameFa,
      grams: grams,
      nutrients: f.forGrams(grams),
      confidence: f.confidence,
    );
    return _DraftItem(item);
  }

  Future<void> _save() async {
    if (_draft.isEmpty) return;
    final meal = Meal(
      uid: s.newUid('meal'),
      dateKey: todayKey(),
      type: _type,
      items: [for (final d in _draft) d.item],
      loggedAtUtc: DateTime.now().toUtc(),
    );
    await s.logMeal(meal);
    if (!mounted) return;
    Celebration.burst(context, count: 70);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            duration: Duration(seconds: 2),
            content: Text('وعده ثبت شد. آفرین که پیگیر بودی! ✨')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ثبت غذا'),
        actions: [
          IconButton(
              onPressed: _showBarcode, icon: const Icon(Icons.qr_code_scanner)),
          IconButton(
              onPressed: _showPhotoPlaceholder,
              icon: const Icon(Icons.photo_camera_outlined)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          // Smart text entry
          SoftCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome,
                        color: AppTheme.gold, size: 18),
                    const SizedBox(width: 6),
                    const Text('هوشمند بنویس',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _voicePlaceholder,
                      icon: const Icon(Icons.mic, size: 16),
                      label: const Text('صدا'),
                    ),
                  ],
                ),
                TextField(
                  controller: _textCtrl,
                  onSubmitted: (_) => _parseSmart(),
                  decoration: InputDecoration(
                    hintText: 'مثلاً: یه بشقاب قورمه سبزی با ۱۰ قاشق برنج',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.arrow_left),
                      onPressed: _parseSmart,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Meal type
          Wrap(
            spacing: 8,
            children: [
              for (final t in MealType.values)
                ChoiceChip(
                  label: Text(t.labelFa),
                  selected: _type == t,
                  onSelected: (_) => setState(() => _type = t),
                ),
            ],
          ),
          const SizedBox(height: 10),
          // Search
          if (_searching)
            SoftCard(
              child: Column(
                children: [
                  TextField(
                    controller: _searchCtrl,
                    autofocus: true,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'جست‌وجوی غذای ایرانی',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _searching = false;
                          _searchCtrl.clear();
                        }),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  ..._searchResults().take(8).map((f) => ListTile(
                        leading: f.image != null
                            ? AppImage(f.image!, height: 36)
                            : const Icon(Icons.restaurant),
                        title: Text(f.nameFa),
                        subtitle: Text(
                            '${Fmt.n(f.per100.kcal.round())} کیلوکالری در ۱۰۰ گرم'),
                        trailing: IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () async {
                            final g = await _portionEditor(f, f.defaultGrams);
                            if (g != null) {
                              setState(() => _draft
                                  .add(_draftItemFromFood(f, g)));
                            }
                          },
                        ),
                      )),
                  if (_searchResults().isEmpty && _searchCtrl.text.length > 1)
                    _noResultRow(_searchCtrl.text),
                ],
              ),
            ),
          if (!_searching)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _searching = true),
                    icon: const Icon(Icons.search),
                    label: const Text('جست‌وجوی غذای ایرانی'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _addCustomFood,
                    icon: const Icon(Icons.add),
                    label: const Text('غذای من'),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 14),
          if (_draft.isNotEmpty) ...[
            const DecorDivider(label: 'وعده در حال ثبت'),
            for (final d in _draft)
              SoftCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.item.nameFa,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                              '${Fmt.n(d.item.grams.round())} گرم · '
                              '${Fmt.n(d.item.nutrients.kcal.round())} kcal',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.black54)),
                        ],
                      ),
                    ),
                    ConfidenceChip(level: d.item.confidence),
                    IconButton(
                        icon: const Icon(Icons.remove_circle_outline,
                            color: AppTheme.saffron),
                        onPressed: () =>
                            setState(() => _draft.remove(d))),
                  ],
                ),
              ),
            const SizedBox(height: 10),
          ],
        ],
      ),
      bottomNavigationBar: _draft.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                    onPressed: _save, child: const Text('ثبت وعده')),
              ),
            ),
    );
  }

  List<Food> _searchResults() {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) return const [];
    final db = [...AppState.foods, ...s.data.userFoods.map((e) => e.asFood())];
    return searchFoods(Fa.normalize(q), db);
  }

  Widget _noResultRow(String q) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const Expanded(
                child: Text('موردی پیدا نشد؛ می‌تونی غذای دلخواهت رو بسازی.',
                    style: TextStyle(fontSize: 13))),
            TextButton(
                onPressed: _addCustomFood, child: const Text('ساخت غذا')),
          ],
        ),
      );

  void _voicePlaceholder() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'ورود صوتی آفلاین در نسخه بعد (مدل روی‌دستگاه) اضافه می‌شود؛ '
            'متن رو بنویس و من هوشمند استخراج می‌کنم.')));
  }

  void _showBarcode() async {
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = TextEditingController();
        return AlertDialog(
          title: const Text('اسکن بارکد'),
          content: TextField(
              controller: c,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'کد بارکد را وارد کن')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('انصراف')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, c.text),
                child: const Text('جستجو')),
          ],
        );
      },
    );
    if (code == null || code.isEmpty) return;
    final hit = s.data.barcodeProducts[code];
    final bundled =
        barcodeCatalogue.where((e) => e.barcode == code).firstOrNull;
    Food? food;
    if (hit != null) {
      food = hit.asFood();
    } else if (bundled != null) {
      food = AppState.foods.where((f) => f.id == bundled.foodId).firstOrNull;
    }
    if (food != null) {
      final g = await _portionEditor(food, food.defaultGrams);
      if (g != null && mounted) {
        setState(() => _draft.add(_draftItemFromFood(food!, g)));
      }
    } else if (mounted) {
      // unknown code → editable & savable locally
      _createUserFoodFromBarcode(code);
    }
  }

  void _createUserFoodFromBarcode(String code) async {
    final saved = await pushScoped<bool>(context, CustomFoodScreen(barcode: code));
    if (saved == true) {
      setState(() {});
    }
  }

  void _showPhotoPlaceholder() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'تشخیص غذا با عکس آفلاین (مدل روی‌دستگاه) در نسخه بعد اضافه '
            'می‌شود. فعلاً غذای نزدیک رو خودت انتخاب کن.')));
  }

  Future<void> _addCustomFood() async {
    await pushScoped<bool>(context, const CustomFoodScreen());
    if (mounted) setState(() {});
  }
}

class _DraftItem {
  _DraftItem(this.item);
  final MealItem item;
}

/// Portion editor (screen 16): grams + household units + oil level, showing
/// kcal estimate with confidence range.
class _PortionSheet extends StatefulWidget {
  const _PortionSheet({required this.food, required this.grams});
  final Food food;
  final double grams;
  @override
  State<_PortionSheet> createState() => _PortionSheetState();
}

class _PortionSheetState extends State<_PortionSheet> {
  late double _grams = widget.grams;
  OilLevel _oil = OilLevel.normal;

  double get _effective => widget.food.oilSensitive
      ? _grams *
          switch (_oil) {
            OilLevel.low => 0.94,
            OilLevel.normal => 1.0,
            OilLevel.high => 1.1,
          }
      : _grams;

  @override
  Widget build(BuildContext context) {
    final est = kcalEstimate(widget.food, _effective);
    final state = AppScope.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('مقدار مصرف — ${widget.food.nameFa}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 12),
            Text('${Fmt.n(_grams.round())} گرم',
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            Slider(
              min: 10,
              max: 700,
              divisions: 69,
              value: _grams.clamp(10, 700),
              onChanged: (v) => setState(() => _grams = v),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in servingUnits)
                  if (u.id != 'number')
                    ActionChip(
                      label: Text(u.nameFa),
                      onPressed: () {
                        final cal = state.data.profile.calibration[u.id] ??
                            u.grams;
                        setState(() => _grams += cal);
                      },
                    ),
                ActionChip(
                    label: const Text('−۱۰ گرم'),
                    onPressed: () =>
                        setState(() => _grams = (_grams - 10).clamp(10, 2000))),
              ],
            ),
            if (widget.food.oilSensitive) ...[
              const SizedBox(height: 12),
              const Text('میزان روغن',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final o in OilLevel.values)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text(switch (o) {
                          OilLevel.low => 'کم‌روغن',
                          OilLevel.normal => 'معمولی',
                          OilLevel.high => 'پرروغن',
                        }),
                        selected: _oil == o,
                        onSelected: (_) => setState(() => _oil = o),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            SoftCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('کالری تخمینی: ${est.displayFa} کیلوکالری',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700)),
                        if (est.isRange)
                          const Text('بازه به‌دلیل نامعلوم بودن مقدار/روغن',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.black54)),
                      ],
                    ),
                  ),
                  if (est.confidence != null)
                    ConfidenceChip(level: est.confidence),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                    child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('انصراف'))),
                const SizedBox(width: 10),
                Expanded(
                    child: FilledButton(
                        onPressed: () => Navigator.pop(context, _effective),
                        child: const Text('افزودن'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
