import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/gamification/gamification.dart';
import 'package:roozehyar/domain/gamification/growth_journey.dart';
import 'package:roozehyar/domain/library/library_catalog.dart';
import 'package:roozehyar/state/app_state.dart';

LibraryCatalog _catalog() => LibraryCatalog(
  articles: [
    for (var i = 1; i <= 3; i++)
      LibraryArticle(
        id: 'article_${i.toString().padLeft(3, '0')}',
        category: 'nutrition',
        title: 'مطالعه متفاوت $i',
        summary: 'خلاصه نمونه $i',
        body: 'متن مستقل آزمایشی برای مطلب $i',
        takeaway: 'یک انتخاب روزانه قابل ثبت',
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
  late Directory temp;
  final states = <AppState>[];

  setUp(() {
    temp = Directory.systemTemp.createTempSync('fastino_library_growth');
    Store.dirOverride = temp;
  });
  tearDown(() async {
    for (final state in states) {
      await state.flushLibraryReading();
      await state.subscription.flush();
      state.dispose();
    }
    states.clear();
    Store.dirOverride = null;
    if (await temp.exists()) await temp.delete(recursive: true);
  });

  Future<AppState> boot() async {
    final state = await AppState.boot(libraryCatalog: _catalog());
    states.add(state);
    return state;
  }

  test(
    'legacy library XP and reading dates migrate without invented events',
    () async {
      final previous = JalaliDate.today().addDays(-2).key;
      final originalXp = GrowthJourney.xpThreshold(30);
      final legacy =
          AppData.initial()
              .copyWith(
                onboarded: true,
                xp: originalXp,
                lessonsRead: 2,
                libraryReadDates: {'article_001': previous},
              )
              .toJson()
            ..remove('growth');
      await File(
        '${temp.path}/roozehyar.data.v1.json',
      ).writeAsString(jsonEncode(legacy));
      final state = await boot();
      expect(state.xp, originalXp);
      expect(state.libraryReadCount, 1);
      expect(state.totalLearningRead, 3);
      expect(state.growth.highestLevel, 30);
      expect(state.growth.xpClaimKeys, contains('article:article_001'));
      expect(state.growth.events, isEmpty);
      expect(await state.markLibraryArticleRead('article_001'), isTrue);
      expect(state.hasLibraryReadingToday, isTrue);
      expect(state.xp, originalXp);
      expect(state.growth.events.where((event) => event.xp > 0), isEmpty);
    },
  );

  test(
    'first article reading awards one receipt and a real level-up timestamp',
    () async {
      final beforeXp = GrowthJourney.xpThreshold(2) - 1;
      await Store().save(AppData.initial().copyWith(xp: beforeXp));
      final state = await boot();
      final before = DateTime.now().toUtc();
      expect(await state.markLibraryArticleRead('article_001'), isTrue);
      final after = DateTime.now().toUtc();
      expect(state.xp, beforeXp + xpRules['article_read']!.xp);
      expect(state.growth.highestLevel, 2);
      expect(state.growth.isRewardUnlocked('level_002'), isTrue);
      final reading = state.growth.events.singleWhere(
        (event) => event.id == 'xp:article:article_001',
      );
      expect(reading.kind, 'learning');
      expect(reading.xp, xpRules['article_read']!.xp);
      expect(reading.occurredAtUtc!.isBefore(before), isFalse);
      expect(reading.occurredAtUtc!.isAfter(after), isFalse);
      final level = state.growth.events.singleWhere(
        (event) => event.rewardId == 'level_002',
      );
      expect(level.occurredAtUtc, reading.occurredAtUtc);
      final stored = await Store().load();
      expect(stored.growth.xpClaimKeys, contains('article:article_001'));
      expect(stored.growth.isRewardUnlocked('level_002'), isTrue);
    },
  );

  test(
    'repeat concurrent article taps cannot duplicate XP or timeline events',
    () async {
      final state = await boot();
      final results = await Future.wait([
        state.markLibraryArticleRead('article_003'),
        state.markLibraryArticleRead('article_003'),
        state.markLibraryArticleRead('article_003'),
      ]);
      expect(results, [true, false, false]);
      expect(state.xp, xpRules['article_read']!.xp);
      expect(state.libraryReadCount, 1);
      expect(
        state.growth.events.where(
          (event) => event.id == 'xp:article:article_003',
        ),
        hasLength(1),
      );
      final reloaded = await boot();
      expect(await reloaded.markLibraryArticleRead('article_003'), isFalse);
      expect(reloaded.xp, state.xp);
      expect(
        reloaded.growth.events.where(
          (event) => event.id == 'xp:article:article_003',
        ),
        hasLength(1),
      );
    },
  );

  test(
    'next-day rereading updates daily mission without extra XP or unlock events',
    () async {
      final state = await boot();
      await state.markLibraryArticleRead('article_002');
      final originalXp = state.xp;
      final originalEvents = state.growth.events
          .map((event) => event.id)
          .toList();
      state.data = state.data.copyWith(
        libraryReadDates: {'article_002': JalaliDate.today().addDays(-1).key},
      );
      await Store().save(state.data);
      final reloaded = await boot();
      expect(reloaded.hasLibraryReadingToday, isFalse);
      expect(await reloaded.markLibraryArticleRead('article_002'), isTrue);
      expect(reloaded.hasReadLibraryArticleToday('article_002'), isTrue);
      expect(
        reloaded
            .todaysMissions()
            .singleWhere((mission) => mission.id == 'read_article')
            .done,
        isTrue,
      );
      expect(reloaded.xp, originalXp);
      expect(
        reloaded.growth.events
            .where((event) => event.xp > 0 || event.kind == 'level')
            .map((event) => event.id),
        originalEvents,
      );
      expect(reloaded.libraryReadCount, 1);
    },
  );

  test(
    'unknown catalogue IDs create neither reading nor growth progress',
    () async {
      final state = await boot();
      expect(await state.markLibraryArticleRead('article_400'), isFalse);
      expect(state.xp, 0);
      expect(state.growth.events, isEmpty);
      expect(state.libraryReadCount, 0);
      expect(state.growth.xpClaimKeys, isNot(contains('article:article_400')));
    },
  );

  test(
    'failed first reading reverses its receipt and level unlock before retry',
    () async {
      final beforeXp = GrowthJourney.xpThreshold(2) - 1;
      await Store().save(AppData.initial().copyWith(xp: beforeXp));
      final state = await boot();
      final blocker = Directory('${temp.path}/roozehyar.data.v1.json.tmp')
        ..createSync();
      await expectLater(
        state.markLibraryArticleRead('article_001'),
        throwsA(isA<FileSystemException>()),
      );
      expect(state.libraryReadCount, 0);
      expect(state.xp, beforeXp);
      expect(state.growth.highestLevel, 1);
      expect(state.growth.isRewardUnlocked('level_002'), isFalse);
      expect(state.growth.xpClaimKeys, isNot(contains('article:article_001')));
      expect(
        state.growth.events.where(
          (event) => event.xp > 0 || event.kind == 'level',
        ),
        isEmpty,
      );
      blocker.deleteSync();
      expect(await state.markLibraryArticleRead('article_001'), isTrue);
      expect(state.xp, beforeXp + xpRules['article_read']!.xp);
      expect(state.growth.highestLevel, 2);
      final reloaded = await boot();
      expect(
        reloaded.growth.events.where(
          (event) => event.id == 'xp:article:article_001',
        ),
        hasLength(1),
      );
      expect(
        reloaded.growth.events.where((event) => event.rewardId == 'level_002'),
        hasLength(1),
      );
    },
  );

  test(
    'failed article receipt rollback preserves another earned action and its level time',
    () async {
      final beforeXp = GrowthJourney.xpThreshold(2) - 1;
      await Store().save(AppData.initial().copyWith(xp: beforeXp));
      final state = await boot();
      final blocker = Directory('${temp.path}/roozehyar.data.v1.json.tmp')
        ..createSync();
      final failed = state.markLibraryArticleRead('article_001');
      expect(state.hasReadLibraryArticleToday('article_001'), isTrue);
      final at = DateTime.now().toUtc();
      final day = todayKey();
      final claim = state.data.growth.claimXp(
        key: 'meal:concurrent',
        kind: 'meal',
        dateKey: day,
        occurredAtUtc: at,
        titleFa: 'ثبت وعده غذایی',
        xp: xpRules['meal_logged']!.xp,
        dailyMealLimit: true,
      );
      final total = state.xp + claim.awardedXp;
      state.data = state.data.copyWith(
        xp: total,
        darkMode: true,
        meals: [
          Meal(
            uid: 'concurrent',
            dateKey: day,
            type: MealType.lunch,
            items: [],
            loggedAtUtc: at,
          ),
        ],
        growth: claim.data.reconcileXp(total),
      );
      await expectLater(failed, throwsA(isA<FileSystemException>()));
      expect(state.libraryReadCount, 0);
      expect(state.xp, beforeXp + xpRules['meal_logged']!.xp);
      expect(state.data.darkMode, isTrue);
      expect(state.growth.xpClaimKeys, contains('meal:concurrent'));
      expect(state.growth.xpClaimKeys, isNot(contains('article:article_001')));
      expect(
        state.growth.events.where(
          (event) => event.id == 'xp:article:article_001',
        ),
        isEmpty,
      );
      expect(state.growth.isRewardUnlocked('level_002'), isTrue);
      final level = state.growth.events.singleWhere(
        (event) => event.rewardId == 'level_002',
      );
      expect(
        level.occurredAtUtc,
        at,
        reason: 'the remaining recorded action earned this level',
      );
      blocker.deleteSync();
      await state.setDisplayName('همراه باغ');
      final reloaded = await boot();
      expect(reloaded.xp, state.xp);
      expect(reloaded.growth.xpClaimKeys, contains('meal:concurrent'));
      expect(reloaded.data.libraryReadDates, isEmpty);
    },
  );

  for (final avatar in [true, false]) {
    test(
      'failed pending article cannot equip ${avatar ? 'level ten avatar' : 'level three frame'}',
      () async {
        final level = avatar ? 10 : 3;
        final priorXp = GrowthJourney.xpThreshold(level) - 1;
        await Store().save(AppData.initial().copyWith(xp: priorXp));
        final state = await boot();
        final blocker = Directory('${temp.path}/roozehyar.data.v1.json.tmp')
          ..createSync();
        Object? readingError;
        final reading = state.markLibraryArticleRead('article_001');
        final observed = reading.then<bool>(
          (saved) => saved,
          onError: (Object error) {
            readingError = error;
            blocker.deleteSync();
            return false;
          },
        );
        final selection = avatar
            ? state.selectGrowthAvatar('spring_bird')
            : state.equipGrowthReward('level_003');
        expect(
          state.data.growth.activeAvatarId,
          'sprout',
          reason: 'an unconfirmed article must not become usable avatar access',
        );
        expect(
          state.data.growth.equippedFrame,
          isNull,
          reason:
              'equipment remains unchanged while the reading write is pending',
        );
        expect(await observed, isFalse);
        await selection;
        expect(readingError, isA<FileSystemException>());
        expect(state.xp, priorXp);
        expect(state.libraryReadCount, 0);
        expect(state.growth.highestLevel, level - 1);
        expect(state.growth.activeAvatarId, 'sprout');
        expect(state.growth.equippedFrame, isNull);
        expect(state.growth.equippedRewardIds, isEmpty);
        final stored = await Store().load();
        expect(stored.xp, priorXp);
        expect(stored.growth.activeAvatarId, 'sprout');
        expect(stored.growth.equippedRewardIds, isEmpty);
        expect(stored.libraryReadDates, isEmpty);
      },
    );
  }

  test(
    'confirmed article can unlock concurrently requested avatar and frame',
    () async {
      for (final avatar in [true, false]) {
        final level = avatar ? 10 : 3;
        final priorXp = GrowthJourney.xpThreshold(level) - 1;
        await Store().save(AppData.initial().copyWith(xp: priorXp));
        final state = await boot();
        final reading = state.markLibraryArticleRead('article_001');
        final selection = avatar
            ? state.selectGrowthAvatar('spring_bird')
            : state.equipGrowthReward('level_003');
        expect(await reading, isTrue);
        await selection;
        expect(state.xp, priorXp + xpRules['article_read']!.xp);
        expect(state.growth.highestLevel, level);
        final stored = await Store().load();
        if (avatar) {
          expect(state.growth.activeAvatarId, 'spring_bird');
          expect(stored.growth.activeAvatarId, 'spring_bird');
        } else {
          expect(state.growth.equippedFrame?.id, 'level_003');
          expect(stored.growth.equippedFrame?.id, 'level_003');
        }
        expect(stored.libraryReadDates, {'article_001': todayKey()});
      }
    },
  );

  for (final avatar in [true, false]) {
    final selectionName = avatar ? 'level ten avatar' : 'level three frame';
    test('failed pending hydration cannot equip $selectionName', () async {
      final level = avatar ? 10 : 3;
      final priorXp = GrowthJourney.xpThreshold(level) - 1;
      await Store().save(AppData.initial().copyWith(xp: priorXp));
      final state = await boot();
      final blocker = Directory('${temp.path}/roozehyar.data.v1.json.tmp')
        ..createSync();
      Object? hydrationError;
      final water = state.addWaterWithUndo(state.targets.waterMl.ceil());
      final observed = water.then<WaterEntry?>(
        (entry) => entry,
        onError: (Object error) {
          hydrationError = error;
          blocker.deleteSync();
          return null;
        },
      );
      final selection = avatar
          ? state.selectGrowthAvatar('spring_bird')
          : state.equipGrowthReward('level_003');
      expect(state.data.growth.activeAvatarId, 'sprout');
      expect(
        state.data.growth.equippedRewardIds,
        isEmpty,
        reason: 'unconfirmed hydration XP cannot become usable equipment',
      );
      await Future.wait<Object?>([
        observed,
        selection,
      ]).timeout(const Duration(seconds: 5));
      expect(hydrationError, isA<FileSystemException>());
      expect(state.xp, priorXp);
      expect(state.growth.highestLevel, level - 1);
      expect(state.growth.activeAvatarId, 'sprout');
      expect(state.growth.equippedRewardIds, isEmpty);
      expect(state.data.water, isEmpty);
      expect(state.data.waterGoalClaimedDays, isEmpty);
      final stored = await Store().load();
      expect(stored.xp, priorXp);
      expect(stored.growth.highestLevel, level - 1);
      expect(stored.growth.activeAvatarId, 'sprout');
      expect(stored.growth.equippedRewardIds, isEmpty);
      expect(stored.water, isEmpty);
      expect(stored.waterGoalClaimedDays, isEmpty);
      expect(
        stored.growth.xpClaimKeys.where((key) => key.startsWith('water_goal:')),
        isEmpty,
      );
    });

    test('confirmed hydration can equip concurrent $selectionName', () async {
      final level = avatar ? 10 : 3;
      final priorXp = GrowthJourney.xpThreshold(level) - 1;
      await Store().save(AppData.initial().copyWith(xp: priorXp));
      final state = await boot();
      final water = state.addWaterWithUndo(state.targets.waterMl.ceil());
      final selection = avatar
          ? state.selectGrowthAvatar('spring_bird')
          : state.equipGrowthReward('level_003');
      await Future.wait<Object?>([
        water,
        selection,
      ]).timeout(const Duration(seconds: 5));
      expect(state.xp, priorXp + xpRules['water_goal']!.xp);
      expect(state.growth.highestLevel, level);
      final stored = await Store().load();
      expect(stored.xp, state.xp);
      expect(stored.water, hasLength(1));
      expect(stored.waterGoalClaimedDays, contains(todayKey()));
      expect(stored.growth.xpClaimKeys, contains('water_goal:${todayKey()}'));
      if (avatar) {
        expect(state.growth.activeAvatarId, 'spring_bird');
        expect(stored.growth.activeAvatarId, 'spring_bird');
      } else {
        expect(state.growth.equippedFrame?.id, 'level_003');
        expect(stored.growth.equippedFrame?.id, 'level_003');
      }
    });
  }
}
