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
import '../../data/food_recipes.dart';
import '../../data/models.dart';
import '../../domain/barcode/barcode_decoder.dart';
import '../../domain/food/food.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../domain/parser/food_parser.dart';
import '../../domain/parser/food_suggestions.dart';
import '../../domain/vision/food_classifier.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import '../widgets/food_artwork.dart';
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

class _AddMealScreenState extends State<AddMealScreen>
    with WidgetsBindingObserver {
  final _textCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  final _textFocus = FocusNode();
  final _searchFocus = FocusNode();
  final _smartEntryKey = GlobalKey();
  final _searchEntryKey = GlobalKey();
  final _latestDraftKey = GlobalKey();
  final _mealScroll = ScrollController();
  List<Food>? _indexedFoods;
  FoodSuggestionIndex? _suggestionIndex;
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
    WidgetsBinding.instance.addObserver(this);
    _textFocus.addListener(_entryFocusChanged);
    _searchFocus.addListener(_entryFocusChanged);
    final meal = widget.editingMeal;
    if (meal != null) {
      _draft.addAll(meal.items.map(_DraftItem.new));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_speech.isListening) unawaited(_speech.stop());
    _textFocus
      ..removeListener(_entryFocusChanged)
      ..dispose();
    _searchFocus
      ..removeListener(_entryFocusChanged)
      ..dispose();
    _textCtrl.dispose();
    _searchCtrl.dispose();
    _mealScroll.dispose();
    super.dispose();
  }

  AppState get s => AppScope.of(context);

  bool get _entryHasFocus => _textFocus.hasFocus || _searchFocus.hasFocus;

  FoodSuggestionIndex get _foodIndex {
    final foods = AppState.foods;
    if (!identical(_indexedFoods, foods)) {
      _indexedFoods = foods;
      _suggestionIndex = FoodSuggestionIndex(foods);
    }
    return _suggestionIndex!;
  }

  void _entryFocusChanged() {
    if (!mounted) return;
    setState(() {});
    _revealEntry();
  }

  void _typingChanged(String _) {
    setState(() {});
    _revealEntry();
  }

  @override
  void didChangeMetrics() {
    if (mounted) _revealEntry();
  }

  void _revealEntry() {
    if (!_entryHasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_entryHasFocus) return;
      final entryContext =
          (_searchFocus.hasFocus ? _searchEntryKey : _smartEntryKey)
              .currentContext;
      if (entryContext != null) {
        Scrollable.ensureVisible(entryContext, alignment: 0.05);
      }
    });
  }

  Future<void> _chooseFood(Food food, {bool fromSmartEntry = false}) async {
    final precedingText = fromSmartEntry
        ? smartFoodTextBeforeCurrentSuggestion(_textCtrl.text)
        : '';
    final parsed = fromSmartEntry
        ? parseFoodText(
            _textCtrl.text,
            [food],
            servingUnits,
            calibration: s.data.profile.calibration,
          )
        : null;
    final suggested = parsed?.matches.lastOrNull?.grams ?? food.defaultGrams;
    final grams = await _portionEditor(food, suggested);
    if (grams == null || !mounted) return;
    // A modal can restore its former field focus on dismissal. Keep the newly
    // added draft visible; the remaining-text action explicitly resumes entry.
    FocusScope.of(context).unfocus();
    setState(() {
      _draft.add(_draftItemFromFood(food, grams));
      if (fromSmartEntry) {
        _textCtrl.value = TextEditingValue(
          text: precedingText,
          selection: TextSelection.collapsed(offset: precedingText.length),
        );
      }
    });
    _revealDraft();
    if (precedingText.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: const Text(
              'غذای انتخاب‌شده اضافه شد؛ بخش اول نوشته‌ات هنوز ثبت نشده است.',
            ),
            action: SnackBarAction(
              label: 'ادامه ثبت',
              onPressed: () {
                if (!mounted || !_mealScroll.hasClients) return;
                _mealScroll.jumpTo(0);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _textFocus.requestFocus();
                });
              },
            ),
          ),
        );
    }
  }

  void _revealDraft({int attempt = 0}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _draft.isEmpty || !_mealScroll.hasClients) return;
      final draftContext = _latestDraftKey.currentContext;
      if (draftContext != null) {
        Scrollable.ensureVisible(draftContext, alignment: 0.05);
      } else if (attempt < 3) {
        _mealScroll.jumpTo(_mealScroll.position.maxScrollExtent);
        _revealDraft(attempt: attempt + 1);
        // When an estimated extent hasn't changed, jumpTo emits no scroll
        // update. Still build the next lazy child before trying its key again.
        WidgetsBinding.instance.scheduleFrame();
      }
    });
  }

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
    final previousCount = _draft.length;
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
    } else {
      FocusScope.of(context).unfocus();
    }
    setState(() => _textCtrl.clear());
    if (_draft.length > previousCount && parsed.unmatchedWords.isEmpty) {
      _revealDraft();
    }
  }

  void _showSearchFor(String q) {
    _textFocus.unfocus();
    _searchCtrl.text = q;
    setState(() => _searching = true);
  }

  Future<double?> _portionEditor(Food food, double suggestedGrams) async {
    FocusScope.of(context).unfocus();
    Motion.reveal();
    final g = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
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
    Celebration.burst(context, count: 70, sound: false);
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
    final results = _searching ? _searchResults() : const <Food>[];
    final smartQuery = smartFoodSuggestionQuery(_textCtrl.text, servingUnits);
    final suggestions = _foodIndex.search(smartQuery, limit: 5);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: PersianAppBar(
        title: widget.editingMeal == null ? 'ثبت غذا' : 'ویرایش وعده',
        subtitle: 'غذا را بنویس، عکس بگیر یا بارکد را بخوان',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_food',
        decorationAsset: 'page_decor_food',
        child: ListView(
          key: const ValueKey('add-meal-list'),
          controller: _mealScroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final stack =
                    constraints.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(14) > 21;
                final camera = _MealEntryAction(
                  key: const ValueKey('add-meal-photo-action'),
                  tooltip: 'عکس غذا',
                  title: 'عکس غذا',
                  subtitle: 'دوربین یا گالری',
                  asset: 'photo_food_recognition_camera',
                  icon: Icons.photo_camera_outlined,
                  color: colors.primary,
                  onTap: _pickPhoto,
                  compact: !stack,
                );
                final barcode = _MealEntryAction(
                  key: const ValueKey('add-meal-barcode-action'),
                  tooltip: 'بارکد',
                  title: 'اسکن بارکد',
                  subtitle: 'محصولات بسته‌بندی',
                  asset: 'barcode_scanner_yogurt_cup',
                  icon: Icons.qr_code_scanner,
                  color: colors.secondary,
                  onTap: _showBarcode,
                  compact: !stack,
                );
                if (stack) {
                  return Column(
                    children: [camera, const SizedBox(height: 10), barcode],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: camera),
                    const SizedBox(width: 12),
                    Expanded(child: barcode),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            if (!_searching)
              SoftCard(
                key: _smartEntryKey,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          color: colors.secondary,
                          size: 19,
                        ),
                        const SizedBox(width: 7),
                        const Expanded(
                          child: Text(
                            'هوشمند بنویس',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _speechStarting ? null : _toggleVoice,
                          icon: const AppImage(
                            'voice_microphone_herbs',
                            height: 30,
                            width: 30,
                            cacheWidth: 90,
                            fallback: Icon(Icons.mic, size: 20),
                          ),
                          label: Text(_speech.isListening ? 'توقف' : 'صدا'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: const ValueKey('smart-food-input'),
                      controller: _textCtrl,
                      focusNode: _textFocus,
                      minLines: 1,
                      maxLines: 2,
                      textInputAction: TextInputAction.search,
                      keyboardType: TextInputType.text,
                      keyboardAppearance: Theme.of(context).brightness,
                      enableSuggestions: true,
                      autocorrect: false,
                      scrollPadding: const EdgeInsets.only(bottom: 160),
                      onChanged: _typingChanged,
                      onSubmitted: (_) => _parseSmart(),
                      decoration: _foodInputDecoration(
                        context,
                        hint: 'مثلاً: یه بشقاب قورمه سبزی با ۱۰ قاشق برنج',
                        label: 'نام غذا و مقدار',
                        onClear: _textCtrl.text.isEmpty
                            ? null
                            : () => setState(() => _textCtrl.clear()),
                      ),
                    ),
                    if (smartQuery.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'پیشنهاد برای «$smartQuery»',
                        style: TextStyle(
                          color: colors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (suggestions.isEmpty)
                        _noResultRow(smartQuery)
                      else
                        for (final food in suggestions)
                          _FoodSuggestionRow(
                            key: ValueKey('food-suggestion-${food.id}'),
                            food: food,
                            onTap: () =>
                                _chooseFood(food, fromSmartEntry: true),
                          ),
                    ] else ...[
                      const SizedBox(height: 8),
                      Text(
                        'با اولین حرف، غذاهای مشابه را همین‌جا می‌بینی.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.secondaryText(context),
                          height: 1.7,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    FilledButton.tonalIcon(
                      key: const ValueKey('smart-food-submit'),
                      onPressed: _textCtrl.text.trim().isEmpty
                          ? null
                          : _parseSmart,
                      icon: const Icon(Icons.playlist_add_check_rounded),
                      label: const Text('بررسی مقدار و افزودن'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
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
            if (_searching) ...[
              SoftCard(
                key: _searchEntryKey,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const ValueKey('food-search-input'),
                      controller: _searchCtrl,
                      focusNode: _searchFocus,
                      autofocus: true,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.search,
                      keyboardAppearance: Theme.of(context).brightness,
                      enableSuggestions: true,
                      autocorrect: false,
                      scrollPadding: const EdgeInsets.only(bottom: 160),
                      onChanged: _typingChanged,
                      onSubmitted: (_) => _searchFocus.unfocus(),
                      decoration: _foodInputDecoration(
                        context,
                        hint: 'جست‌وجوی غذای ایرانی',
                        label: 'جست‌وجوی غذا',
                        onClear: () {
                          _searchFocus.unfocus();
                          setState(() {
                            _searching = false;
                            _searchCtrl.clear();
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      results.isNotEmpty
                          ? 'غذایت را انتخاب کن، مقدارش را خودت تعیین کن'
                          : 'یک حرف بنویس تا پیشنهادها را ببینی.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.7,
                        color: AppTheme.secondaryText(context),
                      ),
                    ),
                    if (results.isEmpty && _searchCtrl.text.trim().isNotEmpty)
                      _noResultRow(_searchCtrl.text),
                    if (_searchFocus.hasFocus)
                      for (final food in results.take(8))
                        _FoodSuggestionRow(
                          key: ValueKey('search-food-${food.id}'),
                          food: food,
                          onTap: () => _chooseFood(food),
                        ),
                  ],
                ),
              ),
              if (!_searchFocus.hasFocus)
                for (final food in results.take(8))
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: _FoodSearchCard(
                      food: food,
                      onAdd: () => _chooseFood(food),
                    ),
                  ),
            ],
            if (!_searching)
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _showSearchFor(''),
                    icon: const Icon(Icons.search),
                    label: const Text('جست‌وجوی غذای ایرانی'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _addCustomFood,
                    icon: const Icon(Icons.add),
                    label: const Text('غذای من'),
                  ),
                ],
              ),
            if (!_searching && _draft.isEmpty && !_entryHasFocus) ...[
              const SizedBox(height: 18),
              FoodArtwork(
                food: s.foodById('ghormeh-sabzi'),
                asset: 'ghormeh_sabzi_bowl',
                label: 'قورمه‌سبزی؛ نمونه‌ای از غذاهای سفره ایرانی',
                height: 164,
              ),
              const SizedBox(height: 8),
              Text(
                'سفره‌ات را با خیال راحت ثبت کن',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (_draft.isNotEmpty) ...[
              const DecorDivider(label: 'وعده در حال ثبت'),
              for (var index = 0; index < _draft.length; index++)
                Padding(
                  key: index == _draft.length - 1 ? _latestDraftKey : null,
                  padding: const EdgeInsets.only(top: 10),
                  child: _draftCard(index),
                ),
              const SizedBox(height: 10),
            ],
          ],
        ),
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

  List<Food> _searchResults() => _foodIndex.search(_searchCtrl.text);

  Widget _draftCard(int index) {
    final item = _draft[index].item;
    final food = s.foodById(item.foodId);
    final recipe = s.data.recipes
        .where((candidate) => item.foodId == 'recipe:${candidate.uid}')
        .firstOrNull;
    return _DraftFoodCard(
      item: item,
      food: food,
      asset: food?.image ?? recipe?.image,
      preparation: recipe == null
          ? null
          : FoodPreparation.fromUserRecipe(recipe, s.foodById),
      onEdit: () => _editDraftItem(index),
      onRemove: () => setState(() => _draft.removeAt(index)),
    );
  }

  Widget _noResultRow(String q) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'غذایی با این نام پیدا نشد؛ می‌توانی غذای خودت را اضافه کنی.',
          style: TextStyle(
            fontSize: 13,
            height: 1.7,
            color: AppTheme.secondaryText(context),
          ),
        ),
        TextButton.icon(
          onPressed: _addCustomFood,
          icon: const Icon(Icons.add_circle_outline),
          label: const Text('ساخت غذا'),
        ),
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
    FocusScope.of(context).unfocus();
    Motion.reveal();
    final mode = await showModalBottomSheet<_BarcodeInputMode>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('barcode-options-scroll'),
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
    Motion.reveal();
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
                onPressed: () {
                  Motion.dismiss();
                  Navigator.pop(ctx);
                },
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
      if (mounted) Motion.capture();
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
        _revealDraft();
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
    FocusScope.of(context).unfocus();
    Motion.reveal();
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
    Motion.capture();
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
          _revealDraft();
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
    FocusScope.of(context).unfocus();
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

InputDecoration _foodInputDecoration(
  BuildContext context, {
  required String hint,
  required String label,
  VoidCallback? onClear,
}) {
  final colors = Theme.of(context).colorScheme;
  return InputDecoration(
    labelText: label,
    hintText: hint,
    hintMaxLines: 2,
    hintStyle: TextStyle(
      fontSize: 13,
      color: AppTheme.tertiaryText(context),
      height: 1.6,
    ),
    filled: true,
    fillColor: colors.primary.withValues(alpha: 0.045),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    prefixIcon: Icon(Icons.search_rounded, color: colors.primary),
    suffixIcon: onClear == null
        ? null
        : IconButton(
            tooltip: 'پاک کردن متن',
            onPressed: onClear,
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: colors.primary.withValues(alpha: 0.18)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: colors.primary, width: 1.8),
    ),
  );
}

class _MealEntryAction extends StatelessWidget {
  const _MealEntryAction({
    super.key,
    required this.tooltip,
    required this.title,
    required this.subtitle,
    required this.asset,
    required this.icon,
    required this.color,
    required this.onTap,
    required this.compact,
  });

  final String tooltip;
  final String title;
  final String subtitle;
  final String asset;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final illustration = ExcludeSemantics(
      child: AppImage(
        asset,
        height: 64,
        width: 64,
        cacheWidth: 192,
        fallback: Icon(icon, size: 38, color: color),
      ),
    );
    final text = Column(
      crossAxisAlignment: compact
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          title,
          textAlign: compact ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          textAlign: compact ? TextAlign.center : TextAlign.start,
          style: TextStyle(
            color: AppTheme.secondaryText(context),
            fontSize: 11,
            height: 1.6,
          ),
        ),
      ],
    );
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                border: Border.all(color: color.withValues(alpha: 0.22)),
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withValues(alpha: 0.09),
                    color.withValues(alpha: 0.025),
                  ],
                ),
              ),
              child: compact
                  ? Column(
                      children: [illustration, const SizedBox(height: 6), text],
                    )
                  : Row(
                      children: [
                        illustration,
                        const SizedBox(width: 14),
                        Expanded(child: text),
                        Icon(Icons.chevron_left_rounded, color: color),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FoodSuggestionRow extends StatelessWidget {
  const _FoodSuggestionRow({
    super.key,
    required this.food,
    required this.onTap,
  });
  final Food food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: colors.primary.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: food.image == null
                      ? SizedBox(
                          width: 46,
                          height: 46,
                          child: Icon(
                            Icons.restaurant_rounded,
                            color: colors.primary,
                          ),
                        )
                      : AppImage(
                          food.image!,
                          width: 46,
                          height: 46,
                          cacheWidth: 138,
                          fallback: const Icon(Icons.restaurant_rounded),
                        ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        food.nameFa,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                          color: colors.primary,
                        ),
                      ),
                      Text(
                        food.group.labelFa,
                        style: TextStyle(
                          fontSize: 10,
                          color: AppTheme.secondaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.add_circle_outline_rounded, color: colors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DraftItem {
  _DraftItem(this.item);
  final MealItem item;
}

class _FoodSearchCard extends StatelessWidget {
  const _FoodSearchCard({required this.food, required this.onAdd});
  final Food food;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          food.nameFa,
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _FoodMetaBadge(label: food.group.labelFa),
            ConfidenceChip(level: food.confidence),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '${Fmt.n(food.per100.kcal.round())} کیلوکالری در ۱۰۰ گرم',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _FoodMetaBadge(
              label: 'پروتئین ${Fmt.macroGrams(food.per100.protein)}',
              icon: Icons.egg_outlined,
            ),
            _FoodMetaBadge(
              label: 'چربی ${Fmt.macroGrams(food.per100.fat)}',
              icon: Icons.water_drop_outlined,
            ),
            _FoodMetaBadge(
              label: 'کربو خالص ${Fmt.macroGrams(food.per100.netCarbs)}',
              icon: Icons.grain_outlined,
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          key: ValueKey('choose-food-${food.id}'),
          onPressed: onAdd,
          icon: const Icon(Icons.add_circle_outline, size: 19),
          label: const Text('انتخاب مقدار'),
        ),
      ],
    );
    return SoftCard(
      key: ValueKey('search-food-${food.id}'),
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sideBySide =
              constraints.maxWidth >= 520 &&
              MediaQuery.textScalerOf(context).scale(14) < 20;
          if (sideBySide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FoodArtwork(
                  food: food,
                  asset: food.image,
                  label: food.nameFa,
                  width: 220,
                  height: 190,
                ),
                const SizedBox(width: 18),
                Expanded(child: details),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FoodArtwork(
                food: food,
                asset: food.image,
                label: food.nameFa,
                height: 176,
              ),
              const SizedBox(height: 14),
              details,
            ],
          );
        },
      ),
    );
  }
}

