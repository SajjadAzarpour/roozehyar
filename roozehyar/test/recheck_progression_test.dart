import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/growth_data.dart';
import 'package:roozehyar/domain/gamification/growth_journey.dart';

void main() {
  test('level 110 crown survives restart and later deleted XP', () {
    final threshold = GrowthJourney.xpThreshold(110);
    final almost = GrowthData.empty.reconcileXp(threshold - 1);
    expect(almost.selectAvatar('simurgh').selectedAvatar.id, 'sprout');
    expect(almost.equipReward('level_110').equippedRewardIds, isEmpty);
    final earned = almost
        .reconcileXp(
          threshold,
          occurredAtUtc: DateTime.utc(2026, 10, 8),
          dateKey: '1405-07-16',
          recordEvents: true,
        )
        .equipReward('level_110');
    final restarted = GrowthData.fromJson(
      jsonDecode(jsonEncode(earned.toJson())) as Map<String, dynamic>,
    ).reconcileXp(0);
    expect(restarted.selectedAvatar.id, 'simurgh');
    expect(restarted.equippedRewardId(GrowthRewardKind.crown), 'level_110');
    expect(
      restarted.events.where((event) => event.rewardId == 'level_110'),
      hasLength(1),
    );
    final progress = GrowthJourney.progressForXp(
      0,
      earnedLevel: restarted.highestLevel,
    );
    expect(progress.isMaxLevel, isTrue);
    expect(progress.fraction, 1);
    expect(progress.xpToNextLevel, 0);
    expect(progress.nextLevel, isNull);
  });

  test(
    'malformed cosmetic entries do not render locked or mismatched equipment',
    () {
      final data = GrowthData.fromJson({
        'highestLevel': 3,
        'activeAvatarId': 'simurgh',
        'equippedRewardIds': {
          'frame': 'level_002',
          'title': 'level_110',
          'trail': 'missing',
        },
        'events': [
          null,
          false,
          'invalid',
          {'id': 'event', 'xp': 'invalid', 'occurredAtUtc': 15},
        ],
      });
      expect(data.selectedAvatar.id, 'sprout');
      expect(data.equippedFrame, isNull);
      expect(data.equippedTitle, isNull);
      expect(data.equippedRewardId(GrowthRewardKind.trail), isNull);
      expect(data.events.single.xp, 0);
      expect(data.events.single.occurredAtUtc, isNull);
    },
  );
}
