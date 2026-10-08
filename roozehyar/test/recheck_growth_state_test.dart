import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/gamification/growth_journey.dart';
import 'package:roozehyar/domain/library/library_catalog.dart';
import 'package:roozehyar/domain/nutrition/nutrition_engine.dart';
import 'package:roozehyar/domain/safety/safety.dart';
import 'package:roozehyar/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  final states = <AppState>[];
  setUp(() {
    temp = Directory.systemTemp.createTempSync('fastino_recheck_growth');
    Store.dirOverride = temp;
  });
  tearDown(() async {
    for (final state in states) {
      await state.subscription.flush();
      state.dispose();
    }
    states.clear();
    Store.dirOverride = null;
    if (await temp.exists()) await temp.delete(recursive: true);
  });
  Future<AppState> boot({LibraryCatalog? catalog}) async {
    final state = await AppState.boot(libraryCatalog: catalog);
    states.add(state);
    return state;
  }

  test('combined height and weight edit screens the final body only', () async {
    final original = UserProfileData.initial().copyWith(
      mode: AppMode.keto,
      body: const BodyProfile(
        age: 30,
        sex: Sex.male,
        heightCm: 175,
        weightKg: 80,
        activity: ActivityLevel.light,
      ),
      screening: const ScreeningAnswers(flags: {}),
    );
    await Store().save(AppData.initial().copyWith(profile: original));
    final state = await boot();
    await state.updateBodyProfile(heightCm: 220, weightKg: 100);
    expect(state.data.profile.body.bmi, greaterThan(18.5));
    expect(state.data.profile.screening.hasRisk, isFalse);
    expect(state.data.profile.mode, AppMode.keto);
    final stored = await Store().load();
    expect(stored.profile.screening.hasRisk, isFalse);
    expect(stored.profile.body.weightKg, 100);
    expect(stored.weights.single.kg, 100);
  });

  test(
    'combined body save upserts today and preserves older weight logs',
    () async {
      await Store().save(
        AppData.initial().copyWith(
          weights: [
            WeightEntry(dateKey: JalaliDate.today().addDays(-2).key, kg: 80),
            WeightEntry(dateKey: todayKey(), kg: 82),
          ],
        ),
      );
      final state = await boot();
      await state.updateBodyProfile(age: 40, weightKg: 85);
      expect(state.data.profile.body.age, 40);
      expect(state.data.profile.body.weightKg, 85);
      expect(state.data.weights, hasLength(2));
      expect(state.data.weights.last.kg, 85);
      expect(state.data.weights.first.kg, 80);
      await state.updateBodyProfile(weightKg: 85, age: 41);
      expect(state.data.weights, hasLength(2));
      expect(state.data.profile.body.age, 41);
      final stored = await Store().load();
      expect(stored.weights.last.kg, 85);
      expect(stored.profile.body.age, 41);
    },
  );

  test('invalid body weight cannot commit the other profile fields', () async {
    final state = await boot();
    final original = state.data.profile;
    for (final invalid in [double.nan, double.infinity, 24.0, 401.0]) {
      await expectLater(
        state.updateBodyProfile(age: 40, heightCm: 190, weightKg: invalid),
        throwsArgumentError,
      );
      expect(state.data.profile, same(original));
      expect(state.data.weights, isEmpty);
    }
  });

  test(
    'failed combined body save restores body targets and weight logs',
    () async {
      await Store().save(
        AppData.initial().copyWith(
          weights: [WeightEntry(dateKey: todayKey(), kg: 80)],
        ),
      );
      final state = await boot();
      final original = state.data.profile;
      final originalWeights = state.data.weights;
      final blocker = Directory('${temp.path}/roozehyar.data.v1.json.tmp')
        ..createSync();
      await expectLater(
        state.updateBodyProfile(age: 40, heightCm: 190, weightKg: 95),
        throwsA(isA<FileSystemException>()),
      );
      expect(state.data.profile, same(original));
      expect(state.data.weights, same(originalWeights));
      final stored = await Store().load();
      expect(stored.profile.body.age, original.body.age);
      expect(stored.profile.body.weightKg, original.body.weightKg);
      expect(stored.profile.macroTargets.kcal, original.macroTargets.kcal);
      expect(stored.weights.single.kg, 80);
      blocker.deleteSync();
      await state.updateBodyProfile(age: 40, heightCm: 190, weightKg: 95);
      final reloaded = await Store().load();
      expect(reloaded.profile.body.age, 40);
      expect(reloaded.profile.body.weightKg, 95);
      expect(reloaded.weights.single.kg, 95);
    },
  );

  test('failed frame write preserves concurrent avatar selection', () async {
    await Store().save(
      AppData.initial().copyWith(xp: GrowthJourney.xpThreshold(30)),
    );
    final state = await boot();
    final blocker = Directory('${temp.path}/roozehyar.data.v1.json.tmp')
      ..createSync();
    final frame = state.equipGrowthReward('level_003');
    final observedFrame = frame.then<Object?>(
      (_) => null,
      onError: (Object error) {
        blocker.deleteSync();
        return error;
      },
    );
    final avatar = state.selectGrowthAvatar('garden_cat');
    expect(await observedFrame, isA<FileSystemException>());
    await avatar;
    expect(state.growth.activeAvatarId, 'garden_cat');
    expect(state.growth.equippedFrame, isNull);
    final stored = await Store().load();
    expect(stored.growth.activeAvatarId, 'garden_cat');
    expect(stored.growth.equippedFrame, isNull);
  });

  test('data reset cancels identity selections queued before reset', () async {
    await Store().save(
      AppData.initial().copyWith(xp: GrowthJourney.xpThreshold(30)),
    );
    final state = await boot();
    final first = state.setDisplayName('first');
    // Allow the first save to start before the later requests are submitted.
    await Future<void>.value();
    final second = state.setDisplayName('queued');
    final selection = state.selectGrowthAvatar('garden_cat');
    final reset = state.eraseEverything();
    await Future.wait<void>([
      first,
      second,
      selection,
      reset,
    ]).timeout(const Duration(seconds: 5));
    expect(state.growth.displayName, isEmpty);
    expect(state.growth.activeAvatarId, 'sprout');
    expect(state.xp, 0);
    final stored = await Store().load();
    expect(stored.growth.displayName, isEmpty);
    expect(stored.growth.activeAvatarId, 'sprout');
    expect(stored.xp, 0);
  });

  for (final reading in [true, false]) {
    test(
      'later ${reading ? 'reading' : 'water'} cannot persist a failed frame snapshot',
      () async {
        await Store().save(
          AppData.initial().copyWith(xp: GrowthJourney.xpThreshold(30)),
        );
        final state = await boot(
          catalog: LibraryCatalog(
            articles: const [
              LibraryArticle(
                id: 'article_001',
                category: 'nutrition',
                title: 'title',
                summary: 'summary',
                body: 'body',
                takeaway: 'takeaway',
                sourceIds: ['source'],
              ),
            ],
            sources: const [
              LibrarySource(
                id: 'source',
                titleFa: 'source',
                url: 'https://www.who.int/',
              ),
            ],
          ),
        );
        final blocker = Directory('${temp.path}/roozehyar.data.v1.json.tmp')
          ..createSync();
        final frame = state.equipGrowthReward('level_003');
        final observedFrame = frame.then<Object?>(
          (_) => null,
          onError: (Object error) {
            blocker.deleteSync();
            return error;
          },
        );
        await Future<void>.value();
        expect(state.growth.equippedFrame?.id, 'level_003');
        final activity = reading
            ? state.markLibraryArticleRead('article_001')
            : state.addWaterWithUndo(state.targets.waterMl.ceil());
        expect(await observedFrame, isA<FileSystemException>());
        await activity;
        expect(state.growth.equippedFrame, isNull);
        final stored = await Store().load();
        expect(stored.growth.equippedFrame, isNull);
        if (reading) {
          expect(stored.libraryReadDates, {'article_001': todayKey()});
        } else {
          expect(stored.water, hasLength(1));
        }
      },
    );
    test(
      'later ${reading ? 'reading' : 'water'} preserves a confirmed frame',
      () async {
        await Store().save(
          AppData.initial().copyWith(xp: GrowthJourney.xpThreshold(30)),
        );
        final state = await boot(
          catalog: LibraryCatalog(
            articles: const [
              LibraryArticle(
                id: 'article_001',
                category: 'nutrition',
                title: 'title',
                summary: 'summary',
                body: 'body',
                takeaway: 'takeaway',
                sourceIds: ['source'],
              ),
            ],
            sources: const [
              LibrarySource(
                id: 'source',
                titleFa: 'source',
                url: 'https://www.who.int/',
              ),
            ],
          ),
        );
        final frame = state.equipGrowthReward('level_003');
        await Future<void>.value();
        final activity = reading
            ? state.markLibraryArticleRead('article_001')
            : state.addWaterWithUndo(state.targets.waterMl.ceil());
        await Future.wait<Object?>([
          frame,
          activity,
        ]).timeout(const Duration(seconds: 5));
        expect(state.growth.equippedFrame?.id, 'level_003');
        final stored = await Store().load();
        expect(stored.growth.equippedFrame?.id, 'level_003');
        if (reading) {
          expect(stored.libraryReadDates, {'article_001': todayKey()});
        } else {
          expect(stored.water, hasLength(1));
        }
      },
    );
  }

  test(
    'reset drains failing frame write without restoring queued identity or activity',
    () async {
      await Store().save(
        AppData.initial().copyWith(xp: GrowthJourney.xpThreshold(30)),
      );
      final state = await boot(
        catalog: LibraryCatalog(
          articles: const [
            LibraryArticle(
              id: 'article_001',
              category: 'nutrition',
              title: 'title',
              summary: 'summary',
              body: 'body',
              takeaway: 'takeaway',
              sourceIds: ['source'],
            ),
          ],
          sources: const [
            LibrarySource(
              id: 'source',
              titleFa: 'source',
              url: 'https://www.who.int/',
            ),
          ],
        ),
      );
      final blocker = Directory('${temp.path}/roozehyar.data.v1.json.tmp')
        ..createSync();
      final frame = state.equipGrowthReward('level_003');
      final observedFrame = frame.then<Object?>(
        (_) => null,
        onError: (Object error) {
          blocker.deleteSync();
          return error;
        },
      );
      await Future<void>.value();
      final avatar = state.selectGrowthAvatar('garden_cat');
      final reading = state.markLibraryArticleRead('article_001');
      final water = state.addWaterWithUndo(state.targets.waterMl.ceil());
      final reset = state.eraseEverything();
      final completed = await Future.wait<Object?>([
        observedFrame,
        avatar,
        reading,
        water,
        reset,
      ]).timeout(const Duration(seconds: 5));
      expect(completed.first, isA<FileSystemException>());
      expect(state.growth.activeAvatarId, 'sprout');
      expect(state.growth.equippedRewardIds, isEmpty);
      expect(state.xp, 0);
      expect(state.data.libraryReadDates, isEmpty);
      expect(state.data.water, isEmpty);
      final stored = await Store().load();
      expect(stored.growth.activeAvatarId, 'sprout');
      expect(stored.growth.equippedRewardIds, isEmpty);
      expect(stored.xp, 0);
      expect(stored.libraryReadDates, isEmpty);
      expect(stored.water, isEmpty);
    },
  );
}
