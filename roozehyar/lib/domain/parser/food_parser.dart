/// Offline Persian food search + smart text entry (spec §5.6).
/// Pipeline: normalize → tokenize → detect quantities/units → detect food
/// names via alias + fuzzy matching → rank → convert household units to grams
/// → flag missing qualifiers. Deterministic and rule-based; no LLM required.
library;

import '../../core/persian/fa.dart';
import '../food/food.dart';

class FoodMatch {
  const FoodMatch({
    required this.food,
    required this.score,
    required this.grams,
    required this.unit,
    required this.count,
    required this.needsClarification,
    required this.clarificationFa,
  });

  final Food food;
  final double score; // 0..1 confidence of match
  final double grams; // resolved gram estimate
  final ServingUnit? unit;
  final double count;
  final bool needsClarification;
  final String? clarificationFa;
}

/// Search across name + aliases with normalization + fuzzy bigrams.
List<Food> searchFoods(String query, List<Food> db, {int limit = 12}) {
  final q = Fa.normalize(query);
  if (q.isEmpty) return const [];
  final scored = <(Food, double)>[];
  for (final f in db) {
    var best = 0.0;
    final names = [f.nameFa, ...f.aliases];
    for (final raw in names) {
      final n = Fa.normalize(raw);
      if (n == q) {
        best = 1.0;
        break;
      }
      if (n.startsWith(q) || q.startsWith(n)) {
        best = best > 0.85 ? best : 0.85 + 0.1 * (n.length < q.length ? n.length / q.length : q.length / n.length);
        continue;
      }
      if (n.contains(q) || q.contains(n)) {
        best = best > 0.7 ? best : 0.7 + 0.15 * Fa.similarity(n, q);
        continue;
      }
      final sim = Fa.similarity(n, q);
      final lev = 1 - Fa.editDistance(n, q) / (n.length > q.length ? n.length : q.length + 1);
      final s = sim > lev ? sim : lev;
      if (s > best) best = s;
    }
    if (best > 0.34) scored.add((f, best));
  }
  scored.sort((a, b) => b.$2.compareTo(a.$2));
  return scored.take(limit).map((e) => e.$1).toList();
}

/// Resolve grams for a parsed (count, unit, food) triple, honoring
/// user-calibrated utensil weights.
double resolveGrams({
  required Food food,
  required double count,
  required ServingUnit? unit,
  required Map<String, double> calibration, // unitId->grams (user)
  Map<String, double> perFoodUnitGrams = const {},
}) {
  if (unit == null) {
    // assume the food's default portion if no unit given
    return food.defaultGrams * (count == 0 ? 1 : count);
  }
  final foodKey = '${food.id}:${unit.id}';
  double gramsPer;
  if (perFoodUnitGrams.containsKey(foodKey)) {
    gramsPer = perFoodUnitGrams[foodKey]!;
  } else if (calibration.containsKey(unit.id)) {
    gramsPer = calibration[unit.id]!;
  } else if (unit.id == 'number') {
    // per-item weight from food's own default (e.g. one egg = 50g)
    gramsPer = food.defaultGrams;
  } else {
    gramsPer = unit.grams;
  }
  return gramsPer * count;
}

// ─────────────────────── Smart text entry ──────────────────────────────────

class TextEntry {
  const TextEntry({required this.matches, required this.unmatchedWords});
  final List<FoodMatch> matches;
  final List<String> unmatchedWords;
}

/// Parse free Persian text like «یه بشقاب قورمه سبزی با ۱۰ قاشق برنج».
/// Returns detected foods with quantities/units, plus a clarification
/// question when qualifiers are missing.
TextEntry parseFoodText(String text, List<Food> db, List<ServingUnit> units,
    {Map<String, double> calibration = const {}}) {
  final norm = Fa.normalize(Fa.toLatinDigits(text));
  final tokens = norm.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

  // segment on connective words: با، و، همراه، تو، کنار، بعدش
  const connectors = {'با', 'و', 'همراه', 'کنار', 'تو', 'به‌همراه', 'همراه‌با', 'بعد'};
  final segments = <List<String>>[[]];
  for (final t in tokens) {
    if (connectors.contains(t)) {
      if (segments.last.isNotEmpty) segments.add([]);
    } else {
      segments.last.add(t);
    }
  }

  final matches = <FoodMatch>[];
  final unmatched = <String>[];
  final unitByKeyword = <String, ServingUnit>{};
  for (final u in units) {
    for (final k in [...u.keywords, u.nameFa]) {
      unitByKeyword[Fa.normalize(k)] = u;
    }
  }
  // name -> food lookup (normalized)
  final byName = <String, Food>{};
  for (final f in db) {
    byName[Fa.normalize(f.nameFa)] = f;
    for (final a in f.aliases) {
      byName.putIfAbsent(Fa.normalize(a), () => f);
    }
  }

  for (final seg in segments) {
    if (seg.isEmpty) continue;
    final m = _parseSegment(seg, byName, unitByKeyword, db, units, calibration);
    if (m != null) {
      matches.add(m);
    } else {
      unmatched.addAll(seg.where((t) => !_isFiller(t)));
    }
  }
  return TextEntry(matches: matches, unmatchedWords: unmatched);
}