class _DraftFoodCard extends StatelessWidget {
  const _DraftFoodCard({
    required this.item,
    required this.food,
    required this.preparation,
    required this.asset,
    required this.onEdit,
    required this.onRemove,
  });
  final MealItem item;
  final Food? food;
  final FoodPreparation? preparation;
  final String? asset;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => SoftCard(
    key: ValueKey('draft-food-${item.uid}'),
    onTap: onEdit,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FoodArtwork(
          food: food,
          preparation: preparation,
          asset: asset,
          label: item.nameFa,
          height: 150,
        ),
        const SizedBox(height: 12),
        Text(
          item.nameFa,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 7),
        if (food != null || preparation != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => showFoodDetail(
                context,
                label: item.nameFa,
                asset: asset,
                food: food,
                preparation: preparation,
              ),
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: const Text('مواد اولیه و دستور تهیه'),
            ),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _FoodMetaBadge(
              label: '${Fmt.n(item.grams.round())} گرم',
              icon: Icons.scale_outlined,
            ),
            _FoodMetaBadge(
              label: '${Fmt.n(item.nutrients.kcal.round())} کیلوکالری',
            ),
            ConfidenceChip(level: item.confidence),
          ],
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('تغییر مقدار'),
            ),
            IconButton(
              tooltip: 'حذف ${item.nameFa}',
              icon: const Icon(
                Icons.remove_circle_outline,
                color: AppTheme.saffron,
              ),
              onPressed: onRemove,
            ),
          ],
        ),
      ],
    ),
  );
}

