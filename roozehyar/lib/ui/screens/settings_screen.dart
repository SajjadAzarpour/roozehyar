/// «تنظیمات» — targets editing, unit calibration, digits, theme, and data
/// deletion.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/app_sounds.dart';
import '../../core/app_music.dart';
import '../../core/persian/fa.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../domain/health/health_sync.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import 'subscription_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final p = s.data.profile;
    return Scaffold(
      appBar: const PersianAppBar(
        title: 'تنظیمات',
        subtitle: 'هدف‌ها، واحدها، پوسته و آفلاین‌بودن',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_features',
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SubscriptionSettingsCard(access: s.subscription),
            const SizedBox(height: 16),
            const ConceptHero(
              asset: 'settings_gear_sun',
              title: 'تنظیمات',
              subtitle: 'برنامه را مطابق نیازهای خودت تنظیم کن.',
              height: 280,
            ),
            const SizedBox(height: 10),
            const DecorDivider(label: 'هدف‌های من'),
            SoftCard(
              child: Column(
                children: [
                  _EditRow(
                    'کالری روزانه',
                    p.goalKcal.round().toString(),
                    (v) => _setKcal(context, s, v),
                  ),
                  _EditRow(
                    'پروتئین (گرم)',
                    p.macroTargets.protein.round().toString(),
                    (v) => _setMacro(context, s, 'p', v),
                  ),
                  _EditRow(
                    'چربی (گرم)',
                    p.macroTargets.fat.round().toString(),
                    (v) => _setMacro(context, s, 'f', v),
                  ),
                  _EditRow(
                    'کربوهیدرات خالص (گرم)',
                    p.macroTargets.netCarbs.round().toString(),
                    (v) => _setMacro(context, s, 'nc', v),
                  ),
                  _EditRow(
                    'فیبر (گرم)',
                    p.macroTargets.fiber.round().toString(),
                    (v) => _setMacro(context, s, 'fb', v),
                  ),
                  _EditRow(
                    'هدف آب (میلی‌لیتر)',
                    p.macroTargets.waterMl.round().toString(),
                    (v) => _setMacro(context, s, 'w', v),
                  ),
                  SwitchListTile(
                    value: s.data.hydrationEnabled,
                    onChanged: (v) async {
                      await s.setHydration(enabled: v);
                      Motion.toggle(v);
                    },
                    title: const Text('یادآوری آب'),
                    subtitle: const Text(
                      'در ساعت بیداری؛ در رمضان فقط بین افطار و سحر',
                    ),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  if (s.data.hydrationEnabled) ...[
                    SwitchListTile(
                      value: s.data.hydrationSkipFast,
                      onChanged: (v) async {
                        await s.setHydration(skipFast: v);
                        Motion.toggle(v);
                      },
                      title: const Text('در حین فست یادآوری نکن'),
                      subtitle: const Text(
                        'تا پایان پنجره هدف فستِ در جریان سکوت می‌کند',
                      ),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('فاصله یادآوری'),
                      trailing: Text(
                        '${Fmt.n(s.data.hydrationIntervalMin)} دقیقه',
                      ),
                      onTap: () => _pickHydrationInterval(context, s),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            const DecorDivider(label: 'فیلتر پیشنهادهای غذایی'),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'بودجه خرید',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final budget in const ['اقتصادی', 'معمولی', 'آزاد'])
                        ChoiceChip(
                          label: Text(budget),
                          selected: p.budget == budget,
                          onSelected: (_) => s.setBudget(budget),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'حساسیت‌ها و مواد نامطلوب',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  if (p.allergensFa.isEmpty)
                    Text(
                      'هنوز موردی ثبت نشده.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.secondaryText(context),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final allergen in p.allergensFa)
                          InputChip(
                            label: Text(allergen),
                            onDeleted: () => s.removeAllergen(allergen),
                          ),
                      ],
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => _addAllergen(context, s),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('افزودن مورد'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const DecorDivider(label: 'نمایش'),
            SwitchListTile(
              value: s.data.persianDigits,
              onChanged: (v) async {
                await s.setPersianDigits(v);
                Motion.toggle(v);
              },
              title: const Text('اعداد فارسی'),
              dense: true,
            ),
            SwitchListTile(
              value: s.data.darkMode,
              onChanged: (v) async {
                await s.setDarkMode(v);
                Motion.toggle(v);
              },
              title: const Text('حالت شب'),
              dense: true,
            ),
            const SizedBox(height: 10),
            const DecorDivider(label: 'صداهای ملایم'),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    key: const ValueKey('sound-enabled-switch'),
                    value: s.data.soundEnabled,
                    onChanged: (enabled) async {
                      try {
                        await s.setSoundEnabled(enabled);
                        Motion.toggle(enabled);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'تنظیم صدا ذخیره نشد؛ دوباره تلاش کن.',
                              ),
                            ),
                          );
                        }
                      }
                    },
                    title: const Text('صدای لمس و ثبت‌ها'),
                    subtitle: const Text(
                      'کوتاه و آرام؛ در حالت بی‌صدا پخش نمی‌شود',
                    ),
                    secondary: Icon(
                      s.data.soundEnabled
                          ? Icons.volume_down_outlined
                          : Icons.volume_off_outlined,
                    ),
                    contentPadding: EdgeInsets.zero,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final cue in const [
                        (UiSound.selection, 'لمس آرام'),
                        (UiSound.water, 'قطره آب'),
                        (UiSound.success, 'ثبت موفق'),
                        (UiSound.navigation, 'جابه‌جایی'),
                        (UiSound.reveal, 'باز شدن جزئیات'),
                        (UiSound.dismiss, 'بستن پنجره'),
                        (UiSound.toggleOn, 'روشن کردن'),
                        (UiSound.toggleOff, 'خاموش کردن'),
                        (UiSound.favorite, 'انتخاب دلخواه'),
                        (UiSound.undo, 'بازگرداندن'),
                        (UiSound.fastingStart, 'شروع فست'),
                        (UiSound.fastingComplete, 'پایان فست'),
                        (UiSound.capture, 'دریافت عکس'),
                      ])
                        OutlinedButton.icon(
                          key: ValueKey('sound-preview-${cue.$1.name}'),
                          onPressed: s.data.soundEnabled
                              ? () async {
                                  // A rapid second sample may be deliberately
                                  // suppressed; this does not imply a volume fault.
                                  await AppSounds.instance.play(cue.$1);
                                }
                              : null,
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: Text(cue.$2),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const DecorDivider(label: 'موسیقی آرام'),
            const _MusicCard(),
            const SizedBox(height: 10),
            const DecorDivider(label: 'سلامت دستگاه'),
            const _HealthCard(),
            const DecorDivider(label: 'کالیبراسیون قاشق‌ها'),
            SoftCard(
              child: Column(
                children: [
                  const Text(
                    'وزن قاشق‌های خودت رو تنظیم کن (گرم)',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  for (final u in _servingUnits)
                    ListTile(
                      dense: true,
                      title: Text(u.nameFa),
                      trailing: TextButton(
                        onPressed: () => _calibrate(context, s, u.id, u.nameFa),
                        child: Text(
                          '${Fmt.n((p.calibration[u.id] ?? u.grams).round())} g',
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const DecorDivider(label: 'داده‌های برنامه'),
            const SizedBox(height: 8),
            const SoftCard(
              child: Column(
                children: [
                  AppImage(
                    'backup_lock_phone',
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.contain,
                    cacheWidth: 720,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'اطلاعاتت روی همین دستگاه نگهداری می‌شود.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'پشتیبان‌گیری خودکار هنوز فعال نیست؛ پیش از حذف برنامه به نگهداری داده‌ها توجه کن.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, height: 1.6),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.saffron,
              ),
              onPressed: () => _erase(context, s),
              icon: const Icon(Icons.delete_forever_outlined),
              label: const Text('حذف کامل اطلاعات'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Future<void> _calibrate(
    BuildContext context,
    AppState s,
    String unitId,
    String name,
  ) async {
    final c = TextEditingController(
      text: (s.data.profile.calibration[unitId] ?? _unitGrams(unitId))
          .toStringAsFixed(0),
    );
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$name (گرم)'),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('ثبت'),
          ),
        ],
      ),
    );
    final g = double.tryParse(v ?? '');
    if (g != null && g > 0) await s.calibrateUnit(unitId, g);
  }

  Future<void> _addAllergen(BuildContext context, AppState s) async {
    final c = TextEditingController();
    try {
      final value = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('افزودن حساسیت یا ماده نامطلوب'),
          content: TextField(
            controller: c,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'مثلاً بادام‌زمینی یا لبنیات',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('افزودن'),
            ),
          ],
        ),
      );
      final normalized = Fa.normalize(value ?? '');
      if (normalized.isNotEmpty) await s.addAllergen(normalized);
    } finally {
      c.dispose();
    }
  }

  double _unitGrams(String id) => _servingUnits
      .firstWhere(
        (e) => e.id == id,
        orElse: () => (id: '', nameFa: '', grams: 0),
      )
      .grams;

  static final _servingUnits = <({String id, String nameFa, double grams})>[
    (id: 'qashogh_tea', nameFa: 'قاشق چای‌خوری', grams: 3),
    (id: 'qashogh_morabba', nameFa: 'قاشق مرباخوری', grams: 6),
    (id: 'qashogh_ghaza', nameFa: 'قاشق غذاخوری', grams: 12),
    (id: 'kafgire', nameFa: 'کفگیر', grams: 60),
    (id: 'malaqeh', nameFa: 'ملاقه', grams: 40),
    (id: 'piyaleh', nameFa: 'پیاله', grams: 220),
    (id: 'caseh', nameFa: 'کاسه', grams: 250),
    (id: 'ostokan', nameFa: 'استکان', grams: 200),
    (id: 'livân', nameFa: 'لیوان', grams: 240),
    (id: 'sekh', nameFa: 'سیخ', grams: 130),
    (id: 'boresh', nameFa: 'برش', grams: 60),
    (id: 'takah', nameFa: 'تکه', grams: 40),
    (id: 'loghmeh', nameFa: 'لقمه', grams: 30),
    (id: 'kaf_dast', nameFa: 'کف دست نان', grams: 30),
  ];

  Future<void> _erase(BuildContext context, AppState s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف کامل اطلاعات؟'),
        content: const Text(
          'همه غذاها، فست‌ها، وزن‌ها و تنظیمات برای همیشه پاک می‌شوند. این '
          'کار قابل بازگشت نیست.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.saffron),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف کن'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await s.eraseEverything();
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('حذف اطلاعات انجام نشد؛ دوباره تلاش کن.'),
            ),
          );
        }
        return;
      }
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('همه اطلاعات پاک شد.')));
      }
    }
  }
}

