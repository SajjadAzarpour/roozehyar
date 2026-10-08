/// Additive persisted progression data. The existing AppData XP is authoritative;
/// unlocks and claim receipts only move forward and survive deleted activity logs.
library;

import '../domain/gamification/growth_journey.dart';

class GrowthEvent {
  const GrowthEvent({
    required this.id,
    required this.kind,
    required this.dateKey,
    required this.titleFa,
    this.detailFa = '',
    this.occurredAtUtc,
    this.xp = 0,
    this.rewardId,
  });
  final String id;
  final String kind;
  final String dateKey;

  /// Absent for imported historical entries whose real time is unknown.
  final DateTime? occurredAtUtc;
  final String titleFa;
  final String detailFa;
  final int xp;
  final String? rewardId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'dateKey': dateKey,
    'titleFa': titleFa,
    'detailFa': detailFa,
    'occurredAtUtc': occurredAtUtc?.toUtc().toIso8601String(),
    'xp': xp,
    'rewardId': rewardId,
  };

  factory GrowthEvent.fromJson(Map<String, dynamic> json) => GrowthEvent(
    id: _string(json['id']),
    kind: _string(json['kind'], 'habit'),
    dateKey: _string(json['dateKey']),
    titleFa: _string(json['titleFa']),
    detailFa: _string(json['detailFa']),
    occurredAtUtc: DateTime.tryParse(_string(json['occurredAtUtc']))?.toUtc(),
    xp: _nonnegativeInt(json['xp']),
    rewardId: json['rewardId'] is String ? json['rewardId'] as String : null,
  );
}

class GrowthClaimResult {
  const GrowthClaimResult(this.data, this.awardedXp);
  final GrowthData data;
  final int awardedXp;
  bool get awarded => awardedXp > 0;
}

class GrowthData {
  const GrowthData({
    this.displayName = '',
    this.activeAvatarId = GrowthJourney.defaultAvatarId,
    this.highestLevel = 1,
    this.unlockedRewardIds = const {},
    this.xpClaimKeys = const {},
    this.dailyMealXpCounts = const {},
    this.equippedRewardIds = const {},
    this.events = const [],
  });
  static const GrowthData empty = GrowthData();
  static const int maxMealXpClaimsPerDay = 6;

  final String displayName;
  final String activeAvatarId;
  final int highestLevel;
  final Set<String> unlockedRewardIds;

  /// Receipts are retained even when their activity records are removed.
  final Set<String> xpClaimKeys;
  final Map<String, int> dailyMealXpCounts;
  final Map<String, String> equippedRewardIds;
  final List<GrowthEvent> events;

  GrowthData copyWith({
    String? displayName,
    String? activeAvatarId,
    int? highestLevel,
    Set<String>? unlockedRewardIds,
    Set<String>? xpClaimKeys,
    Map<String, int>? dailyMealXpCounts,
    Map<String, String>? equippedRewardIds,
    List<GrowthEvent>? events,
  }) => GrowthData(
    displayName: displayName ?? this.displayName,
    activeAvatarId: activeAvatarId ?? this.activeAvatarId,
    highestLevel: highestLevel ?? this.highestLevel,
    unlockedRewardIds: unlockedRewardIds ?? this.unlockedRewardIds,
    xpClaimKeys: xpClaimKeys ?? this.xpClaimKeys,
    dailyMealXpCounts: dailyMealXpCounts ?? this.dailyMealXpCounts,
    equippedRewardIds: equippedRewardIds ?? this.equippedRewardIds,
    events: events ?? this.events,
  );

