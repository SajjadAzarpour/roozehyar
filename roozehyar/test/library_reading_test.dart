import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/gamification/gamification.dart';
import 'package:roozehyar/domain/library/library_catalog.dart';
import 'package:roozehyar/state/app_state.dart';

LibraryCatalog _fixture() => LibraryCatalog(
  articles: [
    for (var i = 1; i <= 7; i++)
      LibraryArticle(
        id: 'article_${i.toString().padLeft(3, '0')}',
        category: 'nutrition',
        title: 'عنوان متفاوت شماره $i',
        summary: 'خلاصه کوتاه مطلب شماره $i',
        body: 'متن مستقل مطالعه شماره $i برای تست کتابخانه.',
        takeaway: 'انتخاب متناسب با شرایط فردی مهم است.',
        sourceIds: const ['source'],
      ),
  ],
  sources: const [
    LibrarySource(
      id: 'source',
      titleFa: 'منبع رسمی',
      url: 'https://www.who.int/',
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  final states = <AppState>[];

  setUp(() {
    directory = Directory.systemTemp.createTempSync('fastino_library_reading_');
    Store.dirOverride = directory;
  });
  tearDown(() async {
    for (final state in states) {
      await state.flushLibraryReading();
      await state.subscription.flush();
      state.dispose();
    }
    states.clear();
    Store.dirOverride = null;
    directory.deleteSync(recursive: true);
  });

  Future<AppState> boot() async {
    final state = await AppState.boot(libraryCatalog: _fixture());
    states.add(state);
    return state;
  }

  test(
    'nonsequential reading only marks the chosen article and its mission',
    () async {
      final state = await boot();
      expect(
        state.todaysMissions().singleWhere((m) => m.id == 'read_article').done,
        isFalse,
      );
      expect(await state.markLibraryArticleRead('article_007'), isTrue);
      expect(state.hasReadLibraryArticle('article_007'), isTrue);
      expect(state.hasReadLibraryArticle('article_001'), isFalse);
      expect(state.libraryReadCount, 1);
      expect(state.data.lessonsRead, 0);
      expect(state.xp, xpRules['article_read']!.xp);
      expect(
        state.todaysMissions().singleWhere((m) => m.id == 'read_article').done,
        isTrue,
      );
    },
  );

  test('concurrent repeat taps award and persist one reading only', () async {
    final state = await boot();
    final results = await Future.wait([
      state.markLibraryArticleRead('article_003'),
      state.markLibraryArticleRead('article_003'),
      state.markLibraryArticleRead('article_003'),
    ]);
    expect(results, [true, false, false]);
    expect(state.libraryReadCount, 1);
    expect(state.xp, 12);
    final stored = await Store().load();
    expect(stored.libraryReadDates, {'article_003': todayKey()});
    expect(stored.xp, 12);
  });

  test(
    'independent concurrent articles remain recorded across restart',
    () async {
      final state = await boot();
      expect(
        await Future.wait([
          state.markLibraryArticleRead('article_004'),
          state.markLibraryArticleRead('article_001'),
        ]),
        [true, true],
      );
      final reloaded = await boot();
      expect(reloaded.libraryReadCount, 2);
      expect(reloaded.hasReadLibraryArticleToday('article_004'), isTrue);
      expect(reloaded.hasReadLibraryArticleToday('article_001'), isTrue);
      expect(reloaded.xp, 24);
      expect(await reloaded.markLibraryArticleRead('article_004'), isFalse);
      expect(reloaded.xp, 24);
    },
  );

  test(
    'rereading on a later day completes the new mission without more XP',
    () async {
      final state = await boot();
      final yesterday = JalaliDate.today().addDays(-1).key;
      state.data = state.data.copyWith(
        libraryReadDates: {'article_002': yesterday},
        xp: 12,
      );
      await Store().save(state.data);
      final reloaded = await boot();
      expect(reloaded.hasReadLibraryArticle('article_002'), isTrue);
      expect(reloaded.hasReadLibraryArticleToday('article_002'), isFalse);
      expect(reloaded.hasLibraryReadingToday, isFalse);
      expect(await reloaded.markLibraryArticleRead('article_002'), isTrue);
      expect(reloaded.hasLibraryReadingToday, isTrue);
      expect(reloaded.libraryReadCount, 1);
      expect(reloaded.xp, 12);
      expect(await reloaded.markLibraryArticleRead('article_002'), isFalse);
      expect(reloaded.xp, 12);
    },
  );

  test('unknown articles never grant reading progress or XP', () async {
    final state = await boot();
    expect(await state.markLibraryArticleRead('article_400'), isFalse);
    expect(await state.markLibraryArticleRead('arbitrary-id'), isFalse);
    expect(state.libraryReadCount, 0);
    expect(state.hasLibraryReadingToday, isFalse);
    expect(state.xp, 0);
  });

  test(
    'failed saves roll back reading and preserve unrelated XP before retry',
    () async {
      final state = await boot();
      final obstruction = Directory(
        '${directory.path}/roozehyar.data.v1.json.tmp',
      );
      obstruction.createSync();
      final pending = state.markLibraryArticleRead('article_001');
      state.data = state.data.copyWith(xp: state.xp + 8);
      await expectLater(pending, throwsA(isA<FileSystemException>()));
      expect(state.libraryReadCount, 0);
      expect(state.hasLibraryReadingToday, isFalse);
      expect(state.xp, 8);
      obstruction.deleteSync();
      expect(await state.markLibraryArticleRead('article_001'), isTrue);
      expect(state.xp, 20);
      expect((await Store().load()).libraryReadDates, {
        'article_001': todayKey(),
      });
    },
  );

  test(
    'library reading combines with legacy lessons for learning rewards',
    () async {
      final state = await boot();
      state.data = state.data.copyWith(xp: 750, lessonsRead: 4);
      await state.setGardenTheme('garden-night');
      expect(state.data.activeGardenThemeId, isNull);
      await state.markLibraryArticleRead('article_007');
      expect(state.totalLearningRead, 5);
      await state.setGardenTheme('garden-night');
      expect(state.data.activeGardenThemeId, 'garden-night');
      expect(
        badgesFor(
          totalXp: state.xp,
          logsStreak7: 0,
          fastsCompleted: 0,
          varietyGroups: 0,
          lessonsRead: state.totalLearningRead,
        ).singleWhere((b) => b.id == 'learner_5').earned,
        isTrue,
      );
    },
  );

  test(
    'reset invalidates pending reading and waits before erasing data',
    () async {
      final state = await boot();
      final firstLaunch = state.subscription.trialStartedAt;
      final first = state.markLibraryArticleRead('article_001');
      final queued = state.markLibraryArticleRead('article_002');
      final preference = state.setDarkMode(true);
      final reset = state.eraseEverything();
      expect(await state.markLibraryArticleRead('article_003'), isFalse);
      expect(await Future.wait([first, queued]), [false, false]);
      await Future.wait([preference, reset]);
      expect(state.libraryReadCount, 0);
      expect(state.hasLibraryReadingToday, isFalse);
      expect(state.xp, 0);
      final stored = await Store().load();
      expect(stored.libraryReadDates, isEmpty);
      expect(stored.xp, 0);
      expect(stored.darkMode, isFalse);
      expect(state.subscription.trialStartedAt, firstLaunch);
      expect(await state.markLibraryArticleRead('article_002'), isTrue);
      expect(state.libraryReadCount, 1);
      expect(state.xp, 12);
    },
  );

  for (final garden in [false, true]) {
    test(
      'failed reading cannot unlock a pending ${garden ? 'garden' : 'timer'} theme',
      () async {
        final state = await boot();
        final priorXp = garden ? 750 : 138;
        state.data = state.data.copyWith(
          xp: priorXp,
          lessonsRead: garden ? 4 : 0,
        );
        await Store().save(state.data);
        final obstruction = Directory(
          '${directory.path}/roozehyar.data.v1.json.tmp',
        )..createSync();
        Object? readingError;
        final reading = state.markLibraryArticleRead('article_001');
        final observed = reading.then<bool>(
          (saved) => saved,
          onError: (Object error) {
            readingError = error;
            obstruction.deleteSync();
            return false;
          },
        );
        final selection = garden
            ? state.setGardenTheme('garden-night')
            : state.setTimerTheme('timer-emerald');
        expect(await observed, isFalse);
        await selection;
        expect(readingError, isA<FileSystemException>());
        expect(state.libraryReadCount, 0);
        expect(state.xp, priorXp);
        expect(state.data.activeGardenThemeId, isNull);
        expect(state.data.activeTimerThemeId, isNull);
        final stored = await Store().load();
        expect(stored.libraryReadDates, isEmpty);
        expect(stored.xp, priorXp);
        expect(stored.activeGardenThemeId, isNull);
        expect(stored.activeTimerThemeId, isNull);
      },
    );
  }

  test('confirmed reading can unlock a concurrently requested theme', () async {
    final state = await boot();
    state.data = state.data.copyWith(xp: 138);
    final reading = state.markLibraryArticleRead('article_001');
    final selection = state.setTimerTheme('timer-emerald');
    expect(await reading, isTrue);
    await selection;
    expect(state.xp, 150);
    expect(state.data.activeTimerThemeId, 'timer-emerald');
    expect((await Store().load()).activeTimerThemeId, 'timer-emerald');
  });

  test('legacy and malformed optional reading fields preserve the profile', () {
    final original = AppData.initial()
        .copyWith(xp: 18, lessonsRead: 2)
        .toJson();
    original.remove('libraryReadDates');
    final legacy = AppData.fromJson(original);
    expect(legacy.libraryReadDates, isEmpty);
    expect(legacy.xp, 18);
    expect(legacy.lessonsRead, 2);
    original['libraryReadDates'] = {
      'article_001': todayKey(),
      'article_401': todayKey(),
      'article_002': '1405-99-01',
      'article_003': '1405-07-31',
      'article_004': 1,
      'unknown': todayKey(),
    };
    final recovered = AppData.fromJson(original);
    expect(recovered.libraryReadDates, {'article_001': todayKey()});
    expect(recovered.xp, 18);
    expect(recovered.profile.toJson(), legacy.profile.toJson());
    expect(
      AppData.fromJson({
        ...original,
        'libraryReadDates': 'bad',
      }).libraryReadDates,
      isEmpty,
    );
    expect(
      AppData.fromJson(recovered.toJson()).libraryReadDates,
      recovered.libraryReadDates,
    );
  });

  test(
    'a queued preference save never persists a failed optimistic reading',
    () async {
      final state = await boot();
      final priorXp = state.xp;
      final obstruction = Directory(
        '${directory.path}/roozehyar.data.v1.json.tmp',
      )..createSync();
      Object? readingError;
      final reading = state.markLibraryArticleRead('article_001');
      // Restore storage when the article operation fails, before the waiting
      // preference save captures the rolled-back state and begins its write.
      final observedReading = reading.then<bool>(
        (saved) => saved,
        onError: (Object error) {
          readingError = error;
          obstruction.deleteSync();
          return false;
        },
      );
      final preference = state.setDarkMode(true);

      expect(await observedReading, isFalse);
      await preference;
      await state.flushLibraryReading();
      expect(readingError, isA<FileSystemException>());
      expect(state.data.darkMode, isTrue);
      expect(state.libraryReadCount, 0);
      expect(state.hasLibraryReadingToday, isFalse);
      expect(state.xp, priorXp);

      final stored = await Store().load();
      expect(stored.darkMode, isTrue);
      expect(stored.libraryReadDates, isEmpty);
      expect(stored.xp, priorXp);
    },
  );
}
