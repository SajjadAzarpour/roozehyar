import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/growth_data.dart';
import 'package:roozehyar/domain/gamification/growth_journey.dart';

void main() {
  group('110-level cosmetic journey', () {
    test('every level and chapter has one stable, unique reward', () {
      expect(GrowthJourney.chapters, hasLength(11));
      expect(GrowthJourney.rewards, hasLength(110));
      expect(
        GrowthJourney.rewards.map((reward) => reward.id).toSet(),
        hasLength(110),
      );
      expect(GrowthJourney.avatars, hasLength(12));
      for (var level = 1; level <= 110; level++) {
        final reward = GrowthJourney.rewardForLevel(level);
        final chapter = GrowthJourney.chapterForLevel(level);
        expect(reward.level, level);
        expect(reward.id, 'level_${level.toString().padLeft(3, '0')}');
        expect(level, inInclusiveRange(chapter.startLevel, chapter.endLevel));
        expect(reward.isMajor, level % 10 == 0);
        expect(reward.isChest, level % 10 == 5);
      }
      expect(GrowthJourney.rewardForLevel(110).kind, GrowthRewardKind.crown);
      expect(GrowthJourney.rewardForLevel(110).avatarId, 'simurgh');
    });

    test('XP boundaries advance exactly once and cap at level 110', () {
      expect(GrowthJourney.levelForXp(-8), 1);
      expect(GrowthJourney.levelForXp(0), 1);
      expect(GrowthJourney.xpThreshold(1), 0);
      for (var level = 2; level <= 110; level++) {
        final threshold = GrowthJourney.xpThreshold(level);
        expect(GrowthJourney.levelForXp(threshold - 1), level - 1);
        expect(GrowthJourney.levelForXp(threshold), level);
        expect(threshold, greaterThan(GrowthJourney.xpThreshold(level - 1)));
      }
      expect(GrowthJourney.levelForXp(100000000), 110);
      expect(GrowthJourney.xpThreshold(-100), 0);
      expect(GrowthJourney.xpThreshold(200), GrowthJourney.xpThreshold(110));
      expect(GrowthJourney.xpToNextLevel(100000000), 0);
      expect(GrowthJourney.levelProgress(100000000), 1);
    });

    test('progress uses within-level XP and retained earned level', () {
      final half = GrowthJourney.progressForXp(20);
      expect(half.level, 1);
      expect(half.xpInLevel, 20);
      expect(half.xpForNextLevel, 40);
      expect(half.xpToNextLevel, 20);
      expect(half.fraction, .5);
      final retained = GrowthJourney.progressForXp(0, earnedLevel: 30);
      expect(retained.level, 30);
      expect(retained.fraction, 0);
      expect(retained.xpToNextLevel, GrowthJourney.xpThreshold(31));
      final done = GrowthJourney.progressForXp(GrowthJourney.xpThreshold(110));
      expect(done.isMaxLevel, isTrue);
      expect(done.nextLevel, isNull);
      expect(done.fraction, 1);
    });
  });

  group('migration and permanent collection', () {
    test('old XP unlocks all earned rewards without invented event times', () {
      final migrated = GrowthData.empty.reconcileXp(
        GrowthJourney.xpThreshold(30),
      );
      expect(migrated.highestLevel, 30);
      expect(migrated.unlockedRewardIds, hasLength(30));
      expect(migrated.events, isEmpty);
      expect(migrated.isAvatarUnlocked('garden_cat'), isTrue);
      expect(migrated.isAvatarUnlocked('oak_squirrel'), isFalse);
      expect(migrated.activeAvatarId, 'sprout');
    });

    test(
      'editing or deleting recorded activity never removes earned cosmetics',
      () {
        final earned = GrowthData.empty
            .reconcileXp(GrowthJourney.xpThreshold(40))
            .selectAvatar('oak_squirrel')
            .equipReward('level_033');
        final edited = earned.reconcileXp(0);
        expect(edited.highestLevel, 40);
        expect(edited.unlockedRewardIds, containsAll(earned.unlockedRewardIds));
        expect(edited.selectedAvatar.id, 'oak_squirrel');
        expect(edited.equippedFrame?.id, 'level_033');
        expect(edited.events, isEmpty);
      },
    );

    test('new XP crossing multiple levels records actual timestamp once', () {
      final instant = DateTime.utc(2026, 10, 8, 8, 20);
      final earned = GrowthData.empty.reconcileXp(
        GrowthJourney.xpThreshold(4),
        occurredAtUtc: instant,
        dateKey: '1405-07-16',
        recordEvents: true,
      );
      expect(earned.events, hasLength(3));
      expect(earned.events.map((event) => event.rewardId), [
        'level_002',
        'level_003',
        'level_004',
      ]);
      expect(
        earned.events.every((event) => event.occurredAtUtc == instant),
        isTrue,
      );
      expect(
        earned
            .reconcileXp(
              GrowthJourney.xpThreshold(4),
              occurredAtUtc: instant,
              dateKey: '1405-07-16',
              recordEvents: true,
            )
            .events,
        hasLength(3),
      );
    });

    test('unknown or locked avatars and rewards cannot be equipped', () {
      final fresh = GrowthData.empty.reconcileXp(0);
      expect(identical(fresh.selectAvatar('simurgh'), fresh), isTrue);
      expect(identical(fresh.selectAvatar('missing'), fresh), isTrue);
      expect(fresh.isAvatarUnlocked('missing'), isFalse);
      expect(identical(fresh.equipReward('level_030'), fresh), isTrue);
      expect(identical(fresh.equipReward('missing'), fresh), isTrue);
      final cat = fresh
          .reconcileXp(GrowthJourney.xpThreshold(30))
          .equipReward('level_030');
      expect(cat.selectedAvatar.id, 'garden_cat');
    });

    test(
      'JSON roundtrip retains receipts, equipment, name and real UTC time',
      () {
        final instant = DateTime.utc(2026, 10, 8, 10, 30);
        final claimed = GrowthData.empty
            .claimXp(
              key: 'water_goal:1405-07-16',
              kind: 'water',
              dateKey: '1405-07-16',
              occurredAtUtc: instant,
              titleFa: 'آب امروز ثبت شد',
              xp: 6,
            )
            .data;
        final original = claimed
            .reconcileXp(GrowthJourney.xpThreshold(30))
            .copyWith(displayName: 'سارا')
            .equipReward('level_023')
            .selectAvatar('garden_cat');
        final decoded = GrowthData.fromJson(
          jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
        );
        expect(decoded.displayName, 'سارا');
        expect(decoded.selectedAvatar.id, 'garden_cat');
        expect(decoded.equippedFrame?.id, 'level_023');
        expect(decoded.xpClaimKeys, original.xpClaimKeys);
        expect(decoded.highestLevel, 30);
        expect(decoded.events.single.occurredAtUtc, instant);
        expect(decoded.events.single.xp, 6);
      },
    );

    test(
      'unknown event time remains unknown; missing or malformed fields are safe',
      () {
        final decoded = GrowthData.fromJson({
          'highestLevel': -1,
          'activeAvatarId': 'missing',
          'dailyMealXpCounts': {'1405-07-16': 'bad'},
          'events': [
            {
              'id': 'historical',
              'kind': 'weight',
              'dateKey': '1405-01-01',
              'occurredAtUtc': 'invalid',
            },
            {'id': 'historical'},
            1,
          ],
        });
        expect(decoded.highestLevel, 1);
        expect(decoded.selectedAvatar.id, 'sprout');
        expect(decoded.events, hasLength(1));
        expect(decoded.events.single.occurredAtUtc, isNull);
        expect(decoded.dailyMealXpCounts['1405-07-16'], 0);
        expect(GrowthData.fromJson({}).highestLevel, 1);
      },
    );

    test('a persisted unlock can heal a stale highest-level field', () {
      final healed = GrowthData.fromJson({
        'highestLevel': 1,
        'unlockedRewardIds': ['level_110'],
      });
      expect(healed.highestLevel, 110);
      expect(healed.unlockedRewardIds, hasLength(110));
      expect(healed.isAvatarUnlocked('simurgh'), isTrue);
      expect(healed.events, isEmpty);
    });
  });

  group('stable XP receipts', () {
    final instant = DateTime.utc(2026, 10, 8, 12);
    GrowthClaimResult meal(GrowthData data, int id, String day) => data.claimXp(
      key: 'meal:$id',
      kind: 'meal',
      dateKey: day,
      occurredAtUtc: instant,
      titleFa: 'ثبت وعده',
      xp: 8,
      dailyMealLimit: true,
    );

    test('same action cannot award twice, even after save and reload', () {
      final first = meal(GrowthData.empty, 1, '1405-07-16');
      expect(first.awardedXp, 8);
      final reloaded = GrowthData.fromJson(first.data.toJson());
      final again = meal(reloaded, 1, '1405-07-16');
      expect(again.awardedXp, 0);
      expect(again.data.events, hasLength(1));
      expect(again.data.dailyMealXpCounts['1405-07-16'], 1);
    });

    test(
      'meal XP is capped at six unique claims per day and next day can earn',
      () {
        var data = GrowthData.empty;
        var awarded = 0;
        for (var id = 0; id < 20; id++) {
          final result = meal(data, id, '1405-07-16');
          data = result.data;
          awarded += result.awardedXp;
        }
        expect(awarded, 48);
        expect(data.events, hasLength(6));
        expect(data.dailyMealXpCounts['1405-07-16'], 6);
        expect(meal(data, 21, '1405-07-17').awardedXp, 8);
        expect(
          meal(data, 1, '1405-07-17').awardedXp,
          0,
          reason:
              'moving an already rewarded meal to another date does not duplicate XP',
        );
      },
    );

    test(
      'legacy baseline receipts prevent historical logs from being rewarded again',
      () {
        final legacy = GrowthData.empty.copyWith(
          xpClaimKeys: {'migration:xp:v1', 'meal:old'},
          dailyMealXpCounts: {'1405-07-16': 6},
        );
        final newClaim = meal(legacy, 50, '1405-07-16');
        expect(newClaim.awardedXp, 0);
        final oldClaim = legacy.claimXp(
          key: 'meal:old',
          kind: 'meal',
          dateKey: '1405-07-17',
          occurredAtUtc: instant,
          titleFa: 'ثبت وعده',
          xp: 8,
        );
        expect(oldClaim.awardedXp, 0);
      },
    );

    test('empty, zero or negative XP does not mutate the ledger', () {
      for (final xp in [-8, 0]) {
        final result = GrowthData.empty.claimXp(
          key: 'x',
          kind: 'habit',
          dateKey: '1405-07-16',
          occurredAtUtc: instant,
          titleFa: 'ثبت',
          xp: xp,
        );
        expect(result.awarded, isFalse);
        expect(identical(result.data, GrowthData.empty), isTrue);
      }
    });

    test('non-XP events have idempotent stable IDs', () {
      const event = GrowthEvent(
        id: 'weight:1405-07-16',
        kind: 'weight',
        dateKey: '1405-07-16',
        titleFa: 'ثبت وزن',
      );
      final first = GrowthData.empty.recordEvent(event);
      expect(first.recordEvent(event).events, hasLength(1));
      expect(
        GrowthData.empty.events,
        isEmpty,
        reason: 'immutable update must not mutate earlier data',
      );
    });
  });
}