class _FoodMetaBadge extends StatelessWidget {
  const _FoodMetaBadge({required this.label, this.icon});
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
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
          if (icon != null) ...[
            Icon(icon, size: 15, color: tint),
            const SizedBox(width: 5),
          ],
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
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 20,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 14),
            FoodArtwork(
              food: widget.food,
              asset: widget.food.image,
              label: widget.food.nameFa,
              height: 210,
            ),
            const SizedBox(height: 14),
            Text(
              'اندازه وعده‌ات را انتخاب کن',
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.secondaryText(context),
              ),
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
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final o in OilLevel.values)
                    ChoiceChip(
                      avatar: const Icon(Icons.water_drop_outlined, size: 18),
                      label: Text(switch (o) {
                        OilLevel.low => 'کم‌روغن',
                        OilLevel.normal => 'معمولی',
                        OilLevel.high => 'پرروغن',
                      }),
                      selected: _oil == o,
                      onSelected: (_) => setState(() => _oil = o),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            SoftCard(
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
                      _FoodMetaBadge(
                        label: 'پروتئین ${Fmt.macroGrams(nutrients.protein)}',
                        icon: Icons.egg_outlined,
                      ),
                      _FoodMetaBadge(
                        label: 'کربوهیدرات ${Fmt.macroGrams(nutrients.carbs)}',
                        icon: Icons.grain_outlined,
                      ),
                      _FoodMetaBadge(
                        label: 'چربی ${Fmt.macroGrams(nutrients.fat)}',
                        icon: Icons.water_drop_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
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
                  if (est.confidence != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: ConfidenceChip(level: est.confidence),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, constraints) {
                final cancel = OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('انصراف'),
                );
                final add = FilledButton(
                  onPressed: () => Navigator.pop(context, _effective),
                  child: const Text('افزودن'),
                );
                if (MediaQuery.textScalerOf(context).scale(14) > 19) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [add, const SizedBox(height: 8), cancel],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: cancel),
                    const SizedBox(width: 10),
                    Expanded(child: add),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
