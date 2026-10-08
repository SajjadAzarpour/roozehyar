/// A searchable, offline bookshelf. Reading history is keyed by article ID.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/persian/fa.dart';
import '../../core/ui/theme.dart';
import '../../domain/library/library_catalog.dart';
import '../motion.dart';
import '../widgets/common.dart';
import 'library_article_screen.dart';

enum _ReadingFilter { all, unread, read }

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.catalog, this.catalogLoader});

  final LibraryCatalog? catalog;
  final Future<LibraryCatalog> Function()? catalogLoader;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  late Future<LibraryCatalog> _catalog;
  String _query = '';
  String? _category;
  _ReadingFilter _filter = _ReadingFilter.all;
  Timer? _dayTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleDayRefresh();
    _load();
  }

  void _scheduleDayRefresh() {
    _dayTimer?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _dayTimer = Timer(tomorrow.difference(now), () {
      if (!mounted) return;
      AppScope.maybeOf(context)?.refreshClock();
      _scheduleDayRefresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    AppScope.maybeOf(context)?.refreshClock();
    _scheduleDayRefresh();
  }

  void _load() {
    _catalog = widget.catalog == null
        ? (widget.catalogLoader ?? LibraryCatalog.load)()
        : Future.value(widget.catalog!);
  }

  void _resetFilters() {
    Motion.selection();
    _search.clear();
    setState(() {
      _query = '';
      _category = null;
      _filter = _ReadingFilter.all;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dayTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      key: const ValueKey('library-screen'),
      appBar: const PersianAppBar(
        title: 'کتابخانه سلامت',
        subtitle: 'چند دقیقه برای آگاهی و حال بهتر',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_learning',
        child: FutureBuilder<LibraryCatalog>(
          future: _catalog,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _LibraryMessage(
                key: const ValueKey('library-load-error'),
                icon: Icons.menu_book_outlined,
                title: 'کتابخانه هنوز باز نشده',
                message: 'بارگذاری مطالب کامل نشد. دوباره امتحان کن.',
                action: 'تلاش دوباره',
                onAction: () => setState(_load),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final catalog = snapshot.data!;
            final categories = {
              for (final category in catalog.categories) category.id: category,
            };
            final articles = catalog.articles.where((article) {
              if (_category != null && article.category != _category) {
                return false;
              }
              final read = state.hasReadLibraryArticle(article.id);
              if (_filter == _ReadingFilter.read && !read) return false;
              if (_filter == _ReadingFilter.unread && read) return false;
              if (_query.isEmpty) return true;
              final text = Fa.normalize(
                '${article.title} ${article.summary} ${article.body} '
                '${article.takeaway} ${categories[article.category]?.titleFa ?? ''}',
              );
              return _query.split(' ').every(text.contains);
            }).toList();
            final readCount = catalog.articles
                .where((article) => state.hasReadLibraryArticle(article.id))
                .length;
            return CustomScrollView(
              key: const ValueKey('library-list'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FadeSlideIn(
                          dy: 10,
                          child: _LibraryHero(
                            total: catalog.articles.length,
                            read: readCount,
                            todayDone: state.hasLibraryReadingToday,
                          ),
                        ),
                        const SizedBox(height: 18),
                        TextField(
                          key: const ValueKey('library-search'),
                          controller: _search,
                          onChanged: (value) =>
                              setState(() => _query = Fa.normalize(value)),
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => FocusScope.of(context).unfocus(),
                          decoration: InputDecoration(
                            labelText: 'دنبال چه موضوعی هستی؟',
                            hintText: 'مثلاً فیبر، خواب یا عضله…',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _search.text.isEmpty
                                ? null
                                : IconButton(
                                    key: const ValueKey('library-search-clear'),
                                    tooltip: 'پاک کردن جست‌وجو',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () {
                                      _search.clear();
                                      setState(() => _query = '');
                                    },
                                  ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'موضوع‌ها',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 7),
                        SingleChildScrollView(
                          key: const ValueKey('library-categories'),
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  end: 8,
                                ),
                                child: ChoiceChip(
                                  key: const ValueKey('library-category-all'),
                                  selected: _category == null,
                                  label: const Text('همه موضوع‌ها'),
                                  onSelected: (_) {
                                    if (_category == null) return;
                                    Motion.selection();
                                    setState(() => _category = null);
                                  },
                                ),
                              ),
                              for (final category in catalog.categories)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 8,
                                  ),
                                  child: ChoiceChip(
                                    key: ValueKey(
                                      'library-category-${category.id}',
                                    ),
                                    selected: _category == category.id,
                                    label: Text(category.titleFa),
                                    onSelected: (_) {
                                      if (_category == category.id) return;
                                      Motion.selection();
                                      setState(() => _category = category.id);
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (_category != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            categories[_category]?.description ?? '',
                            style: TextStyle(
                              color: AppTheme.secondaryText(context),
                              fontSize: 12,
                              height: 1.8,
                            ),
                          ),
                        ],
                        const SizedBox(height: 13),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final (filter, label) in const [
                              (_ReadingFilter.all, 'همه مطالب'),
                              (_ReadingFilter.unread, 'نخوانده‌ها'),
                              (_ReadingFilter.read, 'خوانده‌ها'),
                            ])
                              FilterChip(
                                key: ValueKey('library-filter-${filter.name}'),
                                selected: _filter == filter,
                                label: Text(label),
                                onSelected: (_) {
                                  if (_filter == filter) return;
                                  Motion.selection();
                                  setState(() => _filter = filter);
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 15),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            '${Fmt.n(articles.length)} مطلب برای مطالعه',
                            key: const ValueKey('library-result-count'),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.secondaryText(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (articles.isEmpty)
                  SliverToBoxAdapter(
                    child: _LibraryMessage(
                      key: const ValueKey('library-empty'),
                      icon: Icons.manage_search_rounded,
                      title: 'قفسه‌ای با این انتخاب پیدا نشد',
                      message: 'موضوع یا واژه دیگری انتخاب کن.',
                      action: 'نمایش همه مطالب',
                      onAction: _resetFilters,
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverList.builder(
                      itemCount: articles.length,
                      itemBuilder: (context, index) {
                        final article = articles[index];
                        final category = categories[article.category]!;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _ArticleCard(
                            article: article,
                            category: category,
                            read: state.hasReadLibraryArticle(article.id),
                            onTap: () => pushScoped(
                              context,
                              LibraryArticleScreen(
                                article: article,
                                catalog: catalog,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 32),
                    child: Text(
                      'مطالب برای آگاهی عمومی‌اند. تصمیم‌های درمانی و تغییر '
                      'رژیم در شرایط پزشکی را با متخصص هماهنگ کن.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.8,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _LibraryHero extends StatelessWidget {
  const _LibraryHero({
    required this.total,
    required this.read,
    required this.todayDone,
  });

  final int total;
  final int read;
  final bool todayDone;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SoftCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ClipRRect(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            child: AppImage(
              'persian_learning_library_v1',
              height: 210,
              width: double.infinity,
              fit: BoxFit.cover,
              cacheWidth: 1100,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'هر صفحه، یک قدم برای خودت',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'مطالب کوتاه، دسته‌بندی‌شده و با منبع؛ همیشه در دسترس، حتی آفلاین.',
                  style: TextStyle(
                    color: AppTheme.secondaryText(context),
                    fontSize: 13,
                    height: 1.8,
                  ),
                ),
                const SizedBox(height: 15),
                Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${Fmt.n(read)} از ${Fmt.n(total)} مطلب خوانده شده',
                      key: const ValueKey('library-progress-count'),
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Icon(Icons.eco_outlined, size: 19, color: colors.primary),
                  ],
                ),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    key: const ValueKey('library-progress'),
                    value: total == 0 ? 0 : read / total,
                    minHeight: 6,
                    color: colors.primary,
                    backgroundColor: colors.primary.withValues(alpha: 0.1),
                  ),
                ),
                const SizedBox(height: 15),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        todayDone
                            ? Icons.check_circle_outline_rounded
                            : Icons.local_florist_outlined,
                        color: colors.primary,
                        size: 21,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          todayDone
                              ? 'ماموریت مطالعه امروزت انجام شد. هر وقت خواستی، بیشتر بخوان.'
                              : 'یک مطلب بخوان و «خواندم» را بزن؛ ماموریت مطالعه امروزت کامل می‌شود.',
                          key: const ValueKey('library-daily-mission'),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.8,
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArticleCard extends StatelessWidget {
  const _ArticleCard({
    required this.article,
    required this.category,
    required this.read,
    required this.onTap,
  });

  final LibraryArticle article;
  final LibraryCategory category;
  final bool read;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: '${article.title}، ${read ? 'خوانده شده' : 'نخوانده'}',
      child: Material(
        color: colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: colors.primary.withValues(alpha: 0.16)),
        ),
        child: InkWell(
          key: ValueKey('library-article-${article.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    Text(
                      category.titleFa,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.7,
                        color: colors.primary,
                      ),
                    ),
                    Text(
                      read ? 'خوانده شده ✓' : 'مطالعه کوتاه',
                      key: ValueKey('library-status-${article.id}'),
                      style: TextStyle(
                        color: read
                            ? colors.primary
                            : AppTheme.secondaryText(context),
                        fontSize: 11,
                        height: 1.7,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  article.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                    height: 1.7,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  article.summary,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.8,
                    color: AppTheme.secondaryText(context),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 17,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'باز کردن مطلب',
                        style: TextStyle(fontSize: 12, color: colors.primary),
                      ),
                    ),
                    Icon(
                      Icons.arrow_back_rounded,
                      size: 18,
                      color: colors.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LibraryMessage extends StatelessWidget {
  const _LibraryMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700, height: 1.8),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, height: 1.8),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(action)),
          ],
        ),
      ),
    ),
  );
}