class _MusicCard extends StatefulWidget {
  const _MusicCard();

  @override
  State<_MusicCard> createState() => _MusicCardState();
}

class _MusicCardState extends State<_MusicCard> {
  final _tracks = MusicTrack.catalog();
  double? _dragVolume;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return FutureBuilder<List<MusicTrack>>(
      future: _tracks,
      builder: (context, snapshot) {
        final tracks = snapshot.data ?? const <MusicTrack>[];
        final selected =
            tracks
                .where((track) => track.id == state.data.musicTrackId)
                .firstOrNull ??
            tracks.firstOrNull;
        return ListenableBuilder(
          listenable: AppMusic.instance,
          builder: (context, _) {
            final playing = AppMusic.instance.status == MusicStatus.playing;
            final loading = AppMusic.instance.status == MusicStatus.loading;
            return SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    key: const ValueKey('music-enabled-switch'),
                    value: state.data.musicEnabled,
                    onChanged: selected == null
                        ? null
                        : (enabled) => _saveMusic(
                            context,
                            state,
                            enabled: enabled,
                            trackId: selected.id,
                          ),
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.music_note_rounded),
                    title: const Text('موسیقی پس‌زمینه'),
                    subtitle: const Text(
                      'آفلاین و اختیاری؛ فقط هنگام باز بودن برنامه',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selected?.titleFa ??
                              (snapshot.hasError
                                  ? 'مجموعه موسیقی در دسترس نیست'
                                  : 'در حال آماده‌سازی موسیقی…'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          playing
                              ? 'در حال پخش آرام'
                              : loading
                              ? 'در حال آماده‌سازی…'
                              : state.data.musicEnabled
                              ? 'برای شنیدن، صدای دستگاه را بررسی کن.'
                              : 'یک آهنگ انتخاب کن و هر وقت خواستی پخش کن.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.secondaryText(context),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              key: const ValueKey('music-play-pause'),
                              onPressed: selected == null || loading
                                  ? null
                                  : () => _saveMusic(
                                      context,
                                      state,
                                      enabled: !playing,
                                      trackId: selected.id,
                                    ),
                              icon: Icon(
                                playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                              label: Text(
                                playing ? 'توقف موسیقی' : 'پخش موسیقی',
                              ),
                            ),
                            OutlinedButton.icon(
                              key: const ValueKey('music-picker-open'),
                              onPressed: tracks.isEmpty
                                  ? null
                                  : () {
                                      Motion.reveal();
                                      showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        showDragHandle: true,
                                        builder: (context) => _MusicPicker(
                                          state: state,
                                          tracks: tracks,
                                        ),
                                      );
                                    },
                              icon: const Icon(Icons.queue_music_rounded),
                              label: Text(
                                'انتخاب آهنگ · ${Fmt.n(tracks.length)}',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'بلندی موسیقی · ${Fmt.n(((_dragVolume ?? state.data.musicVolume) * 100).round())}٪',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Slider(
                    key: const ValueKey('music-volume-slider'),
                    value: (_dragVolume ?? state.data.musicVolume).clamp(
                      0.0,
                      AppMusic.maxVolume,
                    ),
                    max: AppMusic.maxVolume,
                    divisions: 35,
                    label:
                        '${Fmt.n(((_dragVolume ?? state.data.musicVolume) * 100).round())}٪',
                    onChanged: (volume) => setState(() => _dragVolume = volume),
                    onChangeEnd: (volume) async {
                      await _saveMusic(context, state, volume: volume);
                      if (mounted) setState(() => _dragVolume = null);
                    },
                  ),
                  Text(
                    'از کم شروع کن؛ بلندی نهایی به صدای رسانه گوشی هم بستگی دارد.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _MusicPicker extends StatelessWidget {
  const _MusicPicker({required this.state, required this.tracks});
  final AppState state;
  final List<MusicTrack> tracks;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: AnimatedBuilder(
          animation: Listenable.merge([state, AppMusic.instance]),
          builder: (context, _) => ListView(
            key: const ValueKey('music-picker-list'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              const Text(
                'آهنگ‌های آرام',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${Fmt.n(tracks.length)} انتخاب آفلاین؛ برای شنیدن هر آهنگ، پخش را بزن.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.secondaryText(context),
                ),
              ),
              const SizedBox(height: 16),
              for (final track in tracks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _MusicTrackTile(state: state, track: track),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MusicTrackTile extends StatelessWidget {
  const _MusicTrackTile({required this.state, required this.track});
  final AppState state;
  final MusicTrack track;

  @override
  Widget build(BuildContext context) {
    final selected = state.data.musicTrackId == track.id;
    final playing = selected && AppMusic.instance.status == MusicStatus.playing;
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected
            ? color.withValues(alpha: 0.09)
            : Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: selected
                ? color.withValues(alpha: 0.35)
                : Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          key: ValueKey('music-track-${track.id}'),
          contentPadding: const EdgeInsetsDirectional.only(start: 14, end: 8),
          leading: Icon(
            selected ? Icons.check_circle_rounded : Icons.music_note_outlined,
            color: color,
          ),
          title: Text(
            track.titleFa,
            style: TextStyle(
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          subtitle: selected
              ? const Text('آهنگ انتخاب‌شده', style: TextStyle(fontSize: 11))
              : null,
          onTap: () => _saveMusic(context, state, trackId: track.id),
          trailing: IconButton(
            key: ValueKey('music-track-play-${track.id}'),
            tooltip: playing ? 'توقف ${track.titleFa}' : 'پخش ${track.titleFa}',
            onPressed: () => _saveMusic(
              context,
              state,
              trackId: track.id,
              enabled: !playing,
            ),
            icon: Icon(
              playing
                  ? Icons.pause_circle_outline_rounded
                  : Icons.play_circle_outline_rounded,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _saveMusic(
  BuildContext context,
  AppState state, {
  bool? enabled,
  String? trackId,
  double? volume,
}) async {
  try {
    final wasEnabled = state.data.musicEnabled;
    final previousTrack = state.data.musicTrackId;
    await state.setMusic(enabled: enabled, trackId: trackId, volume: volume);
    if (enabled != null && enabled != wasEnabled) {
      Motion.toggle(enabled);
    } else if (trackId != null && trackId != previousTrack) {
      Motion.favorite();
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تنظیم موسیقی ذخیره نشد؛ دوباره تلاش کن.'),
        ),
      );
    }
  }
}

class _HealthCard extends StatefulWidget {
  const _HealthCard();

  @override
  State<_HealthCard> createState() => _HealthCardState();
}

class _HealthCardState extends State<_HealthCard> {
  final _sync = HealthSync();
  HealthSyncResult? _result;
  bool _loading = false;

  Future<void> _installHealthConnect() async {
    if (_loading) return;
    setState(() => _loading = true);
    await _sync.installHealthConnect();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _result = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Health Connect را نصب یا فعال کن و دوباره اتصال را بزن.',
        ),
      ),
    );
  }

  Future<void> _connect() async {
    if (_loading) return;
    setState(() => _loading = true);
    final result = await _sync.readRecentSteps(days: 7);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final unavailable = result?.available == false;
    final todaySteps = result?.steps;
    final history = result?.dailySteps ?? const <HealthDailySteps>[];
    final activity = _activitySummary(result);
    final status = todaySteps != null
        ? 'قدم‌های امروز: ${Fmt.n(todaySteps)}'
        : result?.message ?? 'برای نمایش قدم‌های امروز، اتصال را فعال کن.';
    return SoftCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.directions_walk_outlined, color: AppTheme.saffron),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'اتصال به سلامت گوشی',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(status, style: const TextStyle(fontSize: 12)),
                if (activity != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    activity,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  'فقط با اجازه تو و به‌صورت خواندنی؛ اطلاعاتی در فستینو ذخیره نمی‌شود.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.secondaryText(context),
                  ),
                ),
                if (history.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    '۷ روز اخیر',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _StepHistory(days: history),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: _loading
                ? null
                : unavailable
                ? _installHealthConnect
                : _connect,
            child: _loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    unavailable
                        ? 'نصب'
                        : result?.authorized == true
                        ? 'به‌روزرسانی'
                        : 'اتصال',
                  ),
          ),
        ],
      ),
    );
  }

  String? _activitySummary(HealthSyncResult? result) {
    if (result == null || result.authorized != true) return null;
    final parts = <String>[];
    final distance = result.distanceMeters;
    if (distance != null && distance >= 1) {
      parts.add('${Fmt.n((distance / 1000).toStringAsFixed(1))} کیلومتر');
    }
    final calories = result.activeKcal;
    if (calories != null && calories >= 1) {
      parts.add('${Fmt.n(calories.round())} کیلوکالری فعال');
    }
    final exercise = result.exerciseMinutes;
    if (exercise != null && exercise >= 1) {
      parts.add('${Fmt.n(exercise.round())} دقیقه فعالیت');
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

class _StepHistory extends StatelessWidget {
  const _StepHistory({required this.days});

  final List<HealthDailySteps> days;

  @override
  Widget build(BuildContext context) {
    var maxSteps = 1;
    for (final day in days) {
      if (day.steps > maxSteps) maxSteps = day.steps;
    }
    final accent = Theme.of(context).colorScheme.primary;
    final track = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.10);

    return Column(
      children: [
        for (final day in days)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 74,
                  child: Text(
                    _dayLabel(day.date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: AppTheme.secondaryText(context),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      minHeight: 7,
                      value: (day.steps / maxSteps).clamp(0.0, 1.0),
                      backgroundColor: track,
                      valueColor: AlwaysStoppedAnimation<Color>(accent),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 56,
                  child: Text(
                    Fmt.n(day.steps),
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _dayLabel(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return 'امروز';
    }
    final short = JalaliDate.fromGregorian(date).shortFa.split('/');
    return '${short[1]}/${short[2]}';
  }
}

Future<void> _setKcal(BuildContext context, AppState s, String v) async {
  final kcal = double.tryParse(v);
  if (kcal == null) return;
  final floor = s.data.profile.body.sex == Sex.male ? 1500.0 : 1200.0;
  final use = (kcal < floor ? floor : kcal).toDouble();
  if (kcal < floor && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('حداقل امن ${Fmt.n(floor)} کیلوکالری است.')),
    );
  }
  final t = s.targets;
  final newTargets = MacroTargets(
    kcal: use,
    protein: t.protein,
    fat: t.fat,
    netCarbs: t.netCarbs,
    fiber: t.fiber,
    waterMl: t.waterMl,
  );
  await s.setMacros(newTargets, use);
}

Future<void> _setMacro(
  BuildContext context,
  AppState s,
  String which,
  String v,
) async {
  final val = double.tryParse(v);
  if (val == null || val < 0) return;
  final t = s.targets;
  final newTargets = MacroTargets(
    kcal: t.kcal,
    protein: which == 'p' ? val : t.protein,
    fat: which == 'f' ? val : t.fat,
    netCarbs: which == 'nc' ? val : t.netCarbs,
    fiber: which == 'fb' ? val : t.fiber,
    waterMl: which == 'w' ? val : t.waterMl,
  );
  await s.setMacros(newTargets, t.kcal);
}

Future<void> _pickHydrationInterval(BuildContext context, AppState s) async {
  const options = [60, 90, 120, 180];
  final picked = await showDialog<int>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: const Text('فاصله یادآوری آب'),
      children: [
        for (final m in options)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, m),
            child: Text(
              '${Fmt.n(m)} دقیقه',
              style: TextStyle(
                fontWeight: s.data.hydrationIntervalMin == m
                    ? FontWeight.w700
                    : null,
              ),
            ),
          ),
      ],
    ),
  );
  if (picked != null) await s.setHydration(intervalMin: picked);
}

class _EditRow extends StatelessWidget {
  const _EditRow(this.label, this.value, this.onSubmit);
  final String label;
  final String value;
  final void Function(String) onSubmit;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(label, style: const TextStyle(fontSize: 14)),
      trailing: Text(
        Fmt.num(value),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      onTap: () async {
        final c = TextEditingController(text: value);
        final v = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(label),
            content: TextField(
              controller: c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('انصراف'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, c.text),
                child: const Text('ثبت'),
              ),
            ],
          ),
        );
        if (v != null) onSubmit(v);
      },
    );
  }
}
