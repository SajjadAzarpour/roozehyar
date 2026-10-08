/// Short-form article reader with a durable, explicit reading acknowledgement.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ui/theme.dart';
import '../../domain/library/library_catalog.dart';
import '../motion.dart';
import '../widgets/common.dart';

class LibraryArticleScreen extends StatefulWidget {
  const LibraryArticleScreen({
    super.key,
    required this.article,
    required this.catalog,
  });

  final LibraryArticle article;
  final LibraryCatalog catalog;

  @override
  State<LibraryArticleScreen> createState() => _LibraryArticleScreenState();
}

class _LibraryArticleScreenState extends State<LibraryArticleScreen>
    with WidgetsBindingObserver {
  bool _saving = false;
  Timer? _dayTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleDayRefresh();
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dayTimer?.cancel();
    super.dispose();
  }

  Future<void> _markRead() async {
    if (_saving) return;
    final state = AppScope.of(context);
    if (state.hasReadLibraryArticleToday(widget.article.id)) return;
    setState(() => _saving = true);
    try {
      final saved = await state.markLibraryArticleRead(widget.article.id);
      if (!mounted) return;
      if (!saved && !state.hasReadLibraryArticleToday(widget.article.id)) {
        _showSaveError();
      }
    } catch (_) {
      if (mounted) _showSaveError();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showSaveError() => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('مطالعه ذخیره نشد؛ دوباره «خواندم» را بزن.')),
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final article = widget.article;
    final category = widget.catalog.category(article.category)!;
    // Reading state is optimistic until the local write finishes.
    final readToday = !_saving && state.hasReadLibraryArticleToday(article.id);
    final readBefore = !_saving && state.hasReadLibraryArticle(article.id);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      key: const ValueKey('library-article-screen'),
      appBar: const PersianAppBar(
        title: 'یک صفحه برای خودت',
        subtitle: 'مطالعه کوتاه از کتابخانه سلامت',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_learning',
        child: ListView(
          key: const ValueKey('library-article-scroll'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            FadeSlideIn(
              dy: 10,
              child: SoftCard(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      child: AppImage(
                        category.assetName,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        cacheWidth: 900,
                        fallback: const AppImage(
                          'persian_learning_library_v1',
                          height: 180,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Text(
                                category.titleFa,
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.8,
                                  color: colors.primary,
                                ),
                              ),
                              if (readBefore)
                                Text(
                                  readToday
                                      ? 'امروز خوانده شد ✓'
                                      : 'قبلاً خوانده‌ای',
                                  key: const ValueKey('library-reader-status'),
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.8,
                                    color: colors.primary,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Semantics(
                            header: true,
                            child: Text(
                              article.title,
                              key: const ValueKey('library-reader-title'),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                height: 1.7,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            article.summary,
                            style: TextStyle(
                              color: AppTheme.secondaryText(context),
                              fontSize: 14,
                              height: 1.9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: SelectableText(
                article.body,
                key: const ValueKey('library-reader-body'),
                style: const TextStyle(fontSize: 17, height: 2),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: colors.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.lightbulb_outline_rounded,
                        color: colors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'نکته‌ای که با خودت می‌بری',
                          style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                            height: 1.8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    article.takeaway,
                    key: const ValueKey('library-reader-takeaway'),
                    style: const TextStyle(fontSize: 15, height: 1.9),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              key: const ValueKey('library-sources'),
              onPressed: _showSources,
              icon: const Icon(Icons.link_rounded, size: 20),
              label: const Text(
                'منابع این مطلب',
                style: TextStyle(height: 1.8),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'این مطلب برای آگاهی عمومی است؛ شرایط سلامت هر فرد متفاوت است.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.secondaryText(context),
                fontSize: 11,
                height: 1.8,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border(
            top: BorderSide(color: colors.outline.withValues(alpha: 0.18)),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      key: const ValueKey('library-mark-read'),
                      onPressed: _saving || readToday ? null : _markRead,
                      icon: Icon(
                        readToday
                            ? Icons.check_circle_outline_rounded
                            : Icons.done_rounded,
                        size: 21,
                      ),
                      label: Text(
                        _saving
                            ? 'در حال ثبت…'
                            : readToday
                            ? 'امروز خوانده شد'
                            : readBefore
                            ? 'امروز هم خواندم'
                            : 'خواندم',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _saving
                          ? 'در حال ذخیره مطالعه برای ماموریت امروز…'
                          : readToday
                          ? 'مطالعه‌ات برای ماموریت امروز ثبت شد.'
                          : 'با ثبت مطالعه، ماموریت امروزت کامل می‌شود.',
                      key: const ValueKey('library-reader-mission'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.7,
                        color: AppTheme.secondaryText(context),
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
  }

  Future<void> _showSources() {
    Motion.reveal();
    final sources = [
      for (final id in widget.article.sourceIds) widget.catalog.sources[id]!,
    ];
    final feedback = <String, ({String message, bool failed})>{};
    final feedbackKeys = {for (final source in sources) source.id: GlobalKey()};
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          key: const ValueKey('library-source-dialog'),
          title: const Text('منابع این مطلب'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < sources.length; index++) ...[
                    if (index > 0) const Divider(height: 26),
                    SelectableText(
                      sources[index].titleFa,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        height: 1.8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      sources[index].url,
                      key: ValueKey('library-source-url-${sources[index].id}'),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(fontSize: 12, height: 1.8),
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        key: ValueKey(
                          'library-copy-source-${sources[index].id}',
                        ),
                        onPressed: () async {
                          final source = sources[index];
                          String message;
                          var failed = false;
                          try {
                            await Clipboard.setData(
                              ClipboardData(text: source.url),
                            );
                            message = 'پیوند منبع کپی شد.';
                          } on PlatformException {
                            message = 'کپی نشد؛ پیوند را لمس و کپی کن.';
                            failed = true;
                          }
                          if (!dialogContext.mounted) return;
                          setDialogState(() {
                            feedback[source.id] = (
                              message: message,
                              failed: failed,
                            );
                          });
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            final target =
                                feedbackKeys[source.id]?.currentContext;
                            if (!dialogContext.mounted || target == null) {
                              return;
                            }
                            unawaited(
                              Scrollable.ensureVisible(
                                target,
                                alignment: 1,
                                duration: Motion.reduced(target)
                                    ? Duration.zero
                                    : const Duration(milliseconds: 150),
                              ),
                            );
                          });
                        },
                        icon: const Icon(Icons.copy_outlined, size: 17),
                        label: const Text('کپی پیوند'),
                      ),
                    ),
                    if (feedback[sources[index].id] case final result?)
                      Semantics(
                        key: ValueKey(
                          'library-copy-feedback-${sources[index].id}',
                        ),
                        container: true,
                        liveRegion: true,
                        child: Text(
                          result.message,
                          key: feedbackKeys[sources[index].id],
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.8,
                            color: result.failed
                                ? Theme.of(dialogContext).colorScheme.error
                                : Theme.of(dialogContext).colorScheme.primary,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('بستن'),
            ),
          ],
        ),
      ),
    );
  }
}
