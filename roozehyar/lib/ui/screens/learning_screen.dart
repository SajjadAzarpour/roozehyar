/// «یادگیری» — illustrated offline Persian lessons.
library;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/theme.dart';
import '../../data/store.dart';
import '../motion.dart';
import '../widgets/common.dart';

class LearningScreen extends StatefulWidget {
  const LearningScreen({super.key});
  @override
  State<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends State<LearningScreen> {
  late final Future<List<({String title, String body, String foodHint})>>
  _lessons = loadLessons();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: const PersianAppBar(
        title: 'یادگیری',
        subtitle: 'درس‌های کوتاه، کاملاً آفلاین',
      ),
      body: ConceptBackdrop(
        sceneAsset: 'page_scene_learning',
        child: FutureBuilder(
          future: _lessons,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final lessons = snap.data!;
            final read = state.data.lessonsRead.clamp(0, lessons.length);
            return ListView(
              key: const ValueKey('learning-list'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                FadeSlideIn(
                  dy: 10,
                  child: SoftCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const ClipRRect(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                          child: AppImage(
                            'persian_learning_library_v1',
                            height: 220,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            cacheWidth: 1100,
                            fallback: AppImage(
                              'learning_open_book_keto',
                              height: 220,
                              width: double.infinity,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _LearningTag(
                                icon: Icons.offline_bolt_outlined,
                                label: 'همیشه همراهت، حتی آفلاین',
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'دانش امروز، عادت فردا',
                                style: TextStyle(
                                  fontSize: 22,
                                  height: 1.5,
                                  fontWeight: FontWeight.w800,
                                  color: colors.primary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'هر درس کوتاه است؛ چند دقیقه یادگیری امروز، عادت فردا را می‌سازد.',
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.8,
                                  color: AppTheme.secondaryText(context),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                '${Fmt.n(read)} از ${Fmt.n(lessons.length)} درس خوانده شده',
                                key: const ValueKey('learning-progress-count'),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: colors.secondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: lessons.isEmpty
                                      ? 0
                                      : read / lessons.length,
                                  minHeight: 8,
                                  color: colors.primary,
                                  backgroundColor: colors.primary.withValues(
                                    alpha: 0.1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const DecorDivider(label: 'کتابخانه کوچک تو'),
                const SizedBox(height: 8),
                for (var i = 0; i < lessons.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SoftCard(
                      padding: EdgeInsets.zero,
                      child: ExpansionTile(
                        key: ValueKey('learning-lesson-${i + 1}'),
                        maintainState: true,
                        tilePadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: const Border(),
                        collapsedShape: const Border(),
                        iconColor: colors.primary,
                        collapsedIconColor: colors.primary,
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.09),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            read >= i + 1
                                ? Icons.check_circle_outline_rounded
                                : Icons.menu_book_rounded,
                            color: colors.primary,
                            size: 23,
                          ),
                        ),
                        title: Text(
                          lessons[i].title,
                          style: TextStyle(
                            color: colors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                            height: 1.6,
                          ),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            'درس ${Fmt.n(i + 1)} · ${read >= i + 1 ? 'خوانده شده' : 'برای خواندن'}',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.secondaryText(context),
                            ),
                          ),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AppImage(
                                  lessons[i].title.contains('فست')
                                      ? 'learning_hourglass'
                                      : 'learning_open_book_keto',
                                  height: 170,
                                  width: double.infinity,
                                  cacheWidth: 700,
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  lessons[i].body,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 2,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: colors.secondary.withValues(
                                      alpha: 0.07,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: colors.secondary.withValues(
                                        alpha: 0.12,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.lightbulb_outline_rounded,
                                        size: 20,
                                        color: colors.secondary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          lessons[i].foodHint,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            height: 1.8,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
                                FilledButton.tonal(
                                  key: ValueKey('read-lesson-${i + 1}'),
                                  onPressed: () => state.markLessonRead(i + 1),
                                  child: Text(
                                    read >= i + 1
                                        ? 'خوانده شد ✓'
                                        : 'خواندم (+امتیاز)',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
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

class _LearningTag extends StatelessWidget {
  const _LearningTag({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 11, height: 1.5, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
