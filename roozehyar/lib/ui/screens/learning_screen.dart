/// «یادگیری» — offline Persian lessons (spec screen 27).
library;

import 'package:flutter/material.dart';

import '../../core/ui/theme.dart';
import '../../data/store.dart';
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
    return Scaffold(
      appBar: const PersianAppBar(
        title: 'یادگیری',
        subtitle: 'درس‌های کوتاه، کاملاً آفلاین',
      ),
      body: ConceptBackdrop(
        child: FutureBuilder(
          future: _lessons,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final lessons = snap.data!;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ConceptHero(
                  asset: 'learning_open_book_keto',
                  height: 250,
                  title: 'یادگیری',
                  subtitle: 'دانش امروز، سلامت فردا — درس‌های کوتاه و کاربردی.',
                  center: Text(
                    '${AppScope.of(context).data.lessonsRead} از ${lessons.length} درس',
                    style: const TextStyle(
                      color: AppTheme.emeraldDark,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const SoftCard(
                  child: Row(
                    children: [
                      AppImage('learning_hourglass', height: 72, width: 58),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'هر درس کوتاه است؛ چند دقیقه یادگیری امروز، عادت فردا را می‌سازد.',
                          style: TextStyle(fontSize: 13, height: 1.7),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < lessons.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: SoftCard(
                      padding: EdgeInsets.zero,
                      child: ExpansionTile(
                        leading: Icon(
                          AppScope.of(context).data.lessonsRead >= i + 1
                              ? Icons.check_circle
                              : Icons.menu_book_outlined,
                          color: AppTheme.gold,
                        ),
                        title: Text(
                          lessons[i].title,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  lessons[i].body,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 2,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppTheme.teal.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '💡 ${lessons[i].foodHint}',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton(
                                    onPressed: () => AppScope.of(
                                      context,
                                    ).markLessonRead(i + 1),
                                    child: Text(
                                      AppScope.of(context).data.lessonsRead >=
                                              i + 1
                                          ? 'خوانده شد ✓'
                                          : 'خواندم (+امتیاز)',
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
              ],
            );
          },
        ),
      ),
    );
  }
}
