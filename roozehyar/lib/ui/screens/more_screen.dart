/// «بیشتر» — a searchable, offline collection of personal tools.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/persian/fa.dart';
import '../../core/ui/theme.dart';
import '../motion.dart';
import '../widgets/common.dart';
import 'custom_food_screen.dart';
import 'diary_screen.dart';
import 'learning_screen.dart';
import 'library_screen.dart';
import 'missions_screen.dart';
import 'profile_screen.dart';
import 'growth_journey_screen.dart';
import 'plan_screen.dart';
import 'ramadan_screen.dart';
import 'recipes_screen.dart';
import 'settings_screen.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});
  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  final _search = TextEditingController();
  String _query = '';

  void _setQuery(String value) => setState(() => _query = Fa.normalize(value));

  void _clearSearch() {
    _search.clear();
    _setQuery('');
  }

  void _useSuggestion(String value) {
    _search.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    _setQuery(value);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final groups = [
      _MenuGroup(
        title: 'دسترسی سریع',
        subtitle: 'برای هفته‌ات برنامه بریز، پیشرفتت را ببین',
        accent: colors.primary,
        entries: [
          const _MenuEntry(
            asset: 'grocery_basket',
            icon: Icons.shopping_basket_outlined,
            title: 'برنامه هفته و لیست خرید',
            subtitle: 'وعده‌های هفته را از قبل بچین',
            detail: 'یک هفته، خیال آسوده‌تر',
            keywords: 'برنامه ریزی خرید مواد غذایی وعده',
            page: PlanScreen(),
          ),
          _MenuEntry(
            asset: 'missions_garden_steps',
            icon: Icons.local_florist_outlined,
            title: 'ماموریت‌ها و جوایز',
            subtitle: 'باغ تو در مرحله ${Fmt.n(state.gardenStage + 1)}',
            detail: 'قدم‌های کوچک، باغ بزرگ‌تر',
            keywords: 'باغ امتیاز پیشرفت پاداش',
            page: const MissionsScreen(),
          ),
          const _MenuEntry(
            asset: 'growth_avatar_atlas',
            icon: Icons.account_circle_outlined,
            title: 'پروفایل من',
            subtitle: 'آمار، تقویم فعالیت و همراه باغت',
            detail: 'مسیر تو در یک نگاه',
            keywords: 'پروفایل مشخصات آواتار وزن آمار تاریخچه تقویم',
            page: ProfileScreen(),
          ),
          _MenuEntry(
            asset: 'growth_world_day',
            icon: Icons.explore_outlined,
            title: 'باغ‌های آسمانی',
            subtitle: 'سطح ${Fmt.n(state.journeyProgress.level)} از ${Fmt.n(110)}',
            detail: '۱۱ باغ و جایزه‌های تازه',
            keywords: 'باغ سطح لول تجربه امتیاز جایزه مهارت مسیر پیشرفت',
            page: const GrowthJourneyScreen(),
          ),
        ],
      ),
      _MenuGroup(
        title: 'غذا و وعده‌ها',
        subtitle: 'از آشپزخانه تو تا دفترچه روزانه',
        accent: colors.primary,
        entries: const [
          _MenuEntry(
            asset: 'saffron_rice_stew_platter',
            icon: Icons.menu_book_outlined,
            title: 'دفترچه غذایی',
            subtitle: 'مرور وعده‌ها و کالری روزهای قبل',
            keywords: 'تاریخچه ثبت غذا کالری روزانه',
            page: DiaryScreen(),
          ),
          _MenuEntry(
            asset: 'custom_recipe_persian_pot',
            icon: Icons.soup_kitchen_outlined,
            title: 'دستور غذای من',
            subtitle: 'غذاهای خانگی با محاسبه هر پرس',
            keywords: 'آشپزی رسپی دستور پخت',
            page: RecipesScreen(),
          ),
          _MenuEntry(
            asset: 'custom_recipe_persian_pot',
            icon: Icons.restaurant_outlined,
            title: 'غذاهای من',
            subtitle: 'غذاهای سفارشی و محصولات بارکدی',
            keywords: 'بارکد محصول غذا شخصی',
            page: UserFoodsScreen(),
          ),
        ],
      ),
      _MenuGroup(
        title: 'فست و یادگیری',
        subtitle: 'چیزهای تازه یاد بگیر، همراه خودت باش',
        accent: colors.secondary,
        entries: [
          _MenuEntry(
            asset: 'ramadan_moon_lantern',
            icon: Icons.nights_stay_outlined,
            title: 'حالت رمضان',
            subtitle: 'اوقات محلی اذان و افطار، آفلاین',
            status: state.data.profile.ramadanActive ? 'فعال' : null,
            keywords: 'روزه ماه رمضان سحر افطار اذان فست',
            page: const RamadanScreen(),
          ),
          const _MenuEntry(
            asset: 'persian_learning_library_v1',
            icon: Icons.local_library_outlined,
            title: 'کتابخانه سلامت',
            subtitle: 'مطالب کوتاه تغذیه، ورزش و زندگی سالم',
            detail: 'یک صفحه مطالعه، یک ماموریت روزانه',
            keywords:
                'کتاب مقاله مطالعه تغذیه رژیم کتو فستینگ عضله ورزش بیماری سلامت',
            page: LibraryScreen(),
          ),
          const _MenuEntry(
            asset: 'learning_open_book_keto',
            icon: Icons.auto_stories_outlined,
            title: 'یادگیری',
            subtitle: 'درس‌های کوتاه درباره فست و کیتو',
            keywords: 'آموزش کتو کیتو دانش درس',
            page: LearningScreen(),
          ),
        ],
      ),
      _MenuGroup(
        title: 'تنظیمات شخصی',
        accent: colors.tertiary,
        entries: [
          _MenuEntry(
            asset: 'settings_gear_sun',
            icon: Icons.tune_rounded,
            title: 'تنظیمات',
            subtitle: 'هدف‌ها، واحدها و پوسته برنامه',
            status: state.data.darkMode ? 'پوسته شب' : 'پوسته روز',
            keywords: 'حالت تاریک روشن ظاهر وزن هدف زبان واحد اعلان',
            page: const SettingsScreen(),
          ),
        ],
      ),
    ];
    final visibleGroups = <_MenuGroup>[];
    for (final group in groups) {
      final entries = group.matches(_query);
      if (entries.isNotEmpty) visibleGroups.add(group.withEntries(entries));
    }
    final resultCount = visibleGroups.fold<int>(
      0,
      (n, g) => n + g.entries.length,
    );
    final searching = _query.isNotEmpty;

    return Scaffold(
      appBar: const PersianAppBar(
        title: 'بیشتر',
        subtitle: 'فضای شخصی، ابزارها و تنظیمات',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_features',
        child: SafeArea(
          top: false,
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                key: const ValueKey('menu-list'),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                children: [
                  FadeSlideIn(
                    child: _HubHeader(
                      toolCount: groups.fold<int>(
                        0,
                        (n, g) => n + g.entries.length,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    key: const ValueKey('menu-search'),
                    controller: _search,
                    onChanged: _setQuery,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    decoration: InputDecoration(
                      hintText: 'چه ابزاری لازم داری؟',
                      labelText: 'جست‌وجوی ابزارها',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              key: const ValueKey('menu-search-clear'),
                              tooltip: 'پاک کردن جست‌وجو',
                              onPressed: _clearSearch,
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: Motion.reduced(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    child: searching
                        ? Align(
                            key: const ValueKey('menu-result-count'),
                            alignment: AlignmentDirectional.centerStart,
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                '${Fmt.n(resultCount)} ابزار پیدا شد',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.secondaryText(context),
                                ),
                              ),
                            ),
                          )
                        : Align(
                            key: const ValueKey('menu-suggestions'),
                            alignment: AlignmentDirectional.centerStart,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                for (final suggestion in const [
                                  'غذا',
                                  'فست',
                                  'خرید',
                                ])
                                  ActionChip(
                                    visualDensity: VisualDensity.compact,
                                    avatar: Icon(
                                      suggestion == 'غذا'
                                          ? Icons.restaurant_outlined
                                          : suggestion == 'فست'
                                          ? Icons.hourglass_bottom_rounded
                                          : Icons.shopping_bag_outlined,
                                      size: 15,
                                    ),
                                    label: Text(suggestion),
                                    onPressed: () => _useSuggestion(suggestion),
                                  ),
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: 18),
                  if (resultCount == 0)
                    _SearchEmpty(onClear: _clearSearch)
                  else
                    for (var i = 0; i < visibleGroups.length; i++) ...[
                      if (i > 0) const SizedBox(height: 22),
                      if (!searching && i == 0)
                        _FeaturedGroup(group: visibleGroups[i])
                      else
                        _MenuSection(
                          title: visibleGroups[i].title,
                          subtitle: visibleGroups[i].subtitle,
                          accent: visibleGroups[i].accent,
                          entries: visibleGroups[i].entries,
                        ),
                    ],
                  const SizedBox(height: 22),
                  const _OfflineNote(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuEntry {
  const _MenuEntry({
    required this.asset,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.page,
    this.status,
    this.detail,
    this.keywords = '',
  });

  final String asset;
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget page;
  final String? status;
  final String? detail;
  final String keywords;
}

class _MenuGroup {
  const _MenuGroup({
    required this.title,
    required this.accent,
    required this.entries,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Color accent;
  final List<_MenuEntry> entries;

  List<_MenuEntry> matches(String query) {
    if (query.isEmpty) return entries;
    final words = query.split(' ');
    return entries.where((entry) {
      final text = Fa.normalize(
        '${entry.title} ${entry.subtitle} ${entry.keywords}',
      );
      return words.every(text.contains);
    }).toList();
  }

  _MenuGroup withEntries(List<_MenuEntry> filtered) => _MenuGroup(
    title: title,
    subtitle: subtitle,
    accent: accent,
    entries: filtered,
  );
}

class _HubHeader extends StatelessWidget {
  const _HubHeader({required this.toolCount});
  final int toolCount;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 19;
    final artwork = AppImage(
      'settings_gear_sun',
      height: largeText ? 150 : 126,
      width: largeText ? double.infinity : 126,
      cacheWidth: 420,
    );
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'برای ریتم زندگی تو',
          style: TextStyle(fontSize: 11, color: colors.primary),
        ),
        const SizedBox(height: 7),
        const Text(
          'فضای شخصی تو',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'همه ابزارهای فستینو، کنار هم',
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.secondaryText(context),
            height: 1.7,
          ),
        ),
      ],
    );
    return SoftCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (largeText) ...[
            artwork,
            const SizedBox(height: 12),
            words,
          ] else
            Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: 8),
                artwork,
              ],
            ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              Text(
                '${Fmt.n(toolCount)} ابزار همراه',
                style: TextStyle(
                  fontSize: 11,
                  color: AppTheme.secondaryText(context),
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => pushScoped(context, const SettingsScreen()),
                icon: const Icon(Icons.tune_rounded, size: 17),
                label: const Text('تنظیم فضای شخصی'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.count,
    required this.accent,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final int count;
  final Color accent;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Container(
            width: 3,
            height: 18,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _DetailBadge(label: Fmt.n(count), accent: accent),
        ],
      ),
      if (subtitle != null) ...[
        const SizedBox(height: 4),
        Text(
          subtitle!,
          style: TextStyle(
            fontSize: 11,
            height: 1.6,
            color: AppTheme.secondaryText(context),
          ),
        ),
      ],
    ],
  );
}

class _FeaturedGroup extends StatelessWidget {
  const _FeaturedGroup({required this.group});
  final _MenuGroup group;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _SectionHeading(
        title: group.title,
        subtitle: group.subtitle,
        count: group.entries.length,
        accent: group.accent,
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) {
          final largeText = MediaQuery.textScalerOf(context).scale(14) > 19;
          final cards = [
            _FeaturedMenuCard(entry: group.entries[0], accent: group.accent),
            _FeaturedMenuCard(
              entry: group.entries[1],
              accent: Theme.of(context).colorScheme.tertiary,
            ),
          ];
          if (constraints.maxWidth < 350 || largeText) {
            return Column(
              children: [cards[0], const SizedBox(height: 10), cards[1]],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 10),
                Expanded(child: cards[1]),
              ],
            ),
          );
        },
      ),
    ],
  );
}

