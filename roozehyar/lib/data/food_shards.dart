/// Bundled JSON shards that extend the curated Dart food core
/// (`food_db.dart`) toward the spec §5.4 dataset target. Everything loads
/// from local assets at boot — no network (spec §2). A missing or malformed
/// shard degrades to the Dart core; the app must never fail to boot over it.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../domain/food/food.dart';

/// Shard manifest — rootBundle cannot list directories, so shards are named
/// here explicitly.
const List<String> kFoodShardAssets = [
  'assets/data/foods/foods_stews_regional.json',
  'assets/data/foods/foods_breads_rice.json',
  'assets/data/foods/foods_dairy_meat.json',
  'assets/data/foods/foods_produce.json',
  'assets/data/foods/foods_sweets_drinks_keto.json',
  'assets/data/foods/foods_packaged_fastfood.json',
];

/// Parse one JSON food record. Unknown group/confidence values throw so the
/// schema test catches typos at build time.
Food foodFromJson(Map<String, dynamic> j) {
  final n = j['per100'] as Map<String, dynamic>;
  return Food(
    id: j['id'] as String,
    nameFa: j['nameFa'] as String,
    group: _groupFrom(j['group'] as String),
    per100: Nutrients(
      kcal: (n['kcal'] as num).toDouble(),
      protein: (n['protein'] as num).toDouble(),
      fat: (n['fat'] as num).toDouble(),
      carbs: (n['carbs'] as num).toDouble(),
      fiber: _num(n, 'fiber'),
      saturatedFat: _num(n, 'satFat'),
      sugar: _num(n, 'sugar'),
      sodium: _num(n, 'sodium'),
    ),
    aliases: [
      for (final a in (j['aliases'] as List? ?? const [])) a as String,
    ],
    defaultGrams: _num(j, 'defaultGrams', fallback: 100),
    defaultUnitId: j['defaultUnitId'] as String?,
    confidence: _confidenceFrom(j['confidence'] as String? ?? 'medium'),
    ketoFriendly: j['ketoFriendly'] as bool? ?? false,
    image: j['image'] as String?,
    isMixedDish: j['isMixedDish'] as bool? ?? false,
    oilSensitive: j['oilSensitive'] as bool? ?? false,
    region: j['region'] as String?,
  );
}

double _num(Map<String, dynamic> j, String key, {double fallback = 0}) =>
    (j[key] as num?)?.toDouble() ?? fallback;

FoodGroup _groupFrom(String s) => FoodGroup.values.firstWhere(
      (g) => g.name == s,
      orElse: () => throw ArgumentError('unknown FoodGroup "$s"'),
    );

Confidence _confidenceFrom(String s) => Confidence.values.firstWhere(
      (c) => c.name == s,
      orElse: () => throw ArgumentError('unknown Confidence "$s"'),
    );

/// Load every shard; a failing shard is skipped (core list still wins).
Future<List<Food>> loadFoodShards() async {
  final out = <Food>[];
  for (final path in kFoodShardAssets) {
    try {
      final raw = await rootBundle.loadString(path);
      final list = jsonDecode(raw) as List;
      out.addAll([
        for (final e in list)
          foodFromJson((e as Map).cast<String, dynamic>()),
      ]);
    } catch (_) {
      // Shard unreadable — skip it and keep the rest of the dataset.
    }
  }
  return out;
}

/// Static dataset checks used by tests (and cheap enough to run in debug).
/// Returns a list of problems; an empty list means the dataset is sound.
List<String> validateFoods(List<Food> foods, List<ServingUnit> units) {
  final problems = <String>[];
  final unitIds = units.map((u) => u.id).toSet();
  final seenIds = <String>{};
  for (final f in foods) {
    if (!seenIds.add(f.id)) problems.add('duplicate id: ${f.id}');
    if (f.defaultUnitId != null && !unitIds.contains(f.defaultUnitId)) {
      problems.add('${f.id}: unknown unit ${f.defaultUnitId}');
    }
    final n = f.per100;
    // kcal 0 is legitimate (water, unsweetened tea).
    if (n.kcal < 0 || n.kcal > 950) {
      problems.add('${f.id}: kcal out of range (${n.kcal})');
    }
    for (final (name, v) in [
      ('protein', n.protein),
      ('fat', n.fat),
      ('carbs', n.carbs),
      ('fiber', n.fiber),
    ]) {
      if (v < 0 || v > 100) problems.add('${f.id}: $name out of range ($v)');
    }
    if (n.fiber > n.carbs) {
      problems.add('${f.id}: fiber > carbs');
    }
    if (n.sodium < 0 || n.sodium > 5000) {
      problems.add('${f.id}: sodium out of range (${n.sodium})');
    }
    // Atwater rough check — mixed dishes carry oil variance, so the window
    // is deliberately wide.
    final expected = 4 * n.protein + 4 * n.carbs + 9 * n.fat;
    if ((expected - n.kcal).abs() > 0.4 * n.kcal + 25) {
      problems.add(
        '${f.id}: macros (${n.protein}/${n.fat}/${n.carbs}) '
        'inconsistent with kcal ${n.kcal}',
      );
    }
  }
  return problems;
}
