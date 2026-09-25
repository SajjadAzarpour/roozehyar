/// «ثبت غذا» — smart Persian text entry + search + portion editor + custom
/// food + barcode (bundled catalogue, editable unknowns) + photo recognition
/// (candidates only, on-device; spec §5.8, 10–16).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../core/persian/fa.dart';
import '../../data/food_db.dart';
import '../../data/models.dart';
import '../../domain/barcode/barcode_decoder.dart';
import '../../domain/food/food.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../domain/parser/food_parser.dart';
import '../../domain/vision/food_classifier.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import 'barcode_scanner_screen.dart';
import 'custom_food_screen.dart';

/// Test seam for photo acquisition (camera/gallery bottom sheet + picker).
/// Widget tests replace it to inject bytes without platform channels.
@visibleForTesting
typedef PhotoAcquirer = Future<Uint8List?> Function(BuildContext context);

enum _BarcodeInputMode { live, camera, manual }

@visibleForTesting
PhotoAcquirer photoAcquirer = _pickFromDevice;

Future<Uint8List?> _pickFromDevice(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'عکس غذا',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('دوربین'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('گالری'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;
  try {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    return file == null ? null : await file.readAsBytes();
  } catch (_) {
    // permission denied / no camera → degrade to manual entry, never crash
    return null;
  }
}

class AddMealScreen extends StatefulWidget {
  const AddMealScreen({
    super.key,
    this.initialType,
    this.initialDateKey,
    this.editingMeal,
  });
  final MealType? initialType;
  final String? initialDateKey;
  final Meal? editingMeal;
  @override
  State<AddMealScreen> createState() => _AddMealScreenState();
}

class _AddMealScreenState extends State<AddMealScreen> {
  final _textCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  final _speech = SpeechToText();
  late MealType _type =
      widget.initialType ?? widget.editingMeal?.type ?? MealType.lunch;
  final List<_DraftItem> _draft = [];
  bool _searching = false;
  bool _speechAvailable = false;
  bool _speechStarting = false;
  String? _speechLocaleId;

  @override
  void initState() {
    super.initState();
    final meal = widget.editingMeal;
    if (meal != null) {
      _draft.addAll(meal.items.map(_DraftItem.new));
    }
  }

  @override
  void dispose() {
    if (_speech.isListening) unawaited(_speech.stop());
    _textCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  AppState get s => AppScope.of(context);

  Future<void> _parseSmart() async {
    final raw = _textCtrl.text.trim();
    if (raw.isEmpty) return;
    // AppState.foods already contains bundled and user-created foods. Keeping
    // one source here prevents duplicate custom-food results.
    final db = AppState.foods;
    final parsed = parseFoodText(
      raw,
      db,
      servingUnits,
      calibration: s.data.profile.calibration,
    );
    if (parsed.matches.isEmpty) {
      _showSearchFor(raw);
      return;
    }
    for (final m in parsed.matches) {
      if (m.needsClarification) {
        final grams = await _portionEditor(m.food, m.grams);
        if (!mounted) return;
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
      // Modal routes live above the app's AppScope in the root Overlay, so
      // re-wrap with the same state (same pattern as pushScoped).
      builder: (ctx) => AppScope(
        state: s,
        child: _PortionSheet(food: food, grams: suggestedGrams),
      ),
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
    final existing = widget.editingMeal;
    final meal = Meal(
      uid: existing?.uid ?? s.newUid('meal'),
      dateKey: existing?.dateKey ?? widget.initialDateKey ?? todayKey(),
      type: _type,
      items: [for (final d in _draft) d.item],
      loggedAtUtc: existing?.loggedAtUtc ?? DateTime.now().toUtc(),
    );
    if (existing == null) {
      await s.logMeal(meal);
    } else {
      await s.updateMeal(meal);
    }
    if (!mounted) return;
    Celebration.burst(context, count: 70);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        duration: Duration(seconds: 2),
        content: Text('وعده ذخیره شد. آفرین که پیگیر بودی! ✨'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PersianAppBar(
        title: widget.editingMeal == null ? 'ثبت غذا' : 'ویرایش وعده',
        subtitle: 'جست‌وجو، بارکد، عکس یا صدا',
        actions: [
          IconButton(
            tooltip: 'بارکد',
            onPressed: _showBarcode,
            icon: const AppImage(
              'barcode_scanner_yogurt_cup',
              height: 32,
              width: 32,
              cacheWidth: 96,
              fallback: Icon(Icons.qr_code_scanner),
            ),
          ),
          IconButton(
            tooltip: 'عکس غذا',
            onPressed: _pickPhoto,
            icon: const AppImage(
              'photo_food_recognition_camera',
              height: 32,
              width: 32,
              cacheWidth: 96,
              fallback: Icon(Icons.photo_camera_outlined),
            ),
          ),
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
                    const Icon(
                      Icons.auto_awesome,
                      color: AppTheme.gold,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text(
                        'هوشمند بنویس',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _toggleVoice,
                      icon: const AppImage(
                        'voice_microphone_herbs',
                        height: 28,
                        width: 28,
                        cacheWidth: 84,
                        fallback: Icon(Icons.mic, size: 16),
                      ),
                      label: Text(_speech.isListening ? 'توقف' : 'صدا'),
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
                  ..._searchResults()
                      .take(8)
                      .map(
                        (f) => ListTile(
                          leading: f.image != null
                              ? AppImage(f.image!, height: 36)
                              : const Icon(Icons.restaurant),
                          title: Text(f.nameFa),
                          subtitle: Text(
                            '${Fmt.n(f.per100.kcal.round())} کیلوکالری در ۱۰۰ گرم',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () async {
                              final g = await _portionEditor(f, f.defaultGrams);
                              if (g != null && mounted) {
                                setState(
                                  () => _draft.add(_draftItemFromFood(f, g)),
                                );
                              }
                            },
                          ),
                        ),
                      ),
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
            for (var index = 0; index < _draft.length; index++)
              SoftCard(
                onTap: () => _editDraftItem(index),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _draft[index].item.nameFa,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${Fmt.n(_draft[index].item.grams.round())} گرم · '
                            '${Fmt.n(_draft[index].item.nutrients.kcal.round())} kcal',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.secondaryText(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ConfidenceChip(level: _draft[index].item.confidence),
                    IconButton(
                      icon: const Icon(
                        Icons.remove_circle_outline,
                        color: AppTheme.saffron,
                      ),
                      onPressed: () => setState(() => _draft.removeAt(index)),
                    ),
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
                  onPressed: _save,
                  child: const Text('ثبت وعده'),
                ),
              ),
            ),
    );
  }

  List<Food> _searchResults() {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) return const [];
    final db = AppState.foods;
    return searchFoods(Fa.normalize(q), db);
  }

  Widget _noResultRow(String q) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            'موردی پیدا نشد؛ می‌تونی غذای دلخواهت رو بسازی.',
            style: TextStyle(fontSize: 13),
          ),
        ),
        TextButton(onPressed: _addCustomFood, child: const Text('ساخت غذا')),
      ],
    ),
  );

  Future<void> _toggleVoice() async {
    if (_speech.isListening) {
      await _speech.stop();
      if (mounted) setState(() {});
      return;
    }
    if (_speechStarting) return;
    setState(() => _speechStarting = true);
    try {
      if (!_speechAvailable) {
        _speechAvailable = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if (status == SpeechToText.notListeningStatus ||
                status == SpeechToText.doneStatus) {
              setState(() {});
            }
          },
          onError: (error) {
            if (!mounted) return;
            setState(() {});
            if (error.permanent || error.errorMsg.contains('permission')) {
              _showVoiceMessage(
                'دسترسی میکروفون یا گفتار فعال نیست؛ متن غذا را دستی بنویس.',
              );
            }
          },
        );
        if (_speechAvailable) {
          final locales = await _speech.locales();
          _speechLocaleId = locales
              .where(
                (locale) => locale.localeId
                    .toLowerCase()
                    .replaceAll('-', '_')
                    .startsWith('fa'),
              )
              .firstOrNull
              ?.localeId;
        }
      }
      if (!_speechAvailable) {
        _showVoiceMessage(
          'تشخیص گفتار روی این دستگاه در دسترس نیست؛ متن غذا را دستی بنویس.',
        );
        return;
      }
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _textCtrl.value = _textCtrl.value.copyWith(
              text: result.recognizedWords,
              selection: TextSelection.collapsed(
                offset: result.recognizedWords.length,
              ),
              composing: TextRange.empty,
            );
          });
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          onDevice: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: const Duration(seconds: 30),
          pauseFor: const Duration(seconds: 4),
          localeId: _speechLocaleId ?? 'fa_IR',
          contextualPhrases: const [
            'قورمه سبزی',
            'کباب',
            'مرغ',
            'برنج',
            'تخم مرغ',
            'ماست',
            'پنیر',
            'روغن زیتون',
          ],
        ),
      );
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        _showVoiceMessage('شروع تشخیص گفتار ممکن نشد؛ متن غذا را دستی بنویس.');
      }
    } finally {
      if (mounted) setState(() => _speechStarting = false);
    }
  }

  void _showVoiceMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showBarcode() async {
    final mode = await showModalBottomSheet<_BarcodeInputMode>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'بارکد محصول',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner_outlined),
              title: const Text('اسکن زنده بارکد'),
              subtitle: const Text('خواندن مداوم و آفلاین با دوربین'),
              onTap: () => Navigator.pop(ctx, _BarcodeInputMode.live),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('گرفتن عکس از بارکد'),
              subtitle: const Text('اسکن آفلاین EAN، UPC، Code 128 و QR'),
              onTap: () => Navigator.pop(ctx, _BarcodeInputMode.camera),
            ),
            ListTile(
              leading: const Icon(Icons.keyboard_outlined),
              title: const Text('ورود دستی کد'),
              onTap: () => Navigator.pop(ctx, _BarcodeInputMode.manual),
            ),
          ],
        ),
      ),
    );
    if (!mounted || mode == null) return;
    final code = switch (mode) {
      _BarcodeInputMode.live => await _scanBarcodeLive(),
      _BarcodeInputMode.camera => await _captureBarcode(),
      _BarcodeInputMode.manual => await _showManualBarcodeDialog(),
    };
    if (!mounted) return;
    final normalizedCode = code == null ? null : _normalizeBarcode(code);
    if (normalizedCode == null || normalizedCode.isEmpty) return;
    await _useBarcode(normalizedCode);
  }

  Future<String?> _showManualBarcodeDialog() async {
    return showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = TextEditingController();
        return SafeArea(
          child: AlertDialog(
            title: const Text('ورود دستی بارکد'),
            content: TextField(
              controller: c,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'کد بارکد را وارد کن',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('انصراف'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, c.text),
                child: const Text('جستجو'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<String?> _captureBarcode() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 100,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      final code = decodeFoodBarcode(bytes);
      if (code == null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'بارکد خوانده نشد؛ تصویر را واضح‌تر بگیر یا کد را دستی وارد کن.',
            ),
          ),
        );
      }
      return code;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('دوربین در دسترس نیست؛ کد را دستی وارد کن.'),
          ),
        );
      }
      return null;
    }
  }

  Future<String?> _scanBarcodeLive() async {
    final code = await pushScoped<String?>(
      context,
      const BarcodeScannerScreen(),
    );
    if (code == null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('بارکدی پیدا نشد؛ عکس بگیر یا کد را دستی وارد کن.'),
        ),
      );
    }
    return code;
  }

  String _normalizeBarcode(String code) {
    return Fa.normalize(code).replaceAll(RegExp(r'[^0-9]'), '');
  }

  Future<void> _useBarcode(String normalizedCode) async {
    final hit = s.data.barcodeProducts[normalizedCode];
    final bundled = barcodeCatalogue
        .where((e) => e.barcode == normalizedCode)
        .firstOrNull;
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
      await _createUserFoodFromBarcode(normalizedCode);
    }
  }

  Future<void> _createUserFoodFromBarcode(String code) async {
    final saved = await pushScoped<bool>(
      context,
      CustomFoodScreen(barcode: code),
    );
    if (saved == true && mounted) {
      setState(() {});
    }
  }

  /// Photo recognition flow (spec §5.8): acquire → classify → confirm
  /// candidate → portion editor → draft. The photo never persists on disk.
  Future<void> _pickPhoto() async {
    final bytes = await photoAcquirer(context);
    if (bytes == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('عکسی گرفته نشد؛ غذای نزدیک رو خودت جستجو کن.'),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    final result = await _classifyWithProgress(bytes);
    if (!mounted || result == null) return; // cancelled while processing
    if (result.lowConfidence) {
      final fallback =
          result.messageFa ??
          (result.isEmpty
              ? 'مورد مناسبی پیدا نشد؛ اسم غذا را دستی جستجو کن.'
              : 'این فقط یک حدس کم‌اطمینان است؛ غذا را دستی بررسی کن.');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(fallback)));
      if (result.isEmpty) {
        _showSearchFor('');
      } else {
        _showSearchFor(result.candidates.first.food.nameFa);
      }
      return;
    }
    await _showCandidates(result, picked: 0);
  }

  Future<ClassificationResult?> _classifyWithProgress(Uint8List bytes) async {
    final done = Completer<ClassificationResult?>();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('در حال بررسی عکس روی گوشی…'),
        content: Row(
          children: [
            const SizedBox.square(
              dimension: 26,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'مدل فقط اسم غذا را حدس می‌زند؛ مقدار و روغن را خودت تنظیم کن. '
                'عکس روی گوشی پردازش می‌شود و ارسال نمی‌شود.',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              done.complete(null);
            },
            child: const Text('انصراف'),
          ),
        ],
      ),
    );
    ClassificationResult result;
    try {
      result = await FoodClassifier.instance.classify(bytes);
    } catch (_) {
      result = const ClassificationResult(
        [],
        messageFa: 'تشخیص عکس انجام نشد؛ اسم غذا را دستی جستجو کن.',
      );
    }
    if (done.isCompleted) return null; // cancelled mid-flight
    if (mounted) Navigator.pop(context); // dismiss progress dialog
    return result;
  }

  /// Candidate chooser: show current candidate, offer the next ones when the
  /// user says «درست نیست», and a manual-search escape hatch (§5.8 #6).
  Future<void> _showCandidates(
    ClassificationResult result, {
    required int picked,
  }) async {
    if (!mounted) return;
    if (picked >= result.candidates.length) {
      _showSearchFor('');
      return;
    }
    final c = result.candidates[picked];
    final est = kcalEstimate(c.food, c.food.defaultGrams);
    final nutrients = c.food.forGrams(c.food.defaultGrams);
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('این غذا رو می‌بینم؟'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SoftCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.food.nameFa,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        if (c.modelLabel != null) ...[
                          const SizedBox(height: 3),
                          Text(
                            'حدس مدل: ${c.modelLabel} · ${Fmt.n((c.score * 100).round())}٪',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.tertiaryText(context),
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          'حدود ${est.displayFa} کیلوکالری در هر وعده',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.secondaryText(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'برای ${Fmt.n(c.food.defaultGrams.round())} گرم: '
                          'پروتئین ${Fmt.macroGrams(nutrients.protein)} · '
                          'کربوهیدرات ${Fmt.macroGrams(nutrients.carbs)} · '
                          'چربی ${Fmt.macroGrams(nutrients.fat)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.secondaryText(context),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'برآورد از جدول برنامه است؛ مقدار غذا از روی عکس سنجیده نمی‌شود.',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppTheme.tertiaryText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ConfidenceChip(level: c.confidence),
                ],
              ),
            ),
            if (picked == 0 && result.candidates.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'اگر درست نیست، گزینه‌های بعدی رو ببین (${result.candidates.length - 1 - picked} مورد بیشتر).',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.tertiaryText(context),
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'search'),
            child: const Text('جستجوی دستی'),
          ),
          if (picked + 1 < result.candidates.length)
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'next'),
              child: const Text('درست نیست'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'ok'),
            child: const Text('آره، همینه'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'ok':
        final g = await _portionEditor(c.food, c.food.defaultGrams);
        if (g != null && mounted) {
          setState(() => _draft.add(_draftItemFromFood(c.food, g)));
        }
      case 'next':
        await _showCandidates(result, picked: picked + 1);
      case 'search':
        _showSearchFor(c.food.nameFa);
      default: // dismissed
        break;
    }
  }

  Future<void> _addCustomFood() async {
    await pushScoped<bool>(context, const CustomFoodScreen());
    if (mounted) setState(() {});
  }

  Future<void> _editDraftItem(int index) async {
    final draft = _draft[index];
    final food = s.foodById(draft.item.foodId);
    if (food == null) return;
    final grams = await _portionEditor(food, draft.item.grams);
    if (grams == null || !mounted) return;
    final item = draft.item;
    setState(() {
      _draft[index] = _DraftItem(
        MealItem(
          uid: item.uid,
          foodId: item.foodId,
          nameFa: item.nameFa,
          grams: grams,
          nutrients: food.forGrams(grams),
          confidence: item.confidence,
          fromUserFood: item.fromUserFood,
          userFoodId: item.userFoodId,
        ),
      );
    });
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
    final nutrients = widget.food.forGrams(_effective);
    final state = AppScope.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'مقدار مصرف — ${widget.food.nameFa}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 12),
            Text(
              '${Fmt.n(_grams.round())} گرم',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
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
                        final cal =
                            state.data.profile.calibration[u.id] ?? u.grams;
                        setState(() => _grams += cal);
                      },
                    ),
                ActionChip(
                  label: const Text('−۱۰ گرم'),
                  onPressed: () =>
                      setState(() => _grams = (_grams - 10).clamp(10, 2000)),
                ),
              ],
            ),
            if (widget.food.oilSensitive) ...[
              const SizedBox(height: 12),
              const Text(
                'میزان روغن',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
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
                        Text(
                          'کالری تخمینی: ${est.displayFa} کیلوکالری',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            Text(
                              'پروتئین ${Fmt.macroGrams(nutrients.protein)}',
                            ),
                            Text(
                              'کربوهیدرات ${Fmt.macroGrams(nutrients.carbs)}',
                            ),
                            Text('چربی ${Fmt.macroGrams(nutrients.fat)}'),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'برآورد از جدول غذایی داخل برنامه؛ مقدار واقعی می‌تواند فرق کند.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.tertiaryText(context),
                          ),
                        ),
                        if (est.isRange)
                          Text(
                            'بازه به‌دلیل نامعلوم بودن مقدار/روغن',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.tertiaryText(context),
                            ),
                          ),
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
                    child: const Text('انصراف'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, _effective),
                    child: const Text('افزودن'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
