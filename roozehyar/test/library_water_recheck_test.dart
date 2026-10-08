import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/gamification/gamification.dart';
import 'package:roozehyar/domain/gamification/growth_journey.dart';
import 'package:roozehyar/domain/library/library_catalog.dart';
import 'package:roozehyar/state/app_state.dart';

final _catalog = LibraryCatalog(
  articles: [
    for (var i = 1; i <= 3; i++)
      LibraryArticle(
        id: 'article_${i.toString().padLeft(3, '0')}',
        category: 'nutrition',
        title: 'مطالعه مستقل $i',
        summary: 'یک خلاصه برای مطلب $i',
        body: 'متن متفاوت آزمایشی شماره $i',
        takeaway: 'یک نکته متفاوت شماره $i',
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
    directory = Directory.systemTemp.createTempSync('fastino_library_water_');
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
    final state = await AppState.boot(libraryCatalog: _catalog);
    states.add(state);
    return state;
  }

  Future<Object?> observe(Future<Object?> operation) async {
    try {
      return await operation;
    } catch (error) {
      return error;
    }
  }

  test(
    'failed reading and water saves cannot preserve an unearned growth level',
    () async {
      final originalXp = GrowthJourney.xpThreshold(2) - 1;
      await Store().save(AppData.initial().copyWith(xp: originalXp));
      final state = await boot();
      final obstruction = Directory(
        '${directory.path}/roozehyar.data.v1.json.tmp',
      )..createSync();
      final reading = state.markLibraryArticleRead('article_001');
      final water = state.addWaterWithUndo(state.targets.waterMl.ceil());
      final results = await Future.wait([
        observe(reading),
        observe(water),
      ]).timeout(const Duration(seconds: 5));
      expect(results.every((value) => value is FileSystemException), isTrue);
      expect(state.xp, originalXp);
      expect(state.libraryReadCount, 0);
      expect(state.data.water, isEmpty);
      expect(state.growth.highestLevel, 1);
      expect(state.growth.isRewardUnlocked('level_002'), isFalse);
      expect(
        state.growth.xpClaimKeys.where(
          (key) => key.startsWith('article:') || key.startsWith('water_goal:'),
        ),
        isEmpty,
      );
      expect(
        state.growth.events.where(
          (event) => event.rewardId == 'level_002' || event.xp > 0,
        ),
        isEmpty,
      );
      obstruction.deleteSync();
      await state.setDarkMode(true);
      final restored = await boot();
      expect(restored.xp, originalXp);
      expect(restored.growth.highestLevel, 1);
      expect(restored.growth.isRewardUnlocked('level_002'), isFalse);
      expect(restored.libraryReadCount, 0);
      expect(restored.data.water, isEmpty);
    },
  );

  test(
    'reading after a failed hydration write saves only confirmed progress',
    () async {
      final originalXp = GrowthJourney.xpThreshold(2) - 1;
      await Store().save(AppData.initial().copyWith(xp: originalXp));
      final state = await boot();
      final obstruction = Directory(
        '${directory.path}/roozehyar.data.v1.json.tmp',
      )..createSync();
      final water = state.addWaterWithUndo(state.targets.waterMl.ceil());
      Object? waterError;
      final observed = water.then<WaterEntry?>(
        (entry) => entry,
        onError: (Object error) {
          waterError = error;
          obstruction.deleteSync();
          return null;
        },
      );
      final reading = state.markLibraryArticleRead('article_001');
      await observed;
      expect(await reading.timeout(const Duration(seconds: 5)), isTrue);
      expect(waterError, isA<FileSystemException>());
      expect(state.xp, originalXp + xpRules['article_read']!.xp);
      expect(state.data.water, isEmpty);
      expect(state.data.waterGoalClaimedDays, isEmpty);
      final stored = await Store().load();
      expect(stored.xp, state.xp);
      expect(stored.libraryReadDates, state.data.libraryReadDates);
      expect(stored.water, isEmpty);
      expect(stored.waterGoalClaimedDays, isEmpty);
      expect(
        stored.growth.xpClaimKeys.where((key) => key.startsWith('water_goal:')),
        isEmpty,
      );
      expect(stored.growth.xpClaimKeys, contains('article:article_001'));
    },
  );

  test(
    'interleaved reading and hydration requests finish without cycles or duplicate XP',
    () async {
      final state = await boot();
      final goal = state.targets.waterMl.ceil();
      final results = await Future.wait<Object?>([
        state.markLibraryArticleRead('article_001'),
        state.addWaterWithUndo(goal),
        state.markLibraryArticleRead('article_002'),
        state.addWaterWithUndo(goal),
        state.markLibraryArticleRead('article_003'),
      ]).timeout(const Duration(seconds: 5));
      expect([results[0], results[2], results[4]], [true, true, true]);
      expect(state.libraryReadCount, 3);
      expect(state.data.water, hasLength(2));
      expect(
        state.xp,
        3 * xpRules['article_read']!.xp + xpRules['water_goal']!.xp,
      );
      final stored = await Store().load();
      expect(stored.xp, state.xp);
      expect(stored.libraryReadDates, state.data.libraryReadDates);
      expect(stored.water, hasLength(2));
      expect(stored.waterGoalClaimedDays, hasLength(1));
    },
  );

  test(
    'failed hydration after reading cannot enter a pending theme or preference save',
    () async {
      await Store().save(AppData.initial().copyWith(xp: 132));
      final state = await boot();
      final obstruction = Directory(
        '${directory.path}/roozehyar.data.v1.json.tmp',
      );
      var blockedAfterReading = false;
      // Reading notifies after its save commits, before its queue completes.
      // Confirm the file too, so an unrelated notification cannot obstruct the
      // reading's own write while its in-memory acknowledgement is optimistic.
      void blockHydrationWrite() {
        if (blockedAfterReading ||
            !state.hasReadLibraryArticleToday('article_001')) {
          return;
        }
        final saved =
            jsonDecode(
                  File(
                    '${directory.path}/roozehyar.data.v1.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        if ((saved['libraryReadDates'] as Map?)?.containsKey('article_001') !=
            true) {
          return;
        }
        expect(state.xp, 144);
        expect(state.data.water, isEmpty);
        blockedAfterReading = true;
        obstruction.createSync();
        state.removeListener(blockHydrationWrite);
      }

      state.addListener(blockHydrationWrite);
      final reading = state.markLibraryArticleRead('article_001');
      final water = state.addWaterWithUndo(state.targets.waterMl.ceil());
      Object? waterError;
      final observedWater = water.then<WaterEntry?>(
        (entry) => entry,
        onError: (Object error) {
          waterError = error;
          obstruction.deleteSync();
          return null;
        },
      );
      final theme = state.setTimerTheme('timer-emerald');
      final preference = state.setDarkMode(true);
      final results = await Future.wait<Object?>([
        reading,
        observedWater,
        theme,
        preference,
      ]).timeout(const Duration(seconds: 5));

      expect(results[0], isTrue);
      expect(blockedAfterReading, isTrue);
      expect(waterError, isA<FileSystemException>());
      expect(state.xp, 144);
      expect(state.libraryReadCount, 1);
      expect(state.data.water, isEmpty);
      expect(state.data.waterGoalClaimedDays, isEmpty);
      expect(state.data.activeTimerThemeId, isNull);
      expect(state.data.darkMode, isTrue);
      final stored = await Store().load();
      expect(stored.xp, 144);
      expect(stored.libraryReadDates, state.data.libraryReadDates);
      expect(stored.water, isEmpty);
      expect(stored.waterGoalClaimedDays, isEmpty);
      expect(stored.activeTimerThemeId, isNull);
      expect(stored.darkMode, isTrue);
      expect(
        stored.growth.xpClaimKeys.where((key) => key.startsWith('water_goal:')),
        isEmpty,
      );
    },
  );

  test(
    'confirmed reading and hydration can unlock a concurrently requested timer theme',
    () async {
      await Store().save(AppData.initial().copyWith(xp: 132));
      final state = await boot();
      final reading = state.markLibraryArticleRead('article_001');
      final water = state.addWaterWithUndo(state.targets.waterMl.ceil());
      final theme = state.setTimerTheme('timer-emerald');
      final results = await Future.wait<Object?>([
        reading,
        water,
        theme,
      ]).timeout(const Duration(seconds: 5));

      expect(results[0], isTrue);
      expect(results[1], isA<WaterEntry>());
      expect(state.xp, 150);
      expect(state.libraryReadCount, 1);
      expect(state.data.water, hasLength(1));
      expect(state.data.activeTimerThemeId, 'timer-emerald');
      final stored = await Store().load();
      expect(stored.xp, 150);
      expect(stored.libraryReadDates, state.data.libraryReadDates);
      expect(stored.water, hasLength(1));
      expect(stored.activeTimerThemeId, 'timer-emerald');
    },
  );

  test(
    'reset drains earlier reading and hydration before erasing their progress',
    () async {
      final state = await boot();
      final firstLaunch = state.subscription.trialStartedAt;
      final reading = state.markLibraryArticleRead('article_001');
      final water = state.addWaterWithUndo(state.targets.waterMl.ceil());
      final queued = state.markLibraryArticleRead('article_002');
      final reset = state.eraseEverything();
      await Future.wait<Object?>([
        reading,
        water,
        queued,
        reset,
      ]).timeout(const Duration(seconds: 5));
      expect(state.xp, 0);
      expect(state.libraryReadCount, 0);
      expect(state.data.water, isEmpty);
      final stored = await Store().load();
      expect(stored.xp, 0);
      expect(stored.libraryReadDates, isEmpty);
      expect(stored.water, isEmpty);
      expect(state.subscription.trialStartedAt, firstLaunch);
    },
  );
}
