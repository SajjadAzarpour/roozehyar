/// The 110-level sky garden: live progression, cosmetic rewards and collection.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../data/growth_data.dart';
import '../../domain/gamification/gamification.dart';
import '../../domain/gamification/growth_journey.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/growth_artwork.dart';
import 'missions_screen.dart';

class GrowthJourneyScreen extends StatefulWidget {
  const GrowthJourneyScreen({super.key});
  @override
  State<GrowthJourneyScreen> createState() => _GrowthJourneyScreenState();
}

class _GrowthJourneyScreenState extends State<GrowthJourneyScreen> {
  int? _chapterNumber;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final growth = state.growth;
    final level = growth.highestLevel;
    final current = GrowthJourney.chapterForLevel(level);
    final chapter =
        GrowthJourney.chapters[(_chapterNumber ?? current.number) - 1];
    final next = level < GrowthJourney.maxLevel
        ? GrowthJourney.rewardForLevel(level + 1)
        : null;
    return Scaffold(
      backgroundColor: const Color(0xFFD5E2E3),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: CustomScrollView(
              key: const ValueKey('sky-garden-scroll'),
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: GardenParchment(
                      forceLight: true,
                      padding: const EdgeInsets.fromLTRB(10, 12, 14, 14),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconButton(
                                tooltip: 'بازگشت',
                                onPressed: () => Navigator.maybePop(context),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: gardenInk,
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'باغ‌های آسمانی',
                                      style: TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.w700,
                                        height: 1.3,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      'هر انتخاب آگاهانه، یک جوانه تازه',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: gardenInk.withValues(alpha: .7),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              GameAvatar(
                                avatarId: growth.activeAvatarId,
                                frameId: growth.equippedFrame?.id,
                                size: 62,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Flexible(
                                flex: 2,
                                child: Text(
                                  'سطح ${Fmt.n(level)}',
                                  key: const ValueKey('growth-current-level'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 3,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: LinearProgressIndicator(
                                    value: state.journeyProgress.fraction,
                                    minHeight: 12,
                                    color: gardenEmerald,
                                    backgroundColor: const Color(0xFFD6CCAC),
                                    semanticsLabel: 'پیشرفت سطح',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                flex: 2,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${Fmt.n(level)} / ${Fmt.n(110)}',
                                    textDirection: TextDirection.ltr,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            level == GrowthJourney.maxLevel
                                ? 'درخت زندگی شکوفا شده؛ عادت‌های خوبت ادامه دارند'
                                : '${Fmt.n(state.xp)} XP · ${Fmt.n(state.journeyProgress.xpToNextLevel)} XP تا سطح بعد',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF667665),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _ChapterSelector(
                      chapter: chapter,
                      onPrevious: chapter.number > 1
                          ? () => setState(
                              () => _chapterNumber = chapter.number - 1,
                            )
                          : null,
                      onNext: chapter.number < 11
                          ? () => setState(
                              () => _chapterNumber = chapter.number + 1,
                            )
                          : null,
                      onSelect: () =>
                          _chooseChapter(context, chapter.number, level),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 0),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 5,
                      children: [
                        _MiniAction(
                          'مجموعه جوایز',
                          Icons.auto_awesome_rounded,
                          () => _showCollection(context),
                        ),
                        _MiniAction(
                          'چطور رشد کنم؟',
                          Icons.eco_rounded,
                          () => _showXpGuide(context),
                        ),
                        if (chapter.number != current.number)
                          _MiniAction(
                            'سطح من',
                            Icons.my_location_rounded,
                            () =>
                                setState(() => _chapterNumber = current.number),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: _EquippedGardenShelf(growth: growth)),
                SliverToBoxAdapter(
                  child: SkyGardenMap(
                    key: ValueKey('growth-map-${chapter.number}'),
                    chapter: chapter,
                    highestLevel: level,
                    decoration: growth.equippedRewardId(GrowthRewardKind.trail),
                    onLevelTap: (number) => _showReward(context, number),
                  ),
                ),
                if (next != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: InkWell(
                        key: const ValueKey('growth-next-reward'),
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => _showReward(context, next.level),
                        child: GardenParchment(
                          forceLight: true,
                          child: Row(
                            children: [
                              _RewardArtwork(reward: next, size: 66),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'جایزه بعدی',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF677264),
                                      ),
                                    ),
                                    Text(
                                      next.titleFa,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'با رسیدن به سطح ${Fmt.n(next.level)}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_left_rounded,
                                color: Color(0xFFBB8C33),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                    child: Text(
                      'رشد با ثبت، یادگیری و مراقبت از خود؛ هر سطح یک یادگاری تازه. پیشرفتت با یک روز استراحت از بین نمی‌رود.',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.8,
                        color: gardenInk,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _chooseChapter(BuildContext context, int selected, int level) {
    _gardenSheet(
      context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'سفر در باغ‌های آسمانی',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            '${Fmt.n(11)} جزیره · ${Fmt.n(110)} سطح · هر سطح یک جایزه',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 14),
          for (final chapter in GrowthJourney.chapters)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: selected == chapter.number
                      ? const Color(0xFFE0ECD8)
                      : const Color(0xFFFCF5E6),
                  border: Border.all(
                    color: selected == chapter.number
                        ? gardenEmerald
                        : const Color(0xFFDECB9C),
                  ),
                ),
                child: ListTile(
                  key: ValueKey('growth-chapter-${chapter.number}'),
                  leading: GameAvatar(
                    avatarId: chapter.avatarId,
                    size: 48,
                    locked: level < chapter.endLevel,
                  ),
                  title: Text(
                    chapter.titleFa,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'سطح ${Fmt.n(chapter.startLevel)} تا ${Fmt.n(chapter.endLevel)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: Icon(
                    selected == chapter.number
                        ? Icons.check_circle_rounded
                        : Icons.chevron_left_rounded,
                    color: gardenEmerald,
                  ),
                  onTap: () {
                    setState(() => _chapterNumber = chapter.number);
                    Navigator.pop(sheetContext);
                    _scroll.animateTo(
                      0,
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showReward(BuildContext context, int level) {
    final state = AppScope.of(context);
    _gardenSheet(
      context,
      builder: (sheetContext) => _RewardDetail(
        state: state,
        reward: GrowthJourney.rewardForLevel(level),
      ),
    );
  }

  void _showCollection(BuildContext context) {
    final state = AppScope.of(context);
    _gardenSheet(
      context,
      builder: (sheetContext) => _GrowthCollection(
        state: state,
        onReward: (reward) {
          Navigator.pop(sheetContext);
          _showReward(context, reward.level);
        },
      ),
    );
  }

  void _showXpGuide(BuildContext context) => _gardenSheet(
    context,
    builder: (sheetContext) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(
          child: Icon(Icons.eco_rounded, size: 48, color: gardenEmerald),
        ),
        const Text(
          'هر عادت خوب، یک قدم رو به جلو',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        const Text(
          'XP از فعالیت‌های واقعی برنامه به دست می‌آید. ثبت دوباره یک فعالیت، امتیاز تکراری نمی‌دهد. فست طولانی‌تر یا خوردن کمتر امتیاز بیشتری ندارد.',
          style: TextStyle(fontSize: 13, height: 1.9),
        ),
        const SizedBox(height: 12),
        for (final rule in xpRules.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                const Icon(Icons.spa_outlined, color: gardenEmerald, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    rule.kindFa,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '+${Fmt.n(rule.xp)} XP',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: gardenEmerald,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        GardenActionButton(
          label: 'دیدن مأموریت‌های من',
          icon: Icons.task_alt_rounded,
          onPressed: () {
            Navigator.pop(sheetContext);
            pushScoped(context, const MissionsScreen());
          },
        ),
      ],
    ),
  );
}

class _EquippedGardenShelf extends StatelessWidget {
  const _EquippedGardenShelf({required this.growth});
  final GrowthData growth;

  @override
  Widget build(BuildContext context) {
    final selected = [
      for (final kind in [
        GrowthRewardKind.title,
        GrowthRewardKind.badge,
        GrowthRewardKind.chest,
        GrowthRewardKind.sticker,
      ])
        if (growth.equippedRewardId(kind) != null)
          GrowthJourney.rewardById(growth.equippedRewardId(kind)!)!,
    ];
    if (selected.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: GardenParchment(
        forceLight: true,
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            const Text(
              'یادگاری‌های همراه من',
              style: TextStyle(fontSize: 10, color: Color(0xFF677565)),
            ),
            const SizedBox(height: 5),
            Wrap(
              alignment: WrapAlignment.center,
              runSpacing: 6,
              spacing: 9,
              children: [
                for (final reward in selected)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _RewardArtwork(reward: reward, size: 27),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          reward.titleFa,
                          key: ValueKey('growth-active-${reward.kind.name}'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ChapterSelector extends StatelessWidget {
  const _ChapterSelector({
    required this.chapter,
    this.onPrevious,
    this.onNext,
    required this.onSelect,
  });
  final GrowthChapter chapter;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onSelect;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: gardenGold, width: 1.5),
      gradient: const LinearGradient(
        colors: [Color(0xFF255C55), Color(0xFF123E38)],
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x44103C31),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Row(
      children: [
        IconButton(
          key: const ValueKey('growth-previous-chapter'),
          tooltip: 'جزیره قبلی',
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_right_rounded),
          color: gardenCream,
          disabledColor: const Color(0xFF648278),
        ),
        Expanded(
          child: InkWell(
            key: const ValueKey('growth-chapter-selector'),
            borderRadius: BorderRadius.circular(16),
            onTap: onSelect,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Column(
                children: [
                  Text(
                    'جزیره ${Fmt.n(chapter.number)} از ${Fmt.n(11)}',
                    style: const TextStyle(
                      color: Color(0xFFE4D5AD),
                      fontSize: 10,
                    ),
                  ),
                  Text(
                    chapter.titleFa,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: gardenCream,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    chapter.subtitleFa,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFE1DDC3),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          key: const ValueKey('growth-next-chapter'),
          tooltip: 'جزیره بعدی',
          onPressed: onNext,
          icon: const Icon(Icons.chevron_left_rounded),
          color: gardenCream,
          disabledColor: const Color(0xFF648278),
        ),
      ],
    ),
  );
}

class _MiniAction extends StatelessWidget {
  const _MiniAction(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: onTap,
    style: TextButton.styleFrom(
      foregroundColor: gardenInk,
      backgroundColor: gardenCream.withValues(alpha: .8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      minimumSize: const Size(48, 48),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFCEBA8E)),
      ),
    ),
    icon: Icon(icon, size: 17),
    label: Text(
      label,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
    ),
  );
}

/// Ten native interactive medallions on one illustrated floating garden.
/// Locked chapters can be explored; their rewards remain level-gated.
class SkyGardenMap extends StatelessWidget {
  const SkyGardenMap({
    super.key,
    required this.chapter,
    required this.highestLevel,
    required this.onLevelTap,
    this.decoration,
  });
  final GrowthChapter chapter;
  final int highestLevel;
  final ValueChanged<int> onLevelTap;
  final String? decoration;

  static const positions = [.27, .63, .77, .43, .24, .70, .46, .23, .60, .73];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final height = math.max(970.0, width * 2.48);
      final centers = [
        for (var i = 0; i < 10; i++)
          Offset(width * positions[i], 59 + i * (height - 180) / 9),
      ];
      final moon = chapter.biome == 'moon';
      final life = chapter.number == 11;
      final asset = life
          ? 'growth_world_life'
          : moon
          ? 'growth_world_moon'
          : 'growth_world_day';
      final mapTint = Color(chapter.colorHex);
      return SizedBox(
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Image.asset(
                Assets.img(asset),
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                excludeFromSemantics: true,
                errorBuilder: (_, __, ___) => DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: moon
                          ? const [
                              Color(0xFF172E51),
                              Color(0xFF7892B2),
                              Color(0xFFD0DBDC),
                            ]
                          : const [
                              Color(0xFFB0D1E4),
                              Color(0xFFFFE7AF),
                              Color(0xFFC7E0D9),
                            ],
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, .06, .87, 1],
                    colors: [
                      const Color(0xFFD5E2E3),
                      Colors.transparent,
                      Colors.transparent,
                      const Color(0xFFD5E2E3).withValues(alpha: .96),
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _GardenPathPainter(
                    centers,
                    chapter.startLevel,
                    highestLevel,
                    decoration != null,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 10,
              bottom: 22,
              child: IgnorePointer(
                child: Container(
                  constraints: BoxConstraints(maxWidth: width * .43),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: gardenCream.withValues(alpha: .88),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: gardenGold),
                  ),
                  child: Text(
                    'هر گام کوچک، یک باغ روشن‌تر',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      color: gardenInk,
                      height: 1.7,
                    ),
                  ),
                ),
              ),
            ),
            for (var i = 0; i < 10; i++)
              Positioned(
                left: centers[i].dx - 63,
                top: centers[i].dy - 38,
                width: 126,
                child: _LevelMedallion(
                  level: chapter.startLevel + i,
                  locked: chapter.startLevel + i > highestLevel,
                  current: chapter.startLevel + i == highestLevel,
                  tint: mapTint,
                  onTap: () => onLevelTap(chapter.startLevel + i),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _LevelMedallion extends StatelessWidget {
  const _LevelMedallion({
    required this.level,
    required this.locked,
    required this.current,
    required this.tint,
    required this.onTap,
  });
  final int level;
  final bool locked;
  final bool current;
  final Color tint;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final reward = GrowthJourney.rewardForLevel(level);
    final major = reward.isMajor;
    return Semantics(
      button: true,
      label:
          'سطح ${Fmt.n(level)}، ${reward.titleFa}، ${locked
              ? 'قفل؛ رسیدن به این سطح لازم است'
              : current
              ? 'سطح کنونی؛ باز شده'
              : 'باز شده'}',
      child: ExcludeSemantics(
        child: InkWell(
          key: ValueKey('growth-level-$level'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(70),
          child: SizedBox(
            height: major ? 125 : 112,
            child: Stack(
              alignment: Alignment.topCenter,
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  top: 58,
                  width: 125,
                  height: 50,
                  child: LevelIslandArtwork(locked: locked),
                ),
                if (major)
                  Positioned(
                    top: -13,
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: gardenGold,
                      size: 29,
                    ),
                  ),
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      center: const Alignment(-.25, -.35),
                      colors: locked
                          ? const [Color(0xFFB4AC97), Color(0xFF706A5B)]
                          : current
                          ? const [Color(0xFF4FDDDC), Color(0xFF008D9A)]
                          : [tint, const Color(0xFF114C39)],
                    ),
                    border: Border.all(
                      color: current
                          ? const Color(0xFFE5FFFF)
                          : const Color(0xFFE9CB7D),
                      width: current ? 3 : 3.5,
                    ),
                    boxShadow: [
                      if (current)
                        const BoxShadow(
                          color: Color(0xDD64FFFF),
                          blurRadius: 24,
                          spreadRadius: 5,
                        ),
                      const BoxShadow(
                        color: Color(0x66162B28),
                        blurRadius: 7,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Container(
                    margin: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: gardenCream.withValues(alpha: .5),
                      ),
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            Fmt.n(level),
                            style: const TextStyle(
                              color: gardenCream,
                              fontSize: 29,
                              fontWeight: FontWeight.w700,
                              shadows: [
                                Shadow(
                                  color: Color(0xFF154137),
                                  blurRadius: 2,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 63,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: locked
                          ? const Color(0xFF685F4D)
                          : current
                          ? const Color(0xFF008C90)
                          : gardenEmerald,
                      border: Border.all(color: gardenCream, width: 2),
                    ),
                    child: Icon(
                      locked
                          ? Icons.lock_rounded
                          : current
                          ? Icons.eco_rounded
                          : Icons.check_rounded,
                      size: 16,
                      color: gardenCream,
                    ),
                  ),
                ),
                if (reward.isChest)
                  Positioned(
                    top: 13,
                    left: 0,
                    child: _ChestArtwork(size: 38, locked: locked),
                  ),
                if (major)
                  Positioned(
                    top: 76,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 126),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: gardenCream,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: gardenGold),
                      ),
                      child: Text(
                        'آواتار تازه',
                        style: const TextStyle(
                          color: gardenInk,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GardenPathPainter extends CustomPainter {
  _GardenPathPainter(this.centers, this.firstLevel, this.level, this.decorated);
  final List<Offset> centers;
  final int firstLevel;
  final int level;
  final bool decorated;
  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < centers.length - 1; i++) {
      final a = centers[i];
      final b = centers[i + 1];
      final open = firstLevel + i < level;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..cubicTo(a.dx, a.dy + 48, b.dx, b.dy - 48, b.dx, b.dy);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = open ? 12 : 8
          ..color = open ? const Color(0x55FFDE67) : const Color(0x55463D2E)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = open ? const Color(0xFFDBA837) : const Color(0xFFABA58C),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round
          ..color = open ? const Color(0xFFFFECA1) : const Color(0xFFDFD2AF),
      );
      final metric = path.computeMetrics().first;
      for (var j = 1; j < 7; j++) {
        final tangent = metric.getTangentForOffset(metric.length * j / 7)!;
        canvas.save();
        canvas.translate(tangent.position.dx, tangent.position.dy);
        canvas.rotate(tangent.angle);
        final side = j.isEven ? 1.0 : -1.0;
        final leaf = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(2, -12 * side, 13, -8 * side)
          ..quadraticBezierTo(9, 0, 0, 0);
        canvas.drawPath(
          leaf,
          Paint()
            ..color = open ? const Color(0xFFD8A940) : const Color(0xFF83917A),
        );
        if (decorated) {
          canvas.drawCircle(
            Offset(8, 9 * side),
            2.5,
            Paint()..color = const Color(0xFFFFD98A),
          );
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_GardenPathPainter old) =>
      old.firstLevel != firstLevel ||
      old.level != level ||
      old.decorated != decorated ||
      old.centers.first != centers.first ||
      old.centers.last != centers.last;
}

class _RewardDetail extends StatelessWidget {
  const _RewardDetail({required this.state, required this.reward});
  final AppState state;
  final GrowthReward reward;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: state,
    builder: (context, _) {
      final growth = state.growth;
      final unlocked = growth.isRewardUnlocked(reward.id);
      final selected =
          growth.equippedRewardId(reward.kind) == reward.id ||
          reward.avatarId != null && growth.activeAvatarId == reward.avatarId;
      final remaining = math.max(
        0,
        GrowthJourney.xpThreshold(reward.level) - state.xp,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: _RewardArtwork(reward: reward, size: 112, locked: !unlocked),
          ),
          const SizedBox(height: 10),
          Text(
            reward.titleFa,
            key: const ValueKey('growth-reward-title'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            '${reward.kind.labelFa} · سطح ${Fmt.n(reward.level)}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Color(0xFF687462)),
          ),
          const SizedBox(height: 14),
          Text(
            reward.detailFa,
            style: const TextStyle(fontSize: 14, height: 1.8),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: unlocked
                  ? const Color(0xFFE3EDDC)
                  : const Color(0xFFF0E4CB),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                Icon(
                  unlocked
                      ? Icons.check_circle_rounded
                      : Icons.lock_outline_rounded,
                  color: unlocked ? gardenEmerald : const Color(0xFF8E7857),
                  size: 25,
                ),
                const SizedBox(height: 6),
                Text(
                  unlocked
                      ? 'این یادگاری برای همیشه باز شده'
                      : 'با رسیدن به سطح ${Fmt.n(reward.level)} باز می‌شود',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                if (!unlocked) ...[
                  const SizedBox(height: 5),
                  Text(
                    '${Fmt.n(remaining)} XP دیگر · مجموع لازم ${Fmt.n(GrowthJourney.xpThreshold(reward.level))} XP',
                    textAlign: TextAlign.center,
                    key: const ValueKey('growth-unlock-requirement'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          GardenActionButton(
            key: const ValueKey('growth-equip-reward'),
            label: selected
                ? 'اکنون فعال است'
                : !unlocked
                ? 'این جایزه هنوز قفل است'
                : reward.avatarId != null
                ? 'انتخاب این آواتار'
                : 'فعال کردن این یادگاری',
            icon: selected
                ? Icons.check_circle_rounded
                : unlocked
                ? Icons.auto_awesome_rounded
                : Icons.lock_rounded,
            onPressed: !unlocked || selected
                ? null
                : () async {
                    try {
                      await state.equipGrowthReward(reward.id);
                      if (context.mounted) Navigator.pop(context);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'ذخیره انتخاب ممکن نشد؛ دوباره تلاش کن.',
                            ),
                          ),
                        );
                      }
                    }
                  },
          ),
        ],
      );
    },
  );
}

class _GrowthCollection extends StatefulWidget {
  const _GrowthCollection({required this.state, required this.onReward});
  final AppState state;
  final ValueChanged<GrowthReward> onReward;
  @override
  State<_GrowthCollection> createState() => _GrowthCollectionState();
}

class _GrowthCollectionState extends State<_GrowthCollection> {
  GrowthRewardKind? _kind;
  bool _onlyUnlocked = false;
  @override
  Widget build(BuildContext context) {
    final growth = widget.state.growth;
    final rewards = GrowthJourney.rewards
        .where(
          (r) =>
              (_kind == null || r.kind == _kind) &&
              (!_onlyUnlocked || growth.isRewardUnlocked(r.id)),
        )
        .toList();
    final count = GrowthJourney.rewards
        .where((r) => growth.isRewardUnlocked(r.id))
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'گنجینه باغ من',
          style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700),
          textAlign: TextAlign.center,
        ),
        Text(
          '${Fmt.n(count)} یادگاری از ${Fmt.n(110)} جایزه باز شده',
          style: const TextStyle(fontSize: 12),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 5,
          runSpacing: 3,
          alignment: WrapAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('همه'),
              selected: _kind == null,
              onSelected: (_) => setState(() => _kind = null),
            ),
            for (final kind in GrowthRewardKind.values)
              ChoiceChip(
                label: Text(kind.labelFa),
                selected: _kind == kind,
                onSelected: (_) => setState(() => _kind = kind),
              ),
          ],
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'فقط جایزه‌های بازشده',
            style: TextStyle(fontSize: 13),
          ),
          value: _onlyUnlocked,
          onChanged: (value) => setState(() => _onlyUnlocked = value),
        ),
        if (rewards.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'در این بخش هنوز جایزه‌ای باز نشده؛ مسیر رشدت ادامه دارد.',
              textAlign: TextAlign.center,
            ),
          ),
        for (final reward in rewards)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                color: const Color(0xFFFCF7E9),
                border: Border.all(color: const Color(0xFFE5D5B0)),
              ),
              child: ListTile(
                key: ValueKey('growth-collection-${reward.level}'),
                leading: _RewardArtwork(
                  reward: reward,
                  size: 48,
                  locked: !growth.isRewardUnlocked(reward.id),
                ),
                title: Text(
                  reward.titleFa,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  'سطح ${Fmt.n(reward.level)} · ${reward.kind.labelFa}',
                  style: const TextStyle(fontSize: 11),
                ),
                trailing: Icon(
                  growth.equippedRewardId(reward.kind) == reward.id
                      ? Icons.check_circle_rounded
                      : growth.isRewardUnlocked(reward.id)
                      ? Icons.chevron_left_rounded
                      : Icons.lock_outline_rounded,
                  color: gardenEmerald,
                  size: 20,
                ),
                onTap: () => widget.onReward(reward),
              ),
            ),
          ),
      ],
    );
  }
}

class _RewardArtwork extends StatelessWidget {
  const _RewardArtwork({
    required this.reward,
    required this.size,
    this.locked = false,
  });
  final GrowthReward reward;
  final double size;
  final bool locked;
  @override
  Widget build(BuildContext context) {
    if (reward.avatarId != null) {
      return GameAvatar(avatarId: reward.avatarId!, size: size, locked: locked);
    }
    if (reward.isChest) return _ChestArtwork(size: size, locked: locked);
    final icon = switch (reward.kind) {
      GrowthRewardKind.title => Icons.workspace_premium_rounded,
      GrowthRewardKind.frame => Icons.filter_vintage_rounded,
      GrowthRewardKind.trail => Icons.auto_awesome_rounded,
      GrowthRewardKind.sticker => Icons.local_florist_rounded,
      GrowthRewardKind.crown => Icons.castle_rounded,
      _ => Icons.emoji_events_rounded,
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: locked
              ? const [Color(0xFFE5DED0), Color(0xFFB3AC9D)]
              : const [Color(0xFFFFEEBA), Color(0xFFE4BA64)],
        ),
        border: Border.all(color: gardenGold, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22856122),
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Icon(
        icon,
        size: size * .51,
        color: locked ? const Color(0xFF827B6E) : const Color(0xFF6F5826),
      ),
    );
  }
}

class _ChestArtwork extends StatelessWidget {
  const _ChestArtwork({required this.size, this.locked = false});
  final double size;
  final bool locked;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Image.asset(
      Assets.img('reward_chest'),
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, __, ___) => Icon(
        Icons.inventory_2_rounded,
        size: size * .8,
        color: locked ? const Color(0xFFA1967D) : gardenGold,
      ),
    ),
  );
}

void _gardenSheet(BuildContext context, {required WidgetBuilder builder}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: gardenCream,
    showDragHandle: true,
    barrierColor: const Color(0x99132F2C),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      side: BorderSide(color: gardenGold, width: 1.3),
    ),
    constraints: const BoxConstraints(maxWidth: 600),
    builder: (sheetContext) => Theme(
      data: Theme.of(sheetContext).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: gardenEmerald,
          brightness: Brightness.light,
        ),
        textTheme: Theme.of(
          sheetContext,
        ).textTheme.apply(bodyColor: gardenInk, displayColor: gardenInk),
      ),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: gardenInk),
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * .84,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                2,
                20,
                MediaQuery.paddingOf(sheetContext).bottom + 24,
              ),
              child: builder(sheetContext),
            ),
          ),
        ),
      ),
    ),
  );
}