  /// Reconciles old XP without rewriting it or inventing historical level-up
  /// times. Record events only for a real, newly awarded XP action.
  GrowthData reconcileXp(
    int xp, {
    DateTime? occurredAtUtc,
    String? dateKey,
    bool recordEvents = false,
  }) {
    var priorLevel = highestLevel.clamp(1, GrowthJourney.maxLevel);
    for (final id in unlockedRewardIds) {
      final reward = GrowthJourney.rewardById(id);
      if (reward != null && reward.level > priorLevel) {
        priorLevel = reward.level;
      }
    }
    final xpLevel = GrowthJourney.levelForXp(xp);
    final nextLevel = xpLevel > priorLevel ? xpLevel : priorLevel;
    final unlocked = {...unlockedRewardIds};
    final nextEvents = [...events];
    for (final reward in GrowthJourney.rewards.take(nextLevel)) {
      final added = unlocked.add(reward.id);
      if (added &&
          reward.level > priorLevel &&
          recordEvents &&
          occurredAtUtc != null &&
          dateKey != null) {
        nextEvents.add(
          GrowthEvent(
            id: 'unlock:${reward.id}',
            kind: 'level',
            dateKey: dateKey,
            occurredAtUtc: occurredAtUtc.toUtc(),
            titleFa: 'رسیدن به سطح ${reward.level}',
            detailFa: '${reward.titleFa} باز شد',
            rewardId: reward.id,
          ),
        );
      }
    }
    var avatar = activeAvatarId;
    if (!GrowthJourney.isKnownAvatar(avatar) ||
        GrowthJourney.avatarById(avatar).unlockLevel > nextLevel) {
      avatar = GrowthJourney.defaultAvatarId;
    }
    return copyWith(
      highestLevel: nextLevel,
      activeAvatarId: avatar,
      unlockedRewardIds: Set.unmodifiable(unlocked),
      events: List.unmodifiable(nextEvents),
    );
  }

  bool isRewardUnlocked(String id) {
    final reward = GrowthJourney.rewardById(id);
    return reward != null &&
        (reward.level <= highestLevel || unlockedRewardIds.contains(id));
  }

  bool isAvatarUnlocked(String id) {
    if (!GrowthJourney.isKnownAvatar(id)) return false;
    final avatar = GrowthJourney.avatarById(id);
    if (avatar.unlockLevel <= highestLevel) return true;
    return GrowthJourney.rewards.any(
      (reward) =>
          reward.avatarId == id && unlockedRewardIds.contains(reward.id),
    );
  }

  GrowthAvatar get selectedAvatar => isAvatarUnlocked(activeAvatarId)
      ? GrowthJourney.avatarById(activeAvatarId)
      : GrowthJourney.avatars.first;

  GrowthData selectAvatar(String id) =>
      isAvatarUnlocked(id) ? copyWith(activeAvatarId: id) : this;

  String? equippedRewardId(GrowthRewardKind kind) {
    final id = equippedRewardIds[kind.name];
    if (id == null || !isRewardUnlocked(id)) return null;
    return GrowthJourney.rewardById(id)?.kind == kind ? id : null;
  }

  GrowthReward? get equippedTitle => _equippedReward(GrowthRewardKind.title);
  GrowthReward? get equippedFrame => _equippedReward(GrowthRewardKind.frame);
  GrowthReward? _equippedReward(GrowthRewardKind kind) {
    final id = equippedRewardId(kind);
    return id == null ? null : GrowthJourney.rewardById(id);
  }

  GrowthData equipReward(String id) {
    final reward = GrowthJourney.rewardById(id);
    if (reward == null || !isRewardUnlocked(id)) return this;
    final equipped = {...equippedRewardIds, reward.kind.name: id};
    return copyWith(
      equippedRewardIds: Map.unmodifiable(equipped),
      activeAvatarId: reward.avatarId ?? activeAvatarId,
    );
  }

