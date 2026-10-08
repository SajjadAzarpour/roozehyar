/// Daily journal: live summaries, small habits and useful offline shortcuts.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/jalali/jalali.dart';
import '../../core/ui/theme.dart';
import '../../data/models.dart';
import '../../domain/fasting/fasting.dart';
import '../../domain/gamification/rewards.dart';
import '../../domain/recommendation/recommender.dart';
import '../../state/app_state.dart';
import '../motion.dart';
import '../widgets/common.dart';
import '../widgets/food_artwork.dart';
import '../widgets/garden_stage_artwork.dart';
import '../widgets/growth_artwork.dart';
import 'add_meal_screen.dart';
import 'diary_screen.dart';
import 'fasting_screen.dart';
import 'missions_screen.dart';
import 'profile_screen.dart';
import 'suggestion_screen.dart';
import 'wellbeing_screen.dart';

bool missionsOutstanding(AppState state) =>
    state.todaysMissions().any((mission) => !mission.done);

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final greeting = state.now.hour < 12
        ? 'صبح بخیر'
        : state.now.hour < 18
        ? 'روزت بخیر'
        : 'عصرت بخیر';
    return Scaffold(
      appBar: PersianAppBar(
        title: 'امروز',
        subtitle: JalaliDate.fromDateTime(state.now).longFa,
        lead: IconButton(
          key: const ValueKey('home-profile-button'),
          tooltip: 'پروفایل من · سطح ${Fmt.n(state.journeyProgress.level)}',
          onPressed: () => pushScoped(context, const ProfileScreen()),
          icon: SizedBox.square(
            dimension: 44,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                GameAvatar(
                  avatarId: state.growth.activeAvatarId,
                  frameId: state.growth.equippedFrame?.id,
                  size: 42,
                  semanticsLabel: 'پروفایل من',
                ),
                Positioned(
                  bottom: -1,
                  right: -1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: gardenEmerald,
                      border: Border.all(color: gardenGold),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      child: Text(
                        Fmt.n(state.journeyProgress.level),
                        style: const TextStyle(
                          fontSize: 10,
                          color: gardenCream,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'دفترچه غذایی',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => pushScoped(context, const DiaryScreen()),
          ),
          IconButton(
            tooltip: 'ماموریت‌ها',
            icon: Badge(
              isLabelVisible: missionsOutstanding(state),
              backgroundColor: AppTheme.goldLight,
              child: Icon(
                Icons.eco_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            onPressed: () => pushScoped(context, const MissionsScreen()),
          ),
        ],
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_dashboard',
        child: RefreshIndicator(
          onRefresh: state.refresh,
          child: ListView(
            key: const ValueKey('home-list'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$greeting، امروز چطوری؟',
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'یک روز تازه، چند عادت کوچک',
                          style: TextStyle(
                            color: AppTheme.secondaryText(context),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const _Tag(
                    label: 'آفلاین',
                    icon: Icons.offline_bolt_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              FadeSlideIn(child: _FastingSummary(state: state)),
              const SizedBox(height: 18),
              _SectionHeader(
                title: 'برای وعده بعد',
                detail: 'از میان غذاهای آشنای ایرانی',
                action: 'همه پیشنهادها',
                onAction: () => pushScoped(context, const SuggestionScreen()),
              ),
              const SizedBox(height: 12),
              _Suggestions(state: state),
              const SizedBox(height: 20),
              const _QuickActions(),
              const SizedBox(height: 22),
              _SectionHeader(
                title: 'نگاهی به امروز',
                detail: 'ثبت‌های تو، در یک نگاه',
                icon: Icons.wb_sunny_outlined,
              ),
              const SizedBox(height: 12),
              _EnergySummary(state: state),
              const SizedBox(height: 14),
              _MacroGrid(state: state),
              const SizedBox(height: 22),
              _HydrationCard(state: state),
              const SizedBox(height: 22),
              _GardenSummary(state: state),
              const SizedBox(height: 22),
              _WellbeingNote(state: state),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  'قدم‌های کوچک امروز، داستان فردای تو',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.tertiaryText(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, this.icon, this.color});
  final String label;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tint.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: tint),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: tint,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FastingSummary extends StatelessWidget {
  const _FastingSummary({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final session = state.activeSession;
    final paused = session?.status == SessionStatus.paused;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 19;
    final counter = Text(
      session == null ? 'ریتم روز تو' : Fmt.clock(state.sessionElapsed),
      textDirection: session == null ? TextDirection.rtl : TextDirection.ltr,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: largeText
            ? Theme.of(context).colorScheme.primary
            : AppTheme.emeraldDark,
        fontSize: session == null ? 20 : 29,
        fontWeight: FontWeight.w800,
      ),
    );
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: AspectRatio(
              aspectRatio: 1.5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const AppImage(
                    'persian_fasting_garden_v1',
                    height: 300,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    cacheWidth: 1200,
                  ),
                  if (!largeText)
                    Align(
                      alignment: const Alignment(-0.015, -0.16),
                      child: FractionallySizedBox(
                        widthFactor: 0.32,
                        heightFactor: 0.36,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FittedBox(fit: BoxFit.scaleDown, child: counter),
                            const SizedBox(height: 4),
                            Text(
                              session == null
                                  ? 'یک شروع آرام'
                                  : paused
                                  ? 'در مکث'
                                  : 'زمان سپری‌شده',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppTheme.emeraldDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (largeText) ...[
                  FittedBox(fit: BoxFit.scaleDown, child: counter),
                  const SizedBox(height: 14),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Tag(
                      label: session == null
                          ? 'ریتم روزانه'
                          : paused
                          ? 'در مکث'
                          : 'فست در جریان',
                      icon: paused
                          ? Icons.pause_rounded
                          : Icons.nights_stay_outlined,
                    ),
                    _Tag(label: 'برنامه ${state.currentSchedule().labelFa}'),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  paused
                      ? 'زمان‌سنج متوقف است؛ ادامه با انتخاب تو.'
                      : session == null
                      ? 'با یک شروع آرام، روزت را بساز.'
                      : 'با ریتم خودت پیش برو؛ هر لحظه می‌توانی مکث کنی.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.7,
                    color: AppTheme.secondaryText(context),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => pushScoped(context, const FastingScreen()),
                  icon: Icon(
                    session == null
                        ? Icons.play_arrow_rounded
                        : Icons.chevron_right_rounded,
                  ),
                  label: Text(session == null ? 'شروع فست' : 'مشاهده فست'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final actions = [
      ('ثبت غذا', Icons.add_rounded, const AddMealScreen()),
      ('دفترچه', Icons.menu_book_outlined, const DiaryScreen()),
      ('حال امروز', Icons.sentiment_satisfied_alt, const WellbeingScreen()),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final vertical = MediaQuery.textScalerOf(context).scale(12) > 18;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < actions.length; i++)
              SizedBox(
                width: vertical
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 20) / 3,
                child: SoftCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 14,
                  ),
                  onTap: () => pushScoped(context, actions[i].$3),
                  child: vertical
                      ? Row(
                          children: [
                            _ActionIcon(icon: actions[i].$2, primary: i == 0),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                actions[i].$1,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, size: 20),
                          ],
                        )
                      : Column(
                          children: [
                            _ActionIcon(icon: actions[i].$2, primary: i == 0),
                            const SizedBox(height: 8),
                            Text(
                              actions[i].$1,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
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
  }
}

class _ActionIcon extends StatelessWidget {
  const _ActionIcon({required this.icon, this.primary = false});
  final IconData icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: primary ? 0.16 : 0.07),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, size: 23, color: color),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.detail,
    this.icon,
    this.action,
    this.onAction,
  });
  final String title;
  final String? detail;
  final IconData? icon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 18,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              child: Text(action!, style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
      if (detail != null)
        Text(
          detail!,
          style: TextStyle(
            color: AppTheme.secondaryText(context),
            fontSize: 12,
            height: 1.6,
          ),
        ),
    ],
  );
}

class _EnergySummary extends StatelessWidget {
  const _EnergySummary({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final total = state.todayTotals.kcal;
    final target = state.targets.kcal;
    final cosmetic = activeTimerThemeColor(state.data.activeTimerThemeId);
    final remaining = target - total;
    final tint = remaining < 0
        ? Theme.of(context).colorScheme.error
        : cosmetic == null
        ? Theme.of(context).colorScheme.primary
        : Color(cosmetic);
    final textTint = remaining < 0
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    final meals = state.data.mealsFor(todayKey());
    final ring = ProgressRing(
      size: 128,
      stroke: 10,
      value: target <= 0 ? 0 : total / target,
      color: tint,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedNumberText(
                value: total,
                builder: (_, value) => Text(
                  Fmt.num('${value.round()}'),
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          Text(
            'کیلوکالری',
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.secondaryText(context),
            ),
          ),
        ],
      ),
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'انرژی امروز',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          Fmt.num('${remaining.abs().round()}'),
          style: TextStyle(
            fontSize: 30,
            color: textTint,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          remaining < 0
              ? 'کیلوکالری بیش از هدف ثبت شده'
              : 'کیلوکالری تا هدف روز',
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.secondaryText(context),
            height: 1.6,
          ),
        ),
        const SizedBox(height: 10),
        _Tag(label: 'هدف ${Fmt.num('${target.round()}')}'),
      ],
    );
    return SoftCard(
      key: const ValueKey('energy-summary'),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 290 ||
                  MediaQuery.textScalerOf(context).scale(14) > 19) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    details,
                    const SizedBox(height: 18),
                    Center(child: ring),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 16),
                  ring,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: AppTheme.subtleBorder(context)),
          const SizedBox(height: 8),
          InkWell(
            key: const ValueKey('today-meals-link'),
            borderRadius: BorderRadius.circular(12),
            onTap: () => pushScoped(
              context,
              meals.isEmpty ? const AddMealScreen() : const DiaryScreen(),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.restaurant_outlined, size: 18, color: textTint),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      meals.isEmpty
                          ? 'اولین وعده امروزت را ثبت کن'
                          : '${Fmt.num('${meals.length}')} وعده ثبت‌شده · مرور دفترچه',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.secondaryText(context),
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 18),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroGrid extends StatelessWidget {
  const _MacroGrid({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final values = state.todayTotals;
    final goals = state.targets;
    final entries = [
      (
        'پروتئین',
        values.protein,
        goals.protein,
        Icons.egg_outlined,
        Theme.of(context).colorScheme.secondary,
      ),
      (
        'چربی',
        values.fat,
        goals.fat,
        Icons.water_drop_outlined,
        Theme.of(context).brightness == Brightness.dark
            ? AppTheme.goldLight
            : AppTheme.gold,
      ),
      (
        'کربو خالص',
        values.netCarbs,
        goals.netCarbs,
        Icons.grain_outlined,
        Theme.of(context).colorScheme.primary,
      ),
      (
        'فیبر',
        values.fiber,
        goals.fiber,
        Icons.eco_outlined,
        Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF8DCBA6)
            : AppTheme.teal,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = MediaQuery.textScalerOf(context).scale(13) > 19 ? 1 : 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final entry in entries)
              SizedBox(
                width: (constraints.maxWidth - (columns - 1) * 10) / columns,
                child: SoftCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(entry.$4, size: 19, color: entry.$5),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              entry.$1,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 5,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            Fmt.num('${entry.$2.round()}'),
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'از ${Fmt.num('${entry.$3.round()}')} گرم',
                            style: TextStyle(
                              fontSize: 10,
                              color: AppTheme.secondaryText(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TweenedDouble(
                        value: entry.$3 <= 0 ? 0 : entry.$2 / entry.$3,
                        builder: (_, ratio, __) => LinearProgressIndicator(
                          value: ratio,
                          minHeight: 5,
                          borderRadius: BorderRadius.circular(6),
                          color: entry.$5,
                          backgroundColor: entry.$5.withValues(alpha: 0.09),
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
  }
}

class _HydrationCard extends StatefulWidget {
  const _HydrationCard({required this.state});
  final AppState state;
  @override
  State<_HydrationCard> createState() => _HydrationCardState();
}

class _HydrationCardState extends State<_HydrationCard> {
  bool _saving = false;

  Future<void> _add(int ml) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final entry = await widget.state.addWaterWithUndo(ml);
      if (!mounted || entry == null) return;
      Motion.water();
      final messenger = ScaffoldMessenger.of(context);
      messenger.removeCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text('${Fmt.num('$ml')} میلی‌لیتر آب ثبت شد'),
          action: SnackBarAction(
            label: 'بازگردانی',
            onPressed: () async {
              try {
                await widget.state.undoWater(entry);
              } catch (_) {
                if (mounted) _showError();
              }
            },
          ),
        ),
      );
    } catch (_) {
      if (mounted) _showError();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('ثبت تغییرات انجام نشد؛ دوباره تلاش کن.')),
  );

  @override
  Widget build(BuildContext context) {
    final water = widget.state.data.waterFor(todayKey());
    final target = widget.state.targets.waterMl;
    final ratio = target <= 0 ? 0.0 : water / target;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final blue = dark ? const Color(0xFFA8D5E7) : const Color(0xFF346D87);
    return Container(
      key: const ValueKey('hydration-card'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF162C34) : AppTheme.sky,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: blue.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final details = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'آب امروز',
                    style: TextStyle(
                      fontSize: 17,
                      color: blue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      AnimatedNumberText(
                        value: water / 1000,
                        builder: (_, value) => Text(
                          Fmt.num(value.toStringAsFixed(1)),
                          key: const ValueKey('water-total'),
                          style: TextStyle(
                            fontSize: 30,
                            color: blue,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        'از ${Fmt.num((target / 1000).toStringAsFixed(1))} لیتر',
                        style: TextStyle(fontSize: 12, color: blue),
                      ),
                    ],
                  ),
                ],
              );
              const art = AppImage(
                'persian_water_carafe_v1',
                height: 142,
                width: 154,
                cacheWidth: 462,
              );
              if (constraints.maxWidth < 290 ||
                  MediaQuery.textScalerOf(context).scale(14) > 19) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Center(child: art),
                    details,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: details),
                  const SizedBox(width: 8),
                  art,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Semantics(
            label: 'پیشرفت آب امروز',
            value: '${Fmt.num('${(ratio.clamp(0, 1) * 100).round()}')} درصد',
            child: ExcludeSemantics(
              child: TweenedDouble(
                value: ratio,
                builder: (_, fill, __) => Row(
                  children: [
                    for (var i = 0; i < 8; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          height: 36,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: blue.withValues(alpha: 0.08),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(5),
                              bottom: Radius.circular(10),
                            ),
                            border: Border.all(
                              color: blue.withValues(alpha: 0.15),
                            ),
                          ),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              widthFactor: 1,
                              heightFactor: (fill * 8 - i).clamp(0, 1),
                              child: ColoredBox(
                                color: blue.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 15),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ml in [250, 500])
                FilledButton.tonalIcon(
                  key: ValueKey('add-water-$ml'),
                  onPressed: _saving ? null : () => _add(ml),
                  style: FilledButton.styleFrom(
                    backgroundColor: blue.withValues(alpha: 0.10),
                    foregroundColor: blue,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(
                    '${Fmt.num('$ml')} میلی‌لیتر',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'اشتباهی ثبت کردی؟ از «بازگردانی» استفاده کن.',
            style: TextStyle(fontSize: 10, height: 1.6, color: blue),
          ),
        ],
      ),
    );
  }
}

class _GardenSummary extends StatelessWidget {
  const _GardenSummary({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final missions = state.todaysMissions();
    final completed = missions.where((mission) => mission.done).length;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = Theme.of(context).colorScheme.primary;
    return SoftCard(
      onTap: () => pushScoped(context, const MissionsScreen()),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'باغ عادت‌های تو',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'هر ثبت کوچک، یک برگ تازه',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.secondaryText(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const AppImage(
                'reward_leaf_coin',
                height: 48,
                width: 48,
                cacheWidth: 144,
              ),
            ],
          ),
          const SizedBox(height: 14),
          GardenStageArtwork(
            stage: state.gardenStage,
            height: 138,
            width: double.infinity,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Tag(
                label: '${Fmt.num('${state.xp}')} امتیاز تجربه',
                icon: Icons.auto_awesome_outlined,
              ),
              _Tag(
                label: 'مرحله ${Fmt.num('${state.gardenStage + 1}')}',
                icon: Icons.spa_outlined,
              ),
              _Tag(
                label:
                    '${Fmt.num('$completed')} از ${Fmt.num('${missions.length}')} عادت امروز',
                color: dark ? AppTheme.goldLight : const Color(0xFF805B0D),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TweenedDouble(
            value: missions.isEmpty ? 0 : completed / missions.length,
            builder: (_, value, __) => LinearProgressIndicator(
              value: value,
              minHeight: 6,
              borderRadius: BorderRadius.circular(6),
              color: accent,
              backgroundColor: accent.withValues(alpha: 0.08),
            ),
          ),
          const SizedBox(height: 14),
          for (final mission in missions)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  MissionMarker(id: mission.id, done: mission.done, size: 25),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      mission.titleFa,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.6,
                        color: mission.done
                            ? AppTheme.secondaryText(context)
                            : null,
                      ),
                    ),
                  ),
                  if (mission.done)
                    Icon(Icons.check_rounded, color: accent, size: 18),
                ],
              ),
            ),
          const WalkingHabitHint(),
        ],
      ),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final suggestions = suggestNextMeal(
      mode: state.data.profile.mode,
      consumedToday: state.todayTotals,
      targets: state.targets,
      db: AppState.foods,
      allergensFa: state.data.profile.allergensFa,
      budget: state.data.profile.budget,
    );
    if (suggestions.isEmpty) {
      return const SoftCard(
        child: Text(
          'فعلاً پیشنهادی مطابق هدف امروزت پیدا نشد.',
          style: TextStyle(fontSize: 13),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 600 ||
            MediaQuery.textScalerOf(context).scale(14) > 19;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final suggestion in suggestions.take(2))
              SizedBox(
                width: stacked
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 12) / 2,
                child: SoftCard(
                  padding: const EdgeInsets.all(10),
                  onTap: () => pushScoped(context, const SuggestionScreen()),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FoodArtwork(
                        food: suggestion.food,
                        asset: suggestion.food.image,
                        label: suggestion.food.nameFa,
                        height: stacked ? 220 : 200,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        suggestion.food.nameFa,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.6,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        suggestion.reasonFa,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.7,
                          color: AppTheme.secondaryText(context),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _Tag(
                        label:
                            '${Fmt.num('${suggestion.kcal.round()}')} کیلوکالری',
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _WellbeingNote extends StatelessWidget {
  const _WellbeingNote({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final entry = state.wellbeingFor(todayKey());
    return SoftCard(
      onTap: () => pushScoped(context, const WellbeingScreen()),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ClipRRect(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            child: AppImage(
              'persian_wellbeing_tea_v1',
              height: 168,
              width: double.infinity,
              fit: BoxFit.cover,
              cacheWidth: 900,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry == null
                            ? 'حال امروزت هم مهم است'
                            : 'حال امروزت ثبت شد',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        entry == null
                            ? 'یک مکث کوتاه برای انرژی، حس و خواب'
                            : 'انرژی ${Fmt.num('${entry.energy}')} از ۵ · مرور و ویرایش',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.7,
                          color: AppTheme.secondaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(Icons.chevron_right_rounded, size: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
