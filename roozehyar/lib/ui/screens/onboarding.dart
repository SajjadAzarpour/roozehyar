/// Persian RTL onboarding (spec §8 screens 1–4): welcome, goal, safety
/// screening, personal plan summary. Fasting-only / tracking-only modes are
/// not forced into a weight-loss goal.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/persian/fa.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/fasting/fasting.dart';
import '../../domain/nutrition/nutrition_engine.dart';
import '../../domain/safety/safety.dart';
import '../motion.dart';
import '../widgets/common.dart';

class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key});
  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  final _pageCtrl = PageController();
  int _page = 0;

  // collected answers
  AppMode _mode = AppMode.caloriesOnly;
  final _age = TextEditingController(text: '30');
  final _height = TextEditingController(text: '172');
  final _weight = TextEditingController(text: '78');
  final _targetW = TextEditingController(text: '');
  Sex _sex = Sex.male;
  ActivityLevel _activity = ActivityLevel.light;
  final Set<HealthFlag> _flags = {HealthFlag.none};
  FastingSchedule _schedule = FastingSchedule.byId('16x8')!;

  @override
  void dispose() {
    _pageCtrl.dispose();
    _age.dispose();
    _height.dispose();
    _weight.dispose();
    _targetW.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < 4) {
      Motion.selection();
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _back() {
    Motion.selection();
    _pageCtrl.previousPage(
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOut,
    );
  }

  Future<void> _finish() async {
    final state = AppScope.of(context);
    final age = int.tryParse(_age.text) ?? 30;
    final h = double.tryParse(_height.text) ?? 170;
    final w = double.tryParse(_weight.text) ?? 75;
    final tw = double.tryParse(_targetW.text);
    if (age < 10 ||
        age > 120 ||
        h < 80 ||
        h > 250 ||
        w < 25 ||
        w > 400 ||
        (tw != null && (tw < 25 || tw > 400))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'سن، قد و وزن را با مقدار واقعی و در محدوده مجاز وارد کنید.',
          ),
        ),
      );
      return;
    }
    final flags = {..._flags};
    if (w / ((h / 100) * (h / 100)) < 18.5) flags.add(HealthFlag.underweight);
    if (age < 18) flags.add(HealthFlag.under18);
    final screening = ScreeningAnswers(flags: flags);
    var mode = _mode;
    if (screening.blockAggressivePlans && !screening.allowsMode(mode)) {
      mode = AppMode.caloriesOnly;
    }
    final body = BodyProfile(
      age: age,
      sex: _sex,
      heightCm: h,
      weightKg: w,
      targetWeightKg:
          mode == AppMode.caloriesOnly || mode == AppMode.fastingOnly
          ? null
          : tw,
      activity: _activity,
    );
    final plan = computePlan(profile: body, mode: mode, targetWeightKg: tw);
    final profile = UserProfileData(
      body: body,
      mode: mode,
      goalKcal: plan.targets.kcal,
      macroTargets: plan.targets,
      screening: screening,
      scheduleId: _schedule.id,
      customSchedules: _schedule.isCustom ? [_schedule] : const [],
      allergensFa: const [],
      budget: 'معمولی',
      calibration: const {},
      perFoodUnitGrams: const {},
      ramadanActive: false,
      lat: 35.69,
      lng: 51.39,
      tzOffset: DateTime.now().timeZoneOffset.inMinutes / 60.0,
      prayerMethod: 'tehran',
      fajrOffsetMin: 0,
      maghribOffsetMin: 0,
    );
    await state.completeOnboarding(profile);
  }

  bool get _canFinish => _page == 4;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ConceptBackdrop(
        sceneAsset: switch (_page) {
          2 || 3 => 'page_scene_features',
          _ => 'page_scene_dashboard',
        },
        child: SafeArea(
          child: Column(
            children: [
              if (_page > 0)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IconButton(
                    onPressed: _back,
                    icon: const Icon(Icons.arrow_forward),
                  ),
                ),
              Expanded(
                child: PageView(
                  controller: _pageCtrl,
                  physics: const NeverScrollableScrollPhysics(),
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    _welcome(),
                    _goal(),
                    _safety(),
                    _details(),
                    _planSummary(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _canFinish
                        ? () {
                            Celebration.burst(context, count: 120);
                            _finish();
                          }
                        : _next,
                    child: Text(_canFinish ? 'شروع فستینو' : 'ادامه'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Page 1: welcome ──────────────────────────────────────────────────
  Widget _welcome() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: ClipPath(
            clipper: ArchClipper(),
            child: Container(
              color: AppTheme.emerald.withValues(alpha: 0.06),
              margin: const EdgeInsets.all(24),
            ),
          ),
        ),
        SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  const Floaty(
                    amplitude: 7,
                    child: AppImage(
                      'welcome_keto_feast_hero',
                      height: 300,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      cacheWidth: 900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const AppImage('leaf_brand_emblem', height: 44),
                  Text(
                    'خوش آمدید',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.emeraldDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'ثبت غذای ایرانی در چند ثانیه، برنامه فست منعطف، '
                    'محاسبات کاملاً آفلاین و پیشنهادهایی هماهنگ با سفره ایرانی.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.8,
                      color: AppTheme.ink,
                    ),
                  ),
                  const DecorDivider(label: '۱۰۰٪ آفلاین · بدون اکانت'),
                  const AppImage('tile_ornament_corner', height: 60),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Page 2: goal ─────────────────────────────────────────────────────
  Widget _goal() {
    return _pageScaffold('هدفت چیه؟', [
      _goalCard(
        'کاهش وزن',
        'caloriesOnly',
        'goal_weight_scale',
        'کالری‌شماری با هدف وزنی ملایم',
      ),
      _goalCard(
        'حفظ وزن',
        'fastingOnly',
        'goal_balance_stones',
        'فقط فستینگ یا حفظ عادات',
      ),
      _goalCard(
        'بهبود عادت غذایی',
        'lowCarb',
        'goal_sprout_bowl',
        'کم‌کربوهیدرات و غذاهای سالم‌تر',
      ),
      const SizedBox(height: 8),
      _modeChip('کیتو', AppMode.keto, 'keto'),
      _modeChip('هدف سفارشی', AppMode.custom, 'custom'),
    ]);
  }

  Widget _goalCard(String title, String modeKey, String image, String sub) {
    final selected =
        _mode.labelFa == title ||
        (_mode == AppMode.caloriesOnly && title == 'کاهش وزن') ||
        (_mode == AppMode.fastingOnly && title == 'حفظ وزن') ||
        (_mode == AppMode.lowCarb && title == 'بهبود عادت غذایی');
    return SoftCard(
      onTap: () => setState(
        () => _mode = switch (modeKey) {
          'caloriesOnly' => AppMode.caloriesOnly,
          'fastingOnly' => AppMode.fastingOnly,
          _ => AppMode.lowCarb,
        },
      ),
      child: Row(
        children: [
          AppImage(image, height: 76, width: 80, fit: BoxFit.contain),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                Text(
                  sub,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.secondaryText(context),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? AppTheme.emerald : null,
          ),
        ],
      ),
    );
  }

  Widget _modeChip(String label, AppMode mode, String key) {
    final sel = _mode == mode;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: sel,
        onSelected: (_) => setState(() => _mode = mode),
      ),
    );
  }

  // ── Page 3: safety screening ─────────────────────────────────────────
  Widget _safety() {
    final options = [
      HealthFlag.pregnant,
      HealthFlag.eatingDisorder,
      HealthFlag.type1Diabetes,
      HealthFlag.glucoseMeds,
      HealthFlag.kidneyLiver,
      HealthFlag.recentSurgery,
    ];
    return _pageScaffold('بررسی شرایط سلامتی', [
      const SoftCard(
        child: Text(
          SafetyCopy.notice,
          style: TextStyle(fontSize: 13, height: 1.7),
        ),
      ),
      const SizedBox(height: 8),
      const AppImage(
        'onboarding_safety_shield',
        height: 160,
        cacheWidth: 480,
        fallback: Icon(
          Icons.health_and_safety_outlined,
          size: 64,
          color: AppTheme.emerald,
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'کدام‌یک شامل حالت می‌شود؟',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      for (final o in options)
        CheckboxListTile(
          value: _flags.contains(o),
          onChanged: (v) => setState(() {
            if (v == true) {
              _flags.add(o);
              _flags.remove(HealthFlag.none);
            } else {
              _flags.remove(o);
              if (_flags.isEmpty) _flags.add(HealthFlag.none);
            }
          }),
          title: Text(o.labelFa),
          dense: true,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: AppTheme.emerald,
        ),
      if (ScreeningAnswers(flags: _flags).hasRisk) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.saffron.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.saffron.withValues(alpha: 0.4)),
          ),
          child: Text(
            ScreeningAnswers(flags: _flags).explanationFa,
            style: const TextStyle(fontSize: 13, height: 1.7),
          ),
        ),
      ],
    ]);
  }

  // ── Page 4: details ──────────────────────────────────────────────────
  Widget _details() {
    return _pageScaffold('اطلاعات شخصی', [
      _field('سن', _age, unit: 'سال'),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _radio(
              'زن',
              Sex.female,
              _sex,
              (s) => setState(() => _sex = s),
            ),
          ),
          Expanded(
            child: _radio(
              'مرد',
              Sex.male,
              _sex,
              (s) => setState(() => _sex = s),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _field('قد (سانتی‌متر)', _height),
      const SizedBox(height: 10),
      _field('وزن فعلی (کیلوگرم)', _weight),
      const SizedBox(height: 10),
      _field('وزن هدف (اختیاری)', _targetW, unit: 'کیلوگرم'),
      const SizedBox(height: 12),
      const Text('سطح فعالیت', style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      for (final a in ActivityLevel.values)
        RadioListTile<ActivityLevel>(
          value: a,
          groupValue: _activity,
          onChanged: (v) => setState(() => _activity = v!),
          title: Text(a.labelFa, style: const TextStyle(fontSize: 14)),
          dense: true,
          activeColor: AppTheme.emerald,
        ),
      const SizedBox(height: 10),
      const Text(
        'برنامه فستینگ',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final s in FastingSchedule.presets)
            ChoiceChip(
              label: Text(s.labelFa),
              selected: _schedule.id == s.id,
              onSelected: (_) => setState(() => _schedule = s),
            ),
          ChoiceChip(
            label: const Text('سفارشی…'),
            selected: _schedule.isCustom,
            onSelected: (_) async {
              final hrs = await _askHours();
              if (hrs != null && mounted) {
                setState(
                  () => _schedule = FastingSchedule(
                    id: 'custom',
                    labelFa: '${Fmt.n(hrs)}:${Fmt.n((24 - hrs).round())}',
                    fastHours: hrs,
                    eatingHours: 24 - hrs,
                    isCustom: true,
                  ),
                );
              }
            },
          ),
        ],
      ),
    ]);
  }

  Future<double?> _askHours() async {
    final c = TextEditingController();
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ساعت فست'),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'مثلاً ۱۸'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('تایید'),
          ),
        ],
      ),
    );
    if (v == null || v.trim().isEmpty) return null;
    final hrs = double.tryParse(
      Fa.normalize(v).replaceAll('٫', '.').replaceAll('٬', ''),
    );
    if (hrs == null || !hrs.isFinite || hrs < 12 || hrs > 20) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('فست سفارشی باید بین ۱۲ تا ۲۰ ساعت باشد.'),
          ),
        );
      }
      return null;
    }
    return hrs;
  }

  Widget _field(String label, TextEditingController c, {String? unit}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 13)),
        const SizedBox(height: 4),
        TextField(
          controller: c,
          keyboardType: TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: unit),
        ),
      ],
    );
  }

  Widget _radio(String label, Sex value, Sex group, ValueChanged<Sex> on) {
    final sel = value == group;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => on(value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: sel ? AppTheme.emerald : AppTheme.goldLight,
          ),
          color: sel ? AppTheme.emerald.withValues(alpha: 0.07) : null,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }

  // ── Page 5: plan summary ─────────────────────────────────────────────
  Widget _planSummary() {
    final age = int.tryParse(_age.text) ?? 30;
    final h = double.tryParse(_height.text) ?? 170;
    final w = double.tryParse(_weight.text) ?? 75;
    final tw = double.tryParse(_targetW.text);
    final body = BodyProfile(
      age: age,
      sex: _sex,
      heightCm: h,
      weightKg: w,
      activity: _activity,
    );
    final flags = {..._flags};
    if (w / ((h / 100) * (h / 100)) < 18.5) flags.add(HealthFlag.underweight);
    final screening = ScreeningAnswers(flags: flags);
    var mode = _mode;
    if (screening.blockAggressivePlans && !screening.allowsMode(mode)) {
      mode = AppMode.caloriesOnly;
    }
    final plan = computePlan(profile: body, mode: mode, targetWeightKg: tw);
    final t = plan.targets;
    return _pageScaffold('برنامه پیشنهادی من', [
      SoftCard(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'حالت',
                  style: TextStyle(color: AppTheme.secondaryText(context)),
                ),
                Text(
                  '${mode.labelFa} · ${_schedule.labelFa}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const Divider(),
            _row('کالری روزانه (تخمینی)', '${Fmt.n(t.kcal.round())} کیلوکالری'),
            _row('پروتئین', '${Fmt.n(t.protein.round())} گرم'),
            _row('چربی', '${Fmt.n(t.fat.round())} گرم'),
            _row('کربوهیدرات خالص', '${Fmt.n(t.netCarbs.round())} گرم'),
            _row('فیبر', '${Fmt.n(t.fiber.round())} گرم'),
            _row('آب', '${Fmt.n(t.waterMl.round())} میلی‌لیتر'),
          ],
        ),
      ),
      const SizedBox(height: 10),
      const AppImage('macro_nutrition_symbols', height: 90),
      const SizedBox(height: 6),
      Text(
        'همه مقادیر تخمینی‌اند و همیشه قابل ویراکنند. '
        '${SafetyCopy.notice}',
        style: TextStyle(
          fontSize: 12,
          color: AppTheme.secondaryText(context),
          height: 1.7,
        ),
      ),
      if (plan.clampedToSafetyFloor)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            plan.notesFa.join(' '),
            style: const TextStyle(color: AppTheme.saffron, fontSize: 13),
          ),
        ),
    ]);
  }

  Widget _row(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: const TextStyle(fontSize: 14)),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );

  Widget _pageScaffold(String title, List<Widget> children) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppTheme.emerald,
            ),
          ),
          const DecorDivider(),
          ...children,
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
