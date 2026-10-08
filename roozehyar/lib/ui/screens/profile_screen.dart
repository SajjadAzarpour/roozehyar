/// The central, device-local profile and the user's illustrated personal record.
library;

import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/persian/fa.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/food/food.dart';
import '../../domain/gamification/gamification.dart' as habits;
import '../../domain/gamification/growth_journey.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../domain/profile/profile_statistics.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import '../widgets/growth_artwork.dart';
import 'growth_journey_screen.dart';
import 'learning_screen.dart';
import 'library_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'subscription_screen.dart';

const _emerald = Color(0xFF23634D);
const _gold = Color(0xFFB89043);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _tab = 'stats';
  int? _days = 30;
  ProfileDateRange? _customRange;
  String _nutritionMetric = 'kcal';
  String _bodyMetric = 'weight';
  String _wellbeingMetric = 'mood';
  late JalaliDate _calendarMonth = _month(JalaliDate.today());
  int _timelineLimit = 40;
  bool _savingAvatar = false;

  static JalaliDate _month(JalaliDate date) =>
      JalaliDate(date.year, date.month, 1);
  ProfileDateRange get _range =>
      _customRange ??
      (_days == null
          ? ProfileDateRange(endKey: JalaliDate.today().key)
          : ProfileDateRange.recent(JalaliDate.today(), _days!));

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final stats = ProfileStatistics(
      state.data,
      _range,
      growth: state.growth,
      health: state.healthPeek,
    );
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF12281F) : const Color(0xFFF7EFDA),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text(
          'کارنامه من',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'تنظیمات',
            onPressed: () => pushScoped(context, const SettingsScreen()),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              key: const ValueKey('profile-scroll'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _hero(state),
                const SizedBox(height: 14),
                _growthCard(state),
                const SizedBox(height: 14),
                _bodyCard(state),
                const SizedBox(height: 16),
                _choices(
                  {
                    'stats': 'کارنامه',
                    'timeline': 'خط زمانی',
                    'collection': 'مجموعه من',
                  },
                  _tab,
                  (value) {
                    Motion.selection();
                    setState(() => _tab = value);
                  },
                  keyPrefix: 'profile-tab',
                ),
                const SizedBox(height: 14),
                if (_tab != 'collection') ...[
                  _rangePicker(),
                  const SizedBox(height: 14),
                ],
                if (_tab == 'stats') ..._statistics(stats, state),
                if (_tab == 'timeline') _timeline(stats),
                if (_tab == 'collection') _collection(state),
                const SizedBox(height: 16),
                GardenParchment(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'همه‌چیز در مسیر خودت',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'آمار از ثبت‌های خودت ساخته می‌شود. یک روز بدون ثبت، عدد صفر نیست؛ استراحت هم بخشی از مسیر است.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.7,
                          color: AppTheme.secondaryText(context),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            onPressed: () =>
                                pushScoped(context, const SettingsScreen()),
                            icon: const Icon(Icons.tune_rounded),
                            label: const Text('هدف‌ها و تنظیمات'),
                          ),
                          TextButton.icon(
                            onPressed: () => pushScoped(
                              context,
                              SubscriptionScreen(access: state.subscription),
                            ),
                            icon: const Icon(Icons.workspace_premium_outlined),
                            label: const Text('اشتراک من'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero(AppState state) {
    final growth = state.growth;
    final level = math.max(
      growth.highestLevel,
      GrowthJourney.levelForXp(state.xp),
    );
    final name = growth.displayName.trim().isEmpty
        ? 'همراه فستینو'
        : growth.displayName;
    final identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'باغ‌های آسمانی فستینو',
          style: TextStyle(
            color: _gold,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          name,
          key: const ValueKey('profile-display-name'),
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
        ),
        if (growth.equippedTitle != null)
          Text(
            growth.equippedTitle!.titleFa,
            style: const TextStyle(fontSize: 12, color: _gold),
          ),
        const SizedBox(height: 6),
        Text(
          'سطح ${Fmt.num('$level')} از ${Fmt.num('110')} • ${Fmt.num('${state.xp}')} XP',
          key: const ValueKey('profile-level'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: _accent(context),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          children: [
            TextButton.icon(
              key: const ValueKey('profile-edit-name'),
              onPressed: () => _editName(state),
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: const Text('ویرایش نام'),
            ),
            TextButton.icon(
              key: const ValueKey('profile-select-avatar'),
              onPressed: () => _avatars(state),
              icon: const Icon(Icons.face_retouching_natural, size: 17),
              label: const Text('آواتارها'),
            ),
          ],
        ),
      ],
    );
    return GardenParchment(
      padding: const EdgeInsets.all(20),
      child: LayoutBuilder(
        builder: (context, size) {
          final portrait = Semantics(
            button: true,
            label: 'انتخاب آواتار، ${growth.selectedAvatar.nameFa}',
            child: InkWell(
              onTap: () => _avatars(state),
              borderRadius: BorderRadius.circular(60),
              child: GameAvatar(
                avatarId: growth.activeAvatarId,
                frameId: growth.equippedFrame?.id,
                size: size.maxWidth >= 260 && size.maxWidth < 340 ? 96 : 112,
                semanticsLabel: growth.selectedAvatar.nameFa,
              ),
            ),
          );
          if (size.maxWidth < 260 ||
              MediaQuery.textScalerOf(context).scale(14) > 21) {
            return Column(
              children: [portrait, const SizedBox(height: 14), identity],
            );
          }
          return Row(
            children: [
              portrait,
              const SizedBox(width: 18),
              Expanded(child: identity),
            ],
          );
        },
      ),
    );
  }

  Widget _growthCard(AppState state) {
    final progress = GrowthJourney.progressForXp(
      state.xp,
      earnedLevel: state.growth.highestLevel,
    );
    final level = progress.level;
    final chapter = GrowthJourney.chapterForLevel(level);
    return Semantics(
      button: true,
      label: 'باز کردن باغ‌های آسمانی؛ ${chapter.titleFa}',
      child: InkWell(
        key: const ValueKey('profile-open-growth'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => pushScoped(context, const GrowthJourneyScreen()),
        child: GardenParchment(
          color: Theme.of(context).brightness == Brightness.dark
              ? const Color(0xFF1C3A2D)
              : const Color(0xFFE8EFDF),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Image.asset(
                    'assets/img/growth_world_day.png',
                    height: 114,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, .1),
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: _gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'سفر تو در باغ‌های آسمانی',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'جزیره ${Fmt.num('${chapter.number}')} • ${chapter.titleFa}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_left_rounded),
                ],
              ),
              const SizedBox(height: 13),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress.fraction,
                  minHeight: 8,
                  color: _gold,
                  backgroundColor: _emerald.withValues(alpha: .12),
                  semanticsLabel: 'پیشرفت سطح',
                  semanticsValue: '${(progress.fraction * 100).round()} درصد',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                level >= 110
                    ? 'سیمرغ به باغت رسیده؛ مسیر عادت‌ها ادامه دارد.'
                    : '${Fmt.num('${progress.xpToNextLevel}')} XP تا سطح بعد • دیدن مسیر و جایزه‌ها',
                style: const TextStyle(fontSize: 12, height: 1.6),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bodyCard(AppState state) {
    final body = state.data.profile.body;
    return GardenParchment(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'مشخصات من',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                key: const ValueKey('profile-edit-body'),
                tooltip: 'ویرایش مشخصات',
                onPressed: () => _editBody(state),
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _fact('${Fmt.num('${body.age}')} سال', Icons.cake_outlined),
              _fact(
                body.sex == Sex.female ? 'زن' : 'مرد',
                Icons.person_outline,
              ),
              _fact(
                '${Fmt.num(body.heightCm.toStringAsFixed(0))} سانتی‌متر',
                Icons.height_rounded,
              ),
              _fact(
                '${Fmt.num(body.weightKg.toStringAsFixed(1))} کیلوگرم',
                Icons.scale_outlined,
              ),
              if (body.targetWeightKg != null)
                _fact(
                  'هدف ${Fmt.num(body.targetWeightKg!.toStringAsFixed(1))} کیلوگرم',
                  Icons.flag_outlined,
                ),
              _fact(state.data.profile.mode.labelFa, Icons.spa_outlined),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'فعالیت: ${body.activity.labelFa}',
            style: const TextStyle(fontSize: 12),
          ),
          Text(
            'برنامه فست: ${state.currentSchedule().labelFa}',
            style: const TextStyle(fontSize: 12, height: 1.8),
          ),
          Text(
            'هدف روزانه: ${Fmt.kcal(state.targets.kcal)} • آب ${Fmt.num(state.targets.waterMl.round().toString())} میلی‌لیتر',
            style: const TextStyle(fontSize: 12, height: 1.8),
          ),
        ],
      ),
    );
  }

  Widget _fact(String label, IconData icon) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: _gold.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: _gold, size: 16),
        const SizedBox(width: 5),
        Flexible(child: Text(label, style: const TextStyle(fontSize: 12))),
      ],
    ),
  );

  Widget _rangePicker() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('بازه کارنامه', style: TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      _choices(
        {'7': '۷ روز', '30': '۳۰ روز', 'all': 'از ابتدا', 'custom': 'دلخواه'},
        _customRange != null ? 'custom' : (_days?.toString() ?? 'all'),
        (value) async {
          if (value == 'custom') {
            await _pickCustomRange();
            return;
          }
          setState(() {
            _days = value == 'all' ? null : int.parse(value);
            _customRange = null;
            _calendarMonth = _month(JalaliDate.today());
            _timelineLimit = 40;
          });
        },
        keyPrefix: 'profile-range',
      ),
      if (_customRange != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '${JalaliDate.fromKey(_customRange!.startKey!).shortFa} تا ${JalaliDate.fromKey(_customRange!.endKey).shortFa}',
            style: const TextStyle(fontSize: 12),
          ),
        ),
    ],
  );

  Widget _choices(
    Map<String, String> values,
    String current,
    ValueChanged<String> onChanged, {
    String keyPrefix = 'choice',
  }) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final value in values.entries)
        ChoiceChip(
          key: ValueKey('$keyPrefix-${value.key}'),
          label: Text(value.value),
          selected: current == value.key,
          showCheckmark: false,
          selectedColor: _emerald.withValues(alpha: .17),
          labelStyle: TextStyle(
            fontWeight: current == value.key
                ? FontWeight.w800
                : FontWeight.w500,
          ),
          onSelected: (_) => onChanged(value.key),
        ),
    ],
  );

  List<Widget> _statistics(ProfileStatistics stats, AppState state) => [
    _tiles([
      (
        'کل زمان فست',
        stats.fasts.isEmpty ? '—' : _duration(stats.totalFastHours),
        Icons.timelapse_rounded,
        'همه جلسات پایان‌یافته',
      ),
      (
        'میانگین کالری',
        _number(stats.averageKcal, unit: 'کالری'),
        Icons.restaurant_outlined,
        '${Fmt.num('${stats.nutritionDays}')} روز دارای ثبت',
      ),
      (
        'میانگین آب',
        _number(stats.averageWaterMl, unit: 'ml'),
        Icons.water_drop_outlined,
        '${Fmt.num('${stats.waterDays}')} روز دارای ثبت',
      ),
      (
        'روزهای فعال',
        Fmt.num('${stats.activeDateKeys.length}'),
        Icons.calendar_month_outlined,
        'در بازه انتخابی',
      ),
    ]),
    const SizedBox(height: 14),
    _section(
      'فست‌های من',
      'بر اساس روز شروع جلسه؛ مدت فعال بدون مکث',
      Icons.nights_stay_outlined,
      [
        _tiles([
          (
            'جلسات پایان‌یافته',
            Fmt.num('${stats.fasts.length}'),
            Icons.check_rounded,
            'شامل پایان زودتر',
          ),
          (
            'مطابق برنامه',
            Fmt.num('${stats.completedFasts}'),
            Icons.verified_outlined,
            'فست‌های کامل',
          ),
          (
            'میانگین مدت',
            _duration(stats.averageFastHours),
            Icons.schedule_rounded,
            'همه جلسات پایان‌یافته',
          ),
          (
            'پایان طبق برنامه',
            _number(
              stats.fastCompletionRate == null
                  ? null
                  : stats.fastCompletionRate! * 100,
              unit: '٪',
            ),
            Icons.pie_chart_outline,
            'نسبت فست‌های کامل',
          ),
        ]),
        const SizedBox(height: 8),
        Text(
          'زمان فست‌های کامل: ${stats.fasts.isEmpty ? '—' : _duration(stats.completedFastHours)}',
          style: const TextStyle(fontSize: 12, height: 1.8),
        ),
        if (state.activeSession != null)
          const Text(
            'جلسه در حال اجرا پس از پایان به کارنامه اضافه می‌شود.',
            style: TextStyle(fontSize: 12, height: 1.8),
          ),
      ],
    ),
    const SizedBox(height: 14),
    _nutrition(stats),
    const SizedBox(height: 14),
    _section(
      'آب و نوشیدن',
      'میانگین فقط از روزهای دارای ثبت آب',
      Icons.water_drop_outlined,
      [
        _SparkChart(
          points: stats.waterSeries,
          unit: 'میلی‌لیتر',
          color: const Color(0xFF368CA3),
        ),
      ],
    ),
    const SizedBox(height: 14),
    _bodyTrends(stats),
    const SizedBox(height: 14),
    _wellbeing(stats),
    const SizedBox(height: 14),
    _calendar(stats),
    const SizedBox(height: 14),
    _health(stats, state),
    const SizedBox(height: 14),
    _section(
      'طعم‌های بیشتر ثبت‌شده',
      'فراوانی در وعده‌های ثبت‌شده همین بازه',
      Icons.favorite_border_rounded,
      [
        if (stats.favoriteFoods.isEmpty)
          const _Empty('با ثبت وعده‌ها، طعم‌های آشنای تو اینجا می‌آیند.'),
        for (final food in stats.favoriteFoods.take(5))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                const Icon(Icons.eco_outlined, color: _emerald, size: 22),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    food.nameFa,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${Fmt.num('${food.meals}')} وعده',
                  style: const TextStyle(fontSize: 12, color: _gold),
                ),
              ],
            ),
          ),
      ],
    ),
  ];

  Widget _nutrition(ProfileStatistics stats) {
    final values = <String, (String, double Function(Nutrients), Color)>{
      'kcal': ('کالری', (n) => n.kcal, _gold),
      'protein': ('پروتئین', (n) => n.protein, _emerald),
      'fat': ('چربی', (n) => n.fat, const Color(0xFFBD875F)),
      'netCarbs': (
        'کربوهیدرات خالص',
        (n) => n.netCarbs,
        const Color(0xFF6596A2),
      ),
      'fiber': ('فیبر', (n) => n.fiber, const Color(0xFF78945B)),
    };
    final selected = values[_nutritionMetric]!;
    return _section(
      'تغذیه در گذر روزها',
      'مقادیر تخمینی از غذاهای ثبت‌شده؛ روز بدون ثبت حذف می‌شود',
      Icons.restaurant_menu,
      [
        _choices(
          {for (final e in values.entries) e.key: e.value.$1},
          _nutritionMetric,
          (v) => setState(() => _nutritionMetric = v),
          keyPrefix: 'profile-nutrient',
        ),
        const SizedBox(height: 10),
        Text(
          'میانگین ${selected.$1}: ${_number(stats.nutritionAverage(selected.$2), unit: _nutritionMetric == 'kcal' ? 'کالری' : 'گرم')}',
          key: const ValueKey('profile-nutrition-average'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        _SparkChart(
          points: stats.nutritionSeries(selected.$2),
          unit: _nutritionMetric == 'kcal' ? 'کالری' : 'گرم',
          color: selected.$3,
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            for (final e in values.entries.where((e) => e.key != 'kcal'))
              Text(
                '${e.value.$1}: ${_number(stats.nutritionAverage(e.value.$2), unit: 'گرم')}',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${Fmt.num('${stats.meals.length}')} وعده در ${Fmt.num('${stats.nutritionDays}')} روز دارای ثبت',
          style: const TextStyle(fontSize: 12, color: _gold),
        ),
      ],
    );
  }

  Widget _bodyTrends(ProfileStatistics stats) {
    final series = switch (_bodyMetric) {
      'waist' => stats.measurementSeries((e) => e.waistCm),
      'hip' => stats.measurementSeries((e) => e.hipCm),
      'neck' => stats.measurementSeries((e) => e.neckCm),
      'arm' => stats.measurementSeries((e) => e.armCm),
      _ => stats.weightSeries,
    };
    return _section(
      'روند بدن',
      'اندازه‌های ثبت‌شده خودت در بازه انتخابی',
      Icons.show_chart_rounded,
      [
        _choices(
          {
            'weight': 'وزن',
            'waist': 'کمر',
            'hip': 'باسن',
            'neck': 'گردن',
            'arm': 'بازو',
          },
          _bodyMetric,
          (v) => setState(() => _bodyMetric = v),
          keyPrefix: 'profile-body-trend',
        ),
        _SparkChart(
          points: series,
          unit: _bodyMetric == 'weight' ? 'کیلوگرم' : 'سانتی‌متر',
          color: _accent(context),
        ),
        if (_bodyMetric == 'weight' && stats.weightChange != null)
          Text(
            'تغییر از اولین تا آخرین ثبت این بازه: ${Fmt.num('${stats.weightChange! > 0 ? '+' : ''}${stats.weightChange!.toStringAsFixed(1)}')} کیلوگرم',
            style: const TextStyle(fontSize: 12),
          ),
        if (series.isNotEmpty)
          Text(
            'آخرین ثبت: ${JalaliDate.fromKey(series.last.dateKey).longFa}',
            style: const TextStyle(fontSize: 12),
          ),
        TextButton.icon(
          onPressed: () => pushScoped(context, const ProgressScreen()),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('ثبت و ویرایش وزن و اندازه‌ها'),
        ),
      ],
    );
  }

  Widget _wellbeing(ProfileStatistics stats) {
    final values = <String, (String, int Function(WellbeingEntry))>{
      'mood': ('حال عمومی', (e) => e.mood),
      'energy': ('انرژی', (e) => e.energy),
      'sleep': ('کیفیت خواب', (e) => e.sleepQuality),
      'hunger': ('گرسنگی', (e) => e.hunger),
    };
    final current = values[_wellbeingMetric]!;
    return _section(
      'حال و خواب',
      'ارزیابی شخصی در مقیاس ۱ تا ۵؛ کیفیت خواب، نه مدت خواب',
      Icons.wb_twilight_rounded,
      [
        _choices(
          {for (final e in values.entries) e.key: e.value.$1},
          _wellbeingMetric,
          (v) => setState(() => _wellbeingMetric = v),
          keyPrefix: 'profile-wellbeing',
        ),
        const SizedBox(height: 10),
        Text(
          'میانگین ${current.$1}: ${_number(stats.wellbeingAverage(current.$2), decimal: 1)} از ${Fmt.num('5')}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        _SparkChart(
          points: stats.wellbeingSeries(current.$2),
          unit: 'از ۵',
          color: const Color(0xFF9B779E),
        ),
        Text(
          '${Fmt.num('${stats.wellbeing.length}')} روز دارای ثبت حال و خواب',
          style: const TextStyle(fontSize: 12, color: _gold),
        ),
        if (stats.wellbeing.any((e) => e.headache || e.dizziness || e.weakness))
          Text(
            'روزهای دارای علامت ثبت‌شده: ${Fmt.num('${stats.wellbeing.where((e) => e.headache || e.dizziness || e.weakness).length}')}',
            style: const TextStyle(fontSize: 12, height: 1.8),
          ),
      ],
    );
  }

  Widget _calendar(ProfileStatistics stats) {
    final first = _calendarMonth;
    final monthDays = JalaliDate.daysInMonth(first.year, first.month);
    final cells = ((first.weekday + monthDays) / 7).ceil() * 7;
    final previous = _month(first.addDays(-1));
    final next = _month(first.addDays(monthDays));
    final canPrevious =
        previous
            .addDays(JalaliDate.daysInMonth(previous.year, previous.month) - 1)
            .key
            .compareTo(stats.calendarStartKey) >=
        0;
    final canNext = next.key.compareTo(stats.range.endKey) <= 0;
    return _section(
      'تقویم مسیر من',
      'هر خانه یک روز؛ لمس کن و ثبت‌های آن روز را ببین',
      Icons.calendar_month_outlined,
      [
        Row(
          children: [
            IconButton(
              tooltip: 'ماه قبل',
              onPressed: canPrevious
                  ? () => setState(() => _calendarMonth = previous)
                  : null,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            Expanded(
              child: Text(
                '${first.monthName} ${Fmt.num('${first.year}')}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              tooltip: 'ماه بعد',
              onPressed: canNext
                  ? () => setState(() => _calendarMonth = next)
                  : null,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) {
            final width = (box.maxWidth - 6 * 4) / 7;
            final height = math.max(
              44.0,
              MediaQuery.textScalerOf(context).scale(12) + 18,
            );
            return Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final label in ['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'])
                  SizedBox(
                    width: width,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, color: _gold),
                    ),
                  ),
                for (var cell = 0; cell < cells; cell++)
                  if (cell < first.weekday || cell >= first.weekday + monthDays)
                    SizedBox(width: width, height: height)
                  else
                    Builder(
                      builder: (context) {
                        final date = first.addDays(cell - first.weekday);
                        final activity = stats.day(date.key);
                        final allowed = stats.range.contains(date.key);
                        final active = activity.categories;
                        return Semantics(
                          button: allowed,
                          label:
                              '${date.longFa}؛ ${Fmt.num('$active')} نوع ثبت',
                          child: SizedBox(
                            width: width,
                            height: height,
                            child: InkWell(
                              key: ValueKey('profile-calendar-${date.key}'),
                              onTap: allowed
                                  ? () => _dayDetail(stats, date.key)
                                  : null,
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: allowed
                                      ? _emerald.withValues(
                                          alpha: active == 0
                                              ? .045
                                              : (.12 + active * .055).clamp(
                                                  0,
                                                  .65,
                                                ),
                                        )
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: date.isToday
                                        ? _gold
                                        : Colors.transparent,
                                    width: 1.5,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  Fmt.num('${date.day}'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: active > 0
                                        ? FontWeight.w800
                                        : FontWeight.w400,
                                    color: allowed
                                        ? null
                                        : AppTheme.tertiaryText(context),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          '${Fmt.num('${stats.activeDateKeys.length}')} روز دارای فعالیت از ${Fmt.num('${stats.coveredCalendarDays}')} روز بازه',
          key: const ValueKey('profile-active-days'),
          style: const TextStyle(fontSize: 12),
        ),
        const Text(
          'رنگ پررنگ‌تر = تنوع بیشتر ثبت‌ها؛ خانه کم‌رنگ = داده‌ای ثبت نشده',
          style: TextStyle(fontSize: 11, height: 1.8),
        ),
      ],
    );
  }

  Widget _health(ProfileStatistics stats, AppState state) {
    final days = stats.healthDays;
    final steps = days.fold<int>(0, (v, e) => v + e.steps);
    final distance = days.fold<double>(0, (v, e) => v + e.distanceMeters);
    final minutes = days.fold<double>(0, (v, e) => v + e.exerciseMinutes);
    final activeKcal = days.fold<double>(0, (v, e) => v + e.activeKcal);
    return _section(
      'حرکت و فعالیت بدنی',
      'از داده‌های اخیر سرویس سلامت، با اجازه خودت',
      Icons.directions_walk_rounded,
      [
        if (days.isEmpty) ...[
          const _Empty(
            'داده فعالیت در این بازه در دسترس نیست. اتصال سرویس سلامت از تنظیمات انجام می‌شود.',
          ),
          TextButton.icon(
            onPressed: () => pushScoped(context, const SettingsScreen()),
            icon: const Icon(Icons.link_rounded),
            label: const Text('تنظیم اتصال سلامت'),
          ),
        ] else ...[
          _tiles([
            (
              'قدم دریافت‌شده',
              Fmt.num('$steps'),
              Icons.directions_walk,
              'مجموع داده موجود',
            ),
            (
              'مسافت',
              _number(distance / 1000, decimal: 1, unit: 'کیلومتر'),
              Icons.route_outlined,
              'مجموع داده موجود',
            ),
            (
              'ورزش',
              _number(minutes, unit: 'دقیقه'),
              Icons.fitness_center_rounded,
              'مجموع داده موجود',
            ),
            (
              'انرژی فعالیت',
              _number(activeKcal, unit: 'کالری'),
              Icons.local_fire_department_outlined,
              'برآورد سرویس سلامت',
            ),
          ]),
          const SizedBox(height: 10),
          Text(
            'پوشش داده دریافت‌شده: ${Fmt.num('${days.length}')} روز از بازه انتخابی؛ تاریخچه کامل سلامت در برنامه ذخیره نمی‌شود.',
            key: const ValueKey('profile-health-coverage'),
            style: const TextStyle(fontSize: 12, height: 1.8),
          ),
          const Text(
            'عدد صفر در داده سلامت می‌تواند به معنی نبود رکورد در سرویس باشد.',
            style: TextStyle(fontSize: 11, height: 1.8),
          ),
        ],
      ],
    );
  }

  Widget _timeline(ProfileStatistics stats) {
    final entries = stats.timeline;
    String? previousDay;
    return _section(
      'دفتر خاطرات مسیر',
      'ثبت‌ها و جایزه‌های واقعی؛ ساعت فقط وقتی ذخیره شده است',
      Icons.history_rounded,
      [
        if (entries.isEmpty)
          const _Empty(
            'هنوز خاطره‌ای در این بازه ثبت نشده. هر قدم کوچک، بخشی از داستان توست.',
          ),
        for (final entry in entries.take(_timelineLimit)) ...[
          if (previousDay != entry.dateKey)
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 9),
              child: Text(
                JalaliDate.fromKey(previousDay = entry.dateKey).longFa,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: _gold,
                ),
              ),
            ),
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _emerald.withValues(alpha: .045),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _eventIcon(entry.kind),
                  color: {'level', 'reward'}.contains(entry.kind)
                      ? _gold
                      : _emerald,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.titleFa,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        Fmt.num(entry.detailFa),
                        style: const TextStyle(fontSize: 12, height: 1.8),
                      ),
                      Text(
                        entry.occurredAtUtc == null
                            ? 'ساعت ثبت نشده'
                            : Fmt.timeOfDay(entry.occurredAtUtc!.toLocal()),
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.tertiaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (entries.length > _timelineLimit)
          TextButton(
            onPressed: () => setState(() => _timelineLimit += 40),
            child: const Text('خاطره‌های بیشتر'),
          ),
      ],
    );
  }

  Widget _collection(AppState state) {
    final earned = habits.badgesFor(
      totalXp: state.xp,
      logsStreak7: state.logsStreak7,
      fastsCompleted: state.completedFastCount,
      varietyGroups: state.varietyGroups,
      lessonsRead: state.totalLearningRead,
    );
    return Column(
      children: [
        _section(
          'همراه‌های باغ من',
          'هر جزیره، یک همراه تازه برای سفر تو',
          Icons.auto_awesome_rounded,
          [_avatarGrid(state, onChoose: (id) => _selectAvatar(state, id))],
        ),
        const SizedBox(height: 14),
        _section(
          'نشان‌های من',
          'برای ثبت، یادگیری و عادت‌های پایدار',
          Icons.workspace_premium_outlined,
          [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final badge in earned)
                  Chip(
                    avatar: Icon(
                      badge.earned
                          ? Icons.verified_rounded
                          : Icons.lock_outline,
                      color: badge.earned ? _gold : Colors.grey,
                      size: 18,
                    ),
                    label: Text(badge.titleFa),
                    backgroundColor: badge.earned
                        ? _gold.withValues(alpha: .13)
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              state.data.lessonsRead == 0
                  ? 'هنوز درسی ثبت نشده'
                  : 'پیشرفت درس‌ها: تا درس ${Fmt.num('${state.data.lessonsRead}')}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextButton.icon(
              onPressed: () => pushScoped(context, const LearningScreen()),
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('ادامه یادگیری'),
            ),
            Text(
              '${Fmt.num('${state.libraryReadCount}')} مطلب مطالعه‌شده از کتابخانه',
            ),
            TextButton.icon(
              onPressed: () => pushScoped(context, const LibraryScreen()),
              icon: const Icon(Icons.local_library_outlined),
              label: const Text('کتابخانه سلامت'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _section(
          'گنجینه جایزه‌ها',
          'قاب، عنوان و تزئین‌های آزادشده در مسیر ۱۱۰ سطحی',
          Icons.card_giftcard_rounded,
          [
            if (state.growth.unlockedRewardIds.isEmpty)
              const _Empty('اولین گنج مسیر در انتظار توست.'),
            for (final reward in GrowthJourney.rewards.where(
              (r) => state.growth.isRewardUnlocked(r.id),
            ))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, color: _gold),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            reward.titleFa,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'سطح ${Fmt.num('${reward.level}')} • ${reward.kind.labelFa}',
                      style: const TextStyle(fontSize: 11, color: _gold),
                    ),
                    Text(
                      reward.detailFa,
                      style: const TextStyle(fontSize: 12, height: 1.8),
                    ),
                    if (reward.kind == GrowthRewardKind.title ||
                        reward.kind == GrowthRewardKind.frame)
                      TextButton(
                        onPressed: () async {
                          try {
                            await state.equipGrowthReward(reward.id);
                            if (!mounted) return;
                            _message('جایزه انتخاب شد.');
                          } catch (_) {
                            if (mounted) {
                              _message(
                                'انتخاب جایزه ذخیره نشد؛ دوباره تلاش کن.',
                              );
                            }
                          }
                        },
                        child: Text(
                          state.growth.equippedRewardIds[reward.kind.name] ==
                                  reward.id
                              ? 'انتخاب‌شده'
                              : 'استفاده',
                        ),
                      ),
                  ],
                ),
              ),
            TextButton.icon(
              onPressed: () => pushScoped(context, const GrowthJourneyScreen()),
              icon: const Icon(Icons.map_outlined),
              label: const Text('دیدن همه جایزه‌های مسیر'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _avatarGrid(
    AppState state, {
    required ValueChanged<String> onChoose,
  }) => LayoutBuilder(
    builder: (context, box) {
      final large = MediaQuery.textScalerOf(context).scale(12) > 18;
      final columns = large ? 2 : (box.maxWidth < 340 ? 3 : 4);
      final width = (box.maxWidth - (columns - 1) * 8) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 10,
        children: [
          for (final avatar in GrowthJourney.avatars)
            SizedBox(
              width: width,
              child: Semantics(
                button: true,
                selected: state.growth.activeAvatarId == avatar.id,
                label:
                    '${avatar.nameFa}؛ ${state.growth.isAvatarUnlocked(avatar.id) ? 'باز شده' : 'قفل؛ سطح ${avatar.unlockLevel}'}',
                child: InkWell(
                  key: ValueKey('profile-avatar-${avatar.id}'),
                  onTap: () => onChoose(avatar.id),
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: state.growth.activeAvatarId == avatar.id
                          ? _gold.withValues(alpha: .15)
                          : _emerald.withValues(alpha: .04),
                      border: Border.all(
                        color: state.growth.activeAvatarId == avatar.id
                            ? _gold
                            : Colors.transparent,
                      ),
                    ),
                    child: Column(
                      children: [
                        GameAvatar(
                          avatarId: avatar.id,
                          size: math.min(70, width - 16),
                          locked: !state.growth.isAvatarUnlocked(avatar.id),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          avatar.nameFa,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          state.growth.activeAvatarId == avatar.id
                              ? 'انتخاب‌شده'
                              : 'سطح ${Fmt.num('${avatar.unlockLevel}')}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 10, color: _gold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  Future<void> _avatars(AppState state) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => AppScope(
      state: state,
      child: Builder(
        builder: (context) {
          final refreshed = AppScope.of(context);
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'همراه خودت را انتخاب کن',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'همراه‌های قفل‌شده، با رسیدن به سطح مشخص باز می‌شوند.',
                    style: TextStyle(fontSize: 12, height: 1.8),
                  ),
                  const SizedBox(height: 16),
                  _avatarGrid(
                    refreshed,
                    onChoose: (id) => _selectAvatar(refreshed, id),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Future<void> _selectAvatar(AppState state, String id) async {
    if (_savingAvatar) return;
    if (!state.growth.isAvatarUnlocked(id)) {
      final avatar = GrowthJourney.avatarById(id);
      _message(
        '${avatar.nameFa} در سطح ${Fmt.num('${avatar.unlockLevel}')} باز می‌شود.',
      );
      return;
    }
    _savingAvatar = true;
    try {
      await state.selectGrowthAvatar(id);
      if (mounted) {
        Motion.selection();
        _message('همراه باغت انتخاب شد.');
      }
    } catch (_) {
      if (mounted) _message('انتخاب آواتار ذخیره نشد؛ دوباره تلاش کن.');
    } finally {
      _savingAvatar = false;
    }
  }

  Widget _section(
    String title,
    String subtitle,
    IconData icon,
    List<Widget> children,
  ) => GardenParchment(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: _gold),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 11,
            height: 1.8,
            color: AppTheme.secondaryText(context),
          ),
        ),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );

  Widget _tiles(List<(String, String, IconData, String)> tiles) =>
      LayoutBuilder(
        builder: (context, box) {
          final columns =
              box.maxWidth < 270 ||
                  MediaQuery.textScalerOf(context).scale(13) > 20
              ? 1
              : 2;
          final width = (box.maxWidth - (columns - 1) * 10) / columns;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final tile in tiles)
                SizedBox(
                  width: width,
                  child: GardenParchment(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(tile.$3, color: _gold, size: 22),
                        const SizedBox(height: 8),
                        Text(
                          tile.$2,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 19,
                          ),
                        ),
                        Text(
                          tile.$1,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          tile.$4,
                          style: TextStyle(
                            fontSize: 10,
                            height: 1.7,
                            color: AppTheme.secondaryText(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      );

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  static String _number(double? value, {int decimal = 0, String unit = ''}) =>
      value == null
      ? '—'
      : '${Fmt.num(value.toStringAsFixed(decimal))}${unit.isEmpty ? '' : ' $unit'}';
  static String _duration(double? hours) =>
      hours == null || !hours.isFinite || hours < 0
      ? '—'
      : Fmt.durationFa(Duration(minutes: (hours * 60).round()));
  static Color _accent(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? const Color(0xFF91D4B3)
      : _emerald;
  static IconData _eventIcon(String kind) => switch (kind) {
    'meal' => Icons.restaurant_outlined,
    'fast' => Icons.nights_stay_outlined,
    'water' => Icons.water_drop_outlined,
    'weight' => Icons.scale_outlined,
    'measurement' => Icons.straighten_rounded,
    'wellbeing' => Icons.wb_twilight,
    'level' => Icons.star_rounded,
    'reward' => Icons.card_giftcard_rounded,
    'learning' => Icons.menu_book_outlined,
    _ => Icons.spa_outlined,
  };

  Future<void> _editName(AppState state) async {
    final controller = TextEditingController(text: state.growth.displayName);
    final form = GlobalKey<FormState>();
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<String>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (context) => AlertDialog(
        title: const Text('نام نمایشی من'),
        scrollable: true,
        content: Form(
          key: form,
          child: TextFormField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            decoration: const InputDecoration(labelText: 'نام یا نام مستعار'),
            validator: (v) =>
                (v?.trim().isEmpty ?? true) ? 'یک نام انتخاب کن.' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(context, controller.text.trim());
              }
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
    final value = await navigator.push(route);
    await route.completed;
    controller.dispose();
    if (value != null) {
      try {
        await state.setDisplayName(value);
      } catch (_) {
        if (mounted) _message('نام ذخیره نشد؛ دوباره تلاش کن.');
      }
    }
  }

  Future<void> _editBody(AppState state) async {
    final body = state.data.profile.body;
    final form = GlobalKey<FormState>();
    final age = TextEditingController(text: body.age.toString());
    final height = TextEditingController(
      text: body.heightCm.toStringAsFixed(0),
    );
    final weight = TextEditingController(
      text: body.weightKg.toStringAsFixed(1),
    );
    final target = TextEditingController(
      text: body.targetWeightKg?.toStringAsFixed(1) ?? '',
    );
    var sex = body.sex;
    var activity = body.activity;
    var saving = false;
    String? validate(
      String? text,
      double min,
      double max, {
      bool optional = false,
    }) {
      if (optional && (text?.trim().isEmpty ?? true)) return null;
      final value = double.tryParse(
        Fa.toLatinDigits(text ?? '').replaceAll('٫', '.'),
      );
      return value == null || !value.isFinite || value < min || value > max
          ? 'عدد بین ${Fmt.num('$min')} تا ${Fmt.num('$max')} وارد کن.'
          : null;
    }

    final navigator = Navigator.of(context);
    final route = ModalBottomSheetRoute<void>(
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, updateSheet) => SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'مشخصات شخصی',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'اگر وزن را تغییر بدهی، به عنوان ثبت امروز ذخیره می‌شود. هدف‌های برنامه بر اساس مشخصات به‌روز می‌شوند؛ هدف سفارشی حفظ می‌شود.',
                      style: TextStyle(fontSize: 12, height: 1.8),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: age,
                      enabled: !saving,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'سن'),
                      validator: (v) => validate(v, 13, 120),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<Sex>(
                      value: sex,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'جنسیت'),
                      items: const [
                        DropdownMenuItem(value: Sex.female, child: Text('زن')),
                        DropdownMenuItem(value: Sex.male, child: Text('مرد')),
                      ],
                      onChanged: saving ? null : (v) => sex = v!,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: height,
                      enabled: !saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'قد (سانتی‌متر)',
                      ),
                      validator: (v) => validate(v, 100, 250),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: weight,
                      enabled: !saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'وزن امروز (کیلوگرم)',
                      ),
                      validator: (v) => validate(v, 25, 400),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: target,
                      enabled: !saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'وزن هدف (اختیاری)',
                      ),
                      validator: (v) => validate(v, 25, 400, optional: true),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<ActivityLevel>(
                      value: activity,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'سطح فعالیت',
                      ),
                      items: [
                        for (final value in ActivityLevel.values)
                          DropdownMenuItem(
                            value: value,
                            child: Text(
                              value.labelFa,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: saving ? null : (v) => activity = v!,
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: saving
                            ? null
                            : () async {
                                if (!form.currentState!.validate()) return;
                                double parse(TextEditingController c) =>
                                    double.parse(
                                      Fa.toLatinDigits(
                                        c.text,
                                      ).replaceAll('٫', '.'),
                                    );
                                final editedAge = parse(age).round();
                                final editedHeight = parse(height);
                                final editedWeight = parse(weight);
                                final editedTarget = target.text.trim().isEmpty
                                    ? null
                                    : parse(target);
                                updateSheet(() => saving = true);
                                try {
                                  await state.updateBodyProfile(
                                    age: editedAge,
                                    sex: sex,
                                    heightCm: editedHeight,
                                    weightKg: editedWeight,
                                    activity: activity,
                                    targetWeightKg: editedTarget,
                                    clearTargetWeight: editedTarget == null,
                                  );
                                  if (context.mounted) Navigator.pop(context);
                                } catch (_) {
                                  if (context.mounted) {
                                    updateSheet(() => saving = false);
                                  }
                                  if (mounted) {
                                    _message(
                                      'ذخیره انجام نشد؛ دوباره تلاش کن.',
                                    );
                                  }
                                }
                              },
                        child: Text(saving ? 'در حال ذخیره…' : 'ذخیره مشخصات'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await navigator.push(route);
    await route.completed;
    for (final controller in [age, height, weight, target]) {
      controller.dispose();
    }
  }

  Future<void> _pickCustomRange() async {
    final today = JalaliDate.today();
    final from = TextEditingController(
      text: (_customRange?.startKey ?? today.addDays(-29).key).replaceAll(
        '-',
        '/',
      ),
    );
    final to = TextEditingController(
      text: (_customRange?.endKey ?? today.key).replaceAll('-', '/'),
    );
    final form = GlobalKey<FormState>();
    String? key(String? text) {
      final parts = Fa.toLatinDigits(
        text ?? '',
      ).replaceAll('-', '/').split('/');
      if (parts.length != 3) return null;
      final y = int.tryParse(parts[0]),
          m = int.tryParse(parts[1]),
          d = int.tryParse(parts[2]);
      if (y == null ||
          m == null ||
          d == null ||
          y < 1300 ||
          y > today.year ||
          m < 1 ||
          m > 12 ||
          d < 1 ||
          d > JalaliDate.daysInMonth(y, m)) {
        return null;
      }
      final result = JalaliDate(y, m, d).key;
      return result.compareTo(today.key) > 0 ? null : result;
    }

    final navigator = Navigator.of(context, rootNavigator: true);
    final route = DialogRoute<ProfileDateRange>(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      builder: (context) => AlertDialog(
        title: const Text('بازه دلخواه'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'تاریخ شمسی؛ مثال ۱۴۰۵/۰۷/۰۱',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: from,
                decoration: const InputDecoration(labelText: 'از تاریخ'),
                validator: (v) => key(v) == null
                    ? 'تاریخ شمسی معتبر تا امروز وارد کن.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: to,
                decoration: const InputDecoration(labelText: 'تا تاریخ'),
                validator: (v) {
                  final end = key(v);
                  if (end == null) return 'تاریخ شمسی معتبر تا امروز وارد کن.';
                  return key(from.text) != null &&
                          end.compareTo(key(from.text)!) < 0
                      ? 'پایان باید بعد از شروع باشد.'
                      : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(
                  context,
                  ProfileDateRange(
                    startKey: key(from.text),
                    endKey: key(to.text)!,
                  ),
                );
              }
            },
            child: const Text('نمایش'),
          ),
        ],
      ),
    );
    final result = await navigator.push(route);
    await route.completed;
    from.dispose();
    to.dispose();
    if (result != null && mounted) {
      setState(() {
        _customRange = result;
        _calendarMonth = _month(JalaliDate.fromKey(result.endKey));
        _timelineLimit = 40;
      });
    }
  }

  Future<void> _dayDetail(ProfileStatistics stats, String key) async {
    final day = stats.day(key);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                JalaliDate.fromKey(key).longFa,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (day.categories == 0)
                const _Empty('برای این روز چیزی ثبت نشده است.'),
              for (final meal in day.meals)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.restaurant_outlined),
                  title: Text(meal.type.labelFa),
                  subtitle: Text(meal.items.map((e) => e.nameFa).join('، ')),
                  trailing: Text(
                    Fmt.timeOfDay(meal.loggedAtUtc.toLocal()),
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              for (final fast in day.fasts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.timelapse_rounded),
                  title: Text(
                    fast.completed ? 'فست مطابق برنامه' : 'فست پایان‌یافته',
                  ),
                  subtitle: Text(_duration(fast.actualHours)),
                ),
              if (day.waterMl > 0)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.water_drop_outlined),
                  title: Text('${Fmt.num('${day.waterMl}')} میلی‌لیتر آب'),
                ),
              if (day.weight != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.scale_outlined),
                  title: Text('${Fmt.num('${day.weight!.kg}')} کیلوگرم وزن'),
                ),
              if (day.measurement != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.straighten),
                  title: const Text('اندازه‌های بدن'),
                  subtitle: Text(
                    [
                      if (day.measurement!.waistCm != null)
                        'کمر ${day.measurement!.waistCm}',
                      if (day.measurement!.hipCm != null)
                        'باسن ${day.measurement!.hipCm}',
                      if (day.measurement!.neckCm != null)
                        'گردن ${day.measurement!.neckCm}',
                      if (day.measurement!.armCm != null)
                        'بازو ${day.measurement!.armCm}',
                    ].map(Fmt.num).join(' • '),
                  ),
                ),
              if (day.wellbeing != null)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.wb_twilight),
                  title: const Text('حال و خواب'),
                  subtitle: Text(
                    Fmt.num(
                      'حال ${day.wellbeing!.mood}/۵ • انرژی ${day.wellbeing!.energy}/۵ • خواب ${day.wellbeing!.sleepQuality}/۵',
                    ),
                  ),
                ),
              if (day.activity != null &&
                  (day.activity!.steps > 0 ||
                      day.activity!.exerciseMinutes > 0 ||
                      day.activity!.distanceMeters > 0 ||
                      day.activity!.activeKcal > 0))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.directions_walk),
                  title: Text(
                    '${Fmt.num('${day.activity!.steps}')} قدم دریافت‌شده',
                  ),
                  subtitle: Text(
                    '${Fmt.num((day.activity!.distanceMeters / 1000).toStringAsFixed(1))} کیلومتر • ${Fmt.num(day.activity!.exerciseMinutes.round().toString())} دقیقه ورزش • ${Fmt.kcal(day.activity!.activeKcal)} انرژی فعالیت',
                  ),
                ),
              for (final event in day.visibleGrowthEvents)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_eventIcon(event.kind), color: _gold),
                  title: Text(event.titleFa),
                  subtitle: Text(event.detailFa),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        height: 1.8,
        color: AppTheme.secondaryText(context),
      ),
    ),
  );
}

class _SparkChart extends StatefulWidget {
  const _SparkChart({
    required this.points,
    required this.unit,
    required this.color,
  });
  final List<ProfileSeriesPoint> points;
  final String unit;
  final Color color;
  @override
  State<_SparkChart> createState() => _SparkChartState();
}

class _SparkChartState extends State<_SparkChart> {
  int? _selected;
  @override
  void didUpdateWidget(covariant _SparkChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    final points = widget.points;
    if (points.isEmpty) {
      return const _Empty('در این بازه هنوز داده‌ای برای نمودار ثبت نشده است.');
    }
    final selected =
        points[(_selected ?? points.length - 1).clamp(0, points.length - 1)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) => Semantics(
            label:
                'نمودار ${widget.unit}، ${points.length} ثبت؛ برای اعداد دقیق فهرست را باز کن',
            child: GestureDetector(
              onTapDown: (event) {
                final firstDay = JalaliDate.fromKey(
                  points.first.dateKey,
                ).epochDay;
                final lastDay = JalaliDate.fromKey(
                  points.last.dateKey,
                ).epochDay;
                final target =
                    firstDay +
                    (event.localPosition.dx / box.maxWidth).clamp(0, 1) *
                        (lastDay - firstDay);
                var nearest = 0;
                var distance = double.infinity;
                for (var i = 0; i < points.length; i++) {
                  final next =
                      (JalaliDate.fromKey(points[i].dateKey).epochDay - target)
                          .abs();
                  if (next < distance) {
                    nearest = i;
                    distance = next.toDouble();
                  }
                }
                setState(() => _selected = nearest);
              },
              child: SizedBox(
                height: 108,
                width: double.infinity,
                child: CustomPaint(
                  painter: _SparkPainter(points, widget.color, _selected),
                ),
              ),
            ),
          ),
        ),
        Text(
          '${JalaliDate.fromKey(selected.dateKey).shortFa} • ${Fmt.num(selected.value.toStringAsFixed(1))} ${widget.unit}',
          style: TextStyle(
            fontSize: 11,
            color: widget.color,
            fontWeight: FontWeight.w700,
          ),
        ),
        TextButton.icon(
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            showDragHandle: true,
            builder: (context) => SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'ثبت‌های نمودار (${widget.unit})',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  for (final point in points.reversed)
                    ListTile(
                      title: Text(JalaliDate.fromKey(point.dateKey).shortFa),
                      trailing: Text(
                        '${Fmt.num(point.value.toStringAsFixed(1))} ${widget.unit}',
                      ),
                    ),
                ],
              ),
            ),
          ),
          icon: const Icon(Icons.table_rows_outlined, size: 17),
          label: const Text('فهرست اعداد', style: TextStyle(fontSize: 11)),
        ),
      ],
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.points, this.color, this.selected);
  final List<ProfileSeriesPoint> points;
  final Color color;
  final int? selected;
  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty || size.width <= 16) return;
    final values = points.map((e) => e.value).toList();
    final minimum = values.reduce(math.min), maximum = values.reduce(math.max);
    final spread = maximum - minimum;
    final padding = spread == 0
        ? math.max(1.0, maximum.abs() * .1)
        : spread * .15;
    final low = minimum - padding, high = maximum + padding;
    final first = JalaliDate.fromKey(points.first.dateKey).epochDay;
    final last = JalaliDate.fromKey(points.last.dateKey).epochDay;
    final positions = [
      for (final point in points)
        Offset(
          last == first
              ? size.width / 2
              : 8 +
                    (JalaliDate.fromKey(point.dateKey).epochDay - first) /
                        (last - first) *
                        (size.width - 16),
          8 + (high - point.value) / (high - low) * (size.height - 20),
        ),
    ];
    final guide = Paint()
      ..color = color.withValues(alpha: .1)
      ..strokeWidth = 1;
    for (var row = 0; row < 3; row++) {
      final y = 12 + row * (size.height - 24) / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
    }
    final line = Path()..moveTo(positions.first.dx, positions.first.dy);
    for (final point in positions.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    if (positions.length > 1) {
      final fill = Path.from(line)
        ..lineTo(positions.last.dx, size.height)
        ..lineTo(positions.first.dx, size.height)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              color.withValues(alpha: .23),
              color.withValues(alpha: .015),
            ],
          ).createShader(Offset.zero & size),
      );
      canvas.drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }
    for (var i = 0; i < positions.length; i++) {
      canvas.drawCircle(
        positions[i],
        i == selected ? 5 : 3,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      old.points != points || old.color != color || old.selected != selected;
}