bool _isFiller(String t) =>
    const {'کمی', 'یکم', 'یه', 'چند', 'عدد', 'دونه', 'ساده', 'خالی', 'هم', 'دیگه', 'بدون', 'قند', 'نمک', 'با', 'و'}
        .contains(t);

FoodMatch? _parseSegment(
  List<String> seg,
  Map<String, Food> byName,
  Map<String, ServingUnit> unitByKeyword,
  List<Food> db,
  List<ServingUnit> units,
  Map<String, double> calibration,
) {
  // 1) numeric + unit tokens
  double? count;
  ServingUnit? unit;
  final rest = <String>[];
  for (var i = 0; i < seg.length; i++) {
    final t = seg[i];
    final num = _parseNumber(t);
    if (num != null) {
      // maybe next token is the unit
      if (i + 1 < seg.length && unitByKeyword.containsKey(seg[i + 1])) {
        count = num;
        unit = unitByKeyword[seg[i + 1]];
        i++;
      } else if (i - 1 >= 0 && unitByKeyword.containsKey(seg[i - 1])) {
        // pattern: unit then number (rare) — count already handled
        count = num;
      } else {
        count = num;
        // look ahead for unit two tokens away ("۳ عدد")
        if (i + 1 < seg.length && unitByKeyword.containsKey(seg[i + 1])) {
          unit = unitByKeyword[seg[i + 1]];
          i++;
        }
      }
      continue;
    }
    if (unitByKeyword.containsKey(t) && count == null) {
      unit = unitByKeyword[t];
      count = 1;
      continue;
    }
    if (unitByKeyword.containsKey(t) && count != null && unit == null) {
      unit = unitByKeyword[t];
      continue;
    }
    // colloquial quantity words like «یه بشقاب»
    final coll = FaNumbers.colloquial[t] ?? FaNumbers.small[t];
    if (coll != null && count == null) {
      count = coll;
      continue;
    }
    rest.add(t);
  }
  count ??= 1;

  // 2) food name from remaining tokens — try longest phrase first
  Food? food;
  double score = 0;
  for (var len = rest.length; len >= 1 && food == null; len--) {
    for (var start = 0; start + len <= rest.length; start++) {
      final phrase = rest.sublist(start, start + len).join(' ');
      if (byName.containsKey(phrase)) {
        food = byName[phrase];
        score = 1.0;
        break;
      }
    }
  }
  if (food == null && rest.isNotEmpty) {
    final joined = rest.join(' ');
    final hits = searchFoods(joined, db, limit: 1);
    if (hits.isNotEmpty) {
      food = hits.first;
      score = 0.6;
    }
  }
  if (food == null) return null;

  // 3) missing-qualifier detection
  var needsClarify = false;
  String? clar;
  final unitKnown = unit != null || count == 1;
  if (unit == null && count == 1 && food.isMixedDish) {
    needsClarify = true;
    clar = 'چقدر خوردی؟ (مثلاً یک کاسه، دو کفگیر یا چند قاشق)';
  } else if (unit != null && unit.id == 'qashogh_ghaza' && food.group == FoodGroup.rice && count >= 8) {
    needsClarify = false; // sensible already
  }
  if (!unitKnown) {
    needsClarify = true;
    clar = 'واحد رو مطمئن نیستم؛ اندازه‌ش رو انتخاب کن.';
  }
  if (food.oilSensitive && !needsClarify) {
    // oil question only shown in portion editor, not blocking
  }

  final grams = resolveGrams(
    food: food,
    count: count,
    unit: unit,
    calibration: calibration,
  );
  return FoodMatch(
    food: food,
    score: score,
    grams: grams,
    unit: unit,
    count: count,
    needsClarification: needsClarify,
    clarificationFa: needsClarify ? clar : null,
  );
}

double? _parseNumber(String t) {
  // latin digits (post-normalization) with decimal separators
  final m = RegExp(r'^(\d+(?:[./،]\d+)?)$').firstMatch(t);
  if (m != null) {
    return double.tryParse(m.group(1)!.replaceAll(RegExp(r'[./،]'), '.'));
  }
  final coll = FaNumbers.colloquial[t] ?? FaNumbers.small[t];
  return coll;
}