class _FeaturedMenuCard extends StatelessWidget {
  const _FeaturedMenuCard({required this.entry, required this.accent});

  final _MenuEntry entry;
  final Color accent;

  @override
  Widget build(BuildContext context) => SoftCard(
    padding: const EdgeInsets.all(15),
    onTap: () => pushScoped(context, entry.page),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            Center(
              child: _MenuArtwork(entry: entry, accent: accent, size: 106),
            ),
            Align(
              alignment: AlignmentDirectional.topEnd,
              child: Icon(Icons.chevron_right_rounded, size: 20, color: accent),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          entry.title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          entry.subtitle,
          style: TextStyle(
            fontSize: 11,
            height: 1.7,
            color: AppTheme.secondaryText(context),
          ),
        ),
        const SizedBox(height: 10),
        Divider(height: 1, color: accent.withValues(alpha: 0.16)),
        const SizedBox(height: 9),
        Text(
          entry.detail!,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w500,
            height: 1.6,
            color: accent,
          ),
        ),
      ],
    ),
  );
}

class _MenuSection extends StatelessWidget {
  const _MenuSection({
    required this.title,
    required this.accent,
    required this.entries,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Color accent;
  final List<_MenuEntry> entries;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _SectionHeading(
        title: title,
        subtitle: subtitle,
        count: entries.length,
        accent: accent,
      ),
      const SizedBox(height: 10),
      SoftCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < entries.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  indent: 16,
                  endIndent: 16,
                  color: AppTheme.subtleBorder(context),
                ),
              _MenuRow(entry: entries[i], accent: accent),
            ],
          ],
        ),
      ),
    ],
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.entry, required this.accent});

  final _MenuEntry entry;
  final Color accent;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(24),
    onTap: () => pushScoped(context, entry.page),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          _MenuArtwork(entry: entry, accent: accent),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      entry.title,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (entry.status != null)
                      _DetailBadge(label: entry.status!, accent: accent),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  entry.subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.7,
                    color: AppTheme.secondaryText(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Icon(
            Icons.chevron_right_rounded,
            color: AppTheme.secondaryText(context),
            size: 20,
          ),
        ],
      ),
    ),
  );
}