  /// The caller supplies a stable domain ID (e.g. `meal:<uid>` or
  /// `water_goal:<dateKey>`), not a new ID for every button press.
  GrowthClaimResult claimXp({
    required String key,
    required String kind,
    required String dateKey,
    required DateTime occurredAtUtc,
    required String titleFa,
    String detailFa = '',
    int xp = 0,
    bool dailyMealLimit = false,
  }) {
    if (key.isEmpty ||
        dateKey.isEmpty ||
        xp <= 0 ||
        xpClaimKeys.contains(key)) {
      return GrowthClaimResult(this, 0);
    }
    final priorMeals = dailyMealXpCounts[dateKey] ?? 0;
    if (dailyMealLimit && priorMeals >= maxMealXpClaimsPerDay) {
      return GrowthClaimResult(this, 0);
    }
    final claims = {...xpClaimKeys, key};
    final meals = {...dailyMealXpCounts};
    if (dailyMealLimit) meals[dateKey] = priorMeals + 1;
    return GrowthClaimResult(
      copyWith(
        xpClaimKeys: Set.unmodifiable(claims),
        dailyMealXpCounts: Map.unmodifiable(meals),
        events: List.unmodifiable([
          ...events,
          GrowthEvent(
            id: 'xp:$key',
            kind: kind,
            dateKey: dateKey,
            occurredAtUtc: occurredAtUtc.toUtc(),
            titleFa: titleFa,
            detailFa: detailFa,
            xp: xp,
          ),
        ]),
      ),
      xp,
    );
  }

  /// Adds real non-XP events, such as a weight entry, with an idempotent ID.
  GrowthData recordEvent(GrowthEvent event) {
    if (event.id.isEmpty || events.any((existing) => existing.id == event.id)) {
      return this;
    }
    return copyWith(events: List.unmodifiable([...events, event]));
  }

  Map<String, dynamic> toJson() => {
    'displayName': displayName,
    'activeAvatarId': activeAvatarId,
    'highestLevel': highestLevel,
    'unlockedRewardIds': unlockedRewardIds.toList(),
    'xpClaimKeys': xpClaimKeys.toList(),
    'dailyMealXpCounts': dailyMealXpCounts,
    'equippedRewardIds': equippedRewardIds,
    'events': events.map((event) => event.toJson()).toList(),
  };

  factory GrowthData.fromJson(Map<String, dynamic> json) {
    final mealCounts = <String, int>{};
    final rawCounts = json['dailyMealXpCounts'];
    if (rawCounts is Map) {
      for (final entry in rawCounts.entries) {
        if (entry.key is String) {
          mealCounts[entry.key as String] = _nonnegativeInt(entry.value);
        }
      }
    }
    final equipped = <String, String>{};
    final rawEquipped = json['equippedRewardIds'];
    if (rawEquipped is Map) {
      for (final entry in rawEquipped.entries) {
        if (entry.key is String && entry.value is String) {
          equipped[entry.key as String] = entry.value as String;
        }
      }
    }
    final events = <GrowthEvent>[];
    final eventIds = <String>{};
    final rawEvents = json['events'];
    if (rawEvents is List) {
      for (final rawEvent in rawEvents) {
        if (rawEvent is! Map) continue;
        final event = GrowthEvent.fromJson(Map<String, dynamic>.from(rawEvent));
        if (event.id.isNotEmpty && eventIds.add(event.id)) events.add(event);
      }
    }
    return GrowthData(
      displayName: _string(json['displayName']),
      activeAvatarId: _string(
        json['activeAvatarId'],
        GrowthJourney.defaultAvatarId,
      ),
      highestLevel: _nonnegativeInt(
        json['highestLevel'],
        1,
      ).clamp(1, GrowthJourney.maxLevel),
      unlockedRewardIds: Set.unmodifiable(_strings(json['unlockedRewardIds'])),
      xpClaimKeys: Set.unmodifiable(_strings(json['xpClaimKeys'])),
      dailyMealXpCounts: Map.unmodifiable(mealCounts),
      equippedRewardIds: Map.unmodifiable(equipped),
      events: List.unmodifiable(events),
    ).reconcileXp(0);
  }
}

String _string(dynamic value, [String fallback = '']) =>
    value is String ? value : fallback;
int _nonnegativeInt(dynamic value, [int fallback = 0]) =>
    value is num && value.isFinite ? value.toInt().clamp(0, 1 << 31) : fallback;
Set<String> _strings(dynamic value) =>
    value is List ? value.whereType<String>().toSet() : {};
