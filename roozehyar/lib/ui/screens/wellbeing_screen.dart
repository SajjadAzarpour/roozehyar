/// «حال امروز من» — wellbeing check-in (spec screen 24).
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/safety/safety.dart';
import '../motion.dart';
import '../widgets/common.dart';

class WellbeingScreen extends StatefulWidget {
  const WellbeingScreen({super.key});
  @override
  State<WellbeingScreen> createState() => _WellbeingScreenState();
}

class _WellbeingScreenState extends State<WellbeingScreen> {
  int? hunger;
  int? energy;
  int? mood;
  int? sleep;
  bool headache = false, dizziness = false, weakness = false;
  final _note = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      final w = AppScope.of(context).wellbeingFor(todayKey());
      if (w != null) {
        _hasSavedEntry = true;
        hunger = w.hunger;
        energy = w.energy;
        mood = w.mood;
        sleep = w.sleepQuality;
        headache = w.headache;
        dizziness = w.dizziness;
        weakness = w.weakness;
        _note.text = w.note ?? '';
      }
    }
  }

  bool _loaded = false;
  bool _hasSavedEntry = false;
  static const _moodNames = ['بد', 'ضعیف', 'معمولی', 'خوب', 'عالی'];

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (hunger == null || energy == null || mood == null || sleep == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('همه موارد را کامل کن.')));
      return;
    }
    await AppScope.of(context).logWellbeing(
      WellbeingEntry(
        dateKey: todayKey(),
        hunger: hunger!,
        energy: energy!,
        mood: mood!,
        sleepQuality: sleep!,
        headache: headache,
        dizziness: dizziness,
        weakness: weakness,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
    if (!mounted) return;
    Motion.success();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PersianAppBar(
        title: 'حال امروز من',
        subtitle: JalaliDate.today().monthName,
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_wellbeing',
        decorationAsset: 'page_decor_wellbeing',
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _overview(context),
            const SizedBox(height: 10),
            _group(
              'میزان گرسنگی',
              hunger,
              (v) => setState(() => hunger = v),
              ['خیلی', 'زیاد', 'معمولی', 'کم', 'نیست'],
              image: 'hunger_bowl_slider',
            ),
            _group(
              'سطح انرژی',
              energy,
              (v) => setState(() => energy = v),
              ['بی‌حال', 'کم', 'معمولی', 'خوب', 'عالی'],
              image: 'energy_saffron_lightning',
            ),
            _moodPicker(context),
            _group(
              'کیفیت خواب',
              sleep,
              (v) => setState(() => sleep = v),
              ['خیلی بد', 'بد', 'معمولی', 'خوب', 'عالی'],
              image: 'sleep_moon_cloud',
            ),
            const SizedBox(height: 10),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'علائم امروز',
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppTheme.goldLight
                          : AppTheme.emeraldDark,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'مواردی را که امروز تجربه کردی مشخص کن.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.6,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                  SwitchListTile(
                    value: headache,
                    onChanged: (v) => setState(() => headache = v),
                    title: const Text('سردرد'),
                    dense: true,
                  ),
                  SwitchListTile(
                    value: dizziness,
                    onChanged: (v) => setState(() => dizziness = v),
                    title: const Text('سرگیجه'),
                    dense: true,
                  ),
                  SwitchListTile(
                    value: weakness,
                    onChanged: (v) => setState(() => weakness = v),
                    title: const Text('ضعف'),
                    dense: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'یادداشت (اختیاری)',
                hintText: 'دوست داری از امروز چه چیزی یادت بماند؟',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              SafetyCopy.notice,
              style: TextStyle(
                fontSize: 12,
                color: AppTheme.secondaryText(context),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _save, child: const Text('ثبت')),
          ],
        ),
      ),
    );
  }

  Widget _overview(BuildContext context) {
    final selected = [
      hunger,
      energy,
      mood,
      sleep,
    ].where((value) => value != null).length;
    final tint = Theme.of(context).colorScheme.primary;
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            child: LayoutBuilder(
              builder: (context, constraints) => AppImage(
                'persian_wellbeing_tea_v1',
                key: const ValueKey('wellbeing-tea-scene'),
                height: (constraints.maxWidth * .6).clamp(180.0, 240.0),
                width: double.infinity,
                fit: BoxFit.cover,
                cacheWidth: 1080,
                fallback: const AppImage('wellbeing_mood_orbs', height: 180),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  JalaliDate.today().longFa,
                  style: TextStyle(
                    fontSize: 11,
                    color: tint,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'یک مکث، برای خودت',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _hasSavedEntry
                      ? 'ثبت امروزت اینجاست؛ می‌توانی آن را ویرایش کنی.'
                      : 'گرسنگی، انرژی، خلق‌وخو و خوابت را با حس خودت ثبت کن.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.7,
                    color: AppTheme.secondaryText(context),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '${Fmt.n(selected)} از ${Fmt.n(4)} بخش انتخاب شده',
                  key: const ValueKey('wellbeing-selection-count'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: tint,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final value in [hunger, energy, mood, sleep]) ...[
                      Expanded(
                        child: AnimatedContainer(
                          height: 5,
                          duration: Motion.reduced(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          decoration: BoxDecoration(
                            color: value != null
                                ? tint
                                : tint.withValues(alpha: .12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _moodPicker(BuildContext context) {
    const faces = [
      Icons.sentiment_very_dissatisfied_rounded,
      Icons.sentiment_dissatisfied_rounded,
      Icons.sentiment_neutral_rounded,
      Icons.sentiment_satisfied_alt_rounded,
      Icons.sentiment_very_satisfied_rounded,
    ];
    final tint = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'خلق‌وخو',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: tint,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              mood == null
                  ? 'کدام چهره به حال امروزت نزدیک‌تر است؟'
                  : 'حال انتخابی: ${_moodNames[mood! - 1]}',
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: AppTheme.secondaryText(context),
              ),
            ),
            const AppImage(
              'wellbeing_mood_orbs',
              height: 110,
              width: double.infinity,
              cacheWidth: 900,
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                final largeText =
                    MediaQuery.textScalerOf(context).scale(12) > 18;
                final columns = largeText
                    ? 2
                    : (constraints.maxWidth >= 320 ? 5 : 3);
                final width =
                    (constraints.maxWidth - (columns - 1) * 8) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var index = 0; index < _moodNames.length; index++)
                      SizedBox(
                        width: width,
                        child: Semantics(
                          selected: mood == index + 1,
                          child: OutlinedButton(
                            key: ValueKey('wellbeing-mood-${index + 1}'),
                            onPressed: () {
                              Motion.selection();
                              setState(() => mood = index + 1);
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 4,
                              ),
                              backgroundColor: mood == index + 1
                                  ? tint.withValues(alpha: .12)
                                  : Colors.transparent,
                              foregroundColor: mood == index + 1
                                  ? tint
                                  : AppTheme.secondaryText(context),
                              side: BorderSide(
                                color: mood == index + 1
                                    ? tint
                                    : AppTheme.subtleBorder(context),
                                width: mood == index + 1 ? 1.5 : 1,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(faces[index], size: 32),
                                const SizedBox(height: 6),
                                Text(
                                  _moodNames[index],
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _group(
    String label,
    int? value,
    ValueChanged<int> on,
    List<String> names, {
    String? image,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: SoftCard(
        child: Column(
          children: [
            Row(
              children: [
                if (image != null) ...[
                  AppImage(
                    image,
                    height: 100,
                    width: 94,
                    fit: BoxFit.contain,
                    cacheWidth: 300,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        value == null ? 'انتخاب کن' : names[value - 1],
                        style: TextStyle(
                          color: AppTheme.secondaryText(context),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Slider(
              key: ValueKey('wellbeing-slider-$image'),
              value: (value ?? 3).toDouble(),
              min: 1,
              max: 5,
              divisions: 4,
              label: value == null ? 'انتخاب کن' : names[value - 1],
              semanticFormatterCallback: (v) => names[v.round() - 1],
              onChanged: (v) => on(v.round()),
              onChangeEnd: (v) => on(v.round()),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(names.first, style: const TextStyle(fontSize: 11)),
                Text(names.last, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