class _DetailBadge extends StatelessWidget {
  const _DetailBadge({required this.label, required this.accent});
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: accent.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: accent,
      ),
    ),
  );
}

class _SearchEmpty extends StatelessWidget {
  const _SearchEmpty({required this.onClear});
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => SoftCard(
    key: const ValueKey('menu-search-empty'),
    child: Column(
      children: [
        Icon(
          Icons.search_off_rounded,
          size: 32,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(height: 12),
        const Text(
          'ابزاری با این نام پیدا نشد',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'کوتاه‌تر بنویس؛ مثلاً «غذا»، «خرید» یا «کیتو».',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            height: 1.8,
            color: AppTheme.secondaryText(context),
          ),
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: onClear,
          icon: const Icon(Icons.apps_rounded, size: 18),
          label: const Text('نمایش همه ابزارها'),
        ),
      ],
    ),
  );
}

class _MenuArtwork extends StatelessWidget {
  const _MenuArtwork({
    required this.entry,
    required this.accent,
    this.size = 64,
  });

  final _MenuEntry entry;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: accent.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: accent.withValues(alpha: 0.08)),
    ),
    child: AppImage(
      entry.asset,
      height: size - 8,
      width: size - 8,
      cacheWidth: (size * 3).round(),
      fallback: Icon(entry.icon, color: accent, size: size * 0.52),
    ),
  );
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.offline_bolt_outlined,
          color: Theme.of(context).colorScheme.primary,
          size: 22,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'همیشه همراهت، حتی آفلاین\nبدون نیاز به حساب کاربری یا اینترنت',
            style: TextStyle(
              fontSize: 11,
              height: 1.8,
              color: AppTheme.secondaryText(context),
            ),
          ),
        ),
      ],
    ),
  );
}
