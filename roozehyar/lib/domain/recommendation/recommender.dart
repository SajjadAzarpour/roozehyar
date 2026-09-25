/// Deterministic offline recommendation engine (spec §5.9). Local rules +
/// bundled food DB + remaining daily targets. Never prescribes supplements,
/// never suggests compensatory fasting after overeating, respects allergies
/// and mode. A language model may later rephrase; values never change.
library;

import '../../core/persian/fa.dart';
import '../food/food.dart';
import '../nutrition/nutrition_engine.dart';

class Suggestion {
  const Suggestion({
    required this.food,
    required this.reasonFa,
    required this.grams,
    required this.kcal,
  });
  final Food food;
  final String reasonFa;
  final double grams;
  final double kcal;
}

/// Build the "next meal" suggestion: choose foods that fit the remaining
/// macros and budget/time constraints, preferring keto-friendly items in
/// keto/low-carb and Iranian dishes otherwise.
List<Suggestion> suggestNextMeal({
  required AppMode mode,
  required Nutrients consumedToday,
  required MacroTargets targets,
  required List<Food> db,
  Set<String> excludedFoodIds = const {},
  List<String> allergensFa = const [],
  String budget = 'معمولی', // اقتصادی | معمولی | آزاد
}) {
  final remain = MacroTargets(
    kcal: (targets.kcal - consumedToday.kcal).clamp(300, 1200).toDouble(),
    protein: (targets.protein - consumedToday.protein).clamp(0, 200).toDouble(),
    fat: (targets.fat - consumedToday.fat).clamp(0, 200).toDouble(),
    netCarbs: (targets.netCarbs - consumedToday.netCarbs).clamp(0, 300).toDouble(),
    fiber: (targets.fiber - consumedToday.fiber).clamp(0, 60).toDouble(),
    waterMl: targets.waterMl,
  );

  final needProtein = remain.protein > remain.kcal / 35;
  final needFiber = remain.fiber > 8;
  final needVeggies = remain.fiber > 10;

  final candidates = <(Food, double, String)>[];
  for (final f in db) {
    if (excludedFoodIds.contains(f.id)) continue;
    if (f.isMixedDish && f.group == FoodGroup.sweet) continue;
    final forPortion = f.forGrams(f.defaultGrams);
    final fitsKeto =
        (mode != AppMode.keto) || f.ketoFriendly || forPortion.netCarbs <= 12;
    if (!fitsKeto) continue;
    if (allergensFa.any((a) {
          final n = Fa.normalize(a);
          return Fa.normalize(f.nameFa).contains(n) ||
              f.aliases.any((al) => Fa.normalize(al).contains(n));
        })) {
        continue;
      }
    if (budget == 'اقتصادی' && _expensive(f)) continue;
    final score =
        _score(f, forPortion, needProtein, needFiber, needVeggies, remain);
    if (score > 0.3) {
      candidates.add(
          (f, score, _why(f, needProtein, needFiber, needVeggies, mode)));
    }
  }
  candidates.sort((a, b) => b.$2.compareTo(a.$2));
  final picks = candidates.take(3).toList();
  return [
    for (final p in picks)
      Suggestion(
        food: p.$1,
        reasonFa: p.$3,
        grams: p.$1.defaultGrams,
        kcal: p.$1.forGrams(p.$1.defaultGrams).kcal,
      ),
  ];
}

bool _expensive(Food f) =>
    const {
      'mah-salmon',
      'baqlava',
      'solen',
      'kashk'
    }.contains(f.id);

double _score(Food f, Nutrients n, bool needProtein, bool needFiber,
    bool needVeggies, MacroTargets remain) {
  var s = 0.0;
  if (needProtein && n.protein >= 15) s += 0.5;
  if (needFiber && n.fiber >= 3) s += 0.4;
  if (needVeggies && f.group == FoodGroup.vegetable) s += 0.3;
  if (f.ketoFriendly) s += 0.2;
  if (f.group == FoodGroup.stew || f.group == FoodGroup.kebab) s += 0.15;
  // penalize kcal overrun beyond remaining
  if (n.kcal > remain.kcal * 1.1) s -= 0.6;
  if (f.isMixedDish && f.confidence == Confidence.estimated) s -= 0.1;
  return s;
}

String _why(
    Food f, bool needProtein, bool needFiber, bool needVeggies, AppMode mode) {
  final n = f.per100;
  if (mode == AppMode.keto) {
    return 'با کربوهیدرات خالص کم، پروتئین و چربی سالمِ هدفت رو تکمیل می‌کنه.';
  }
  if (needProtein && n.protein >= 15) {
    return 'پروتئین امروزت کمه؛ این گزینه پروتئین خوبی داره.';
  }
  if (needFiber) {
    return 'فیبر کم داری؛ این غذا فیبر مناسبی اضافه می‌کنه.';
  }
  return 'متناسب با باقی‌مانده کالری و سفره ایرانی امروزت انتخاب شد.';
}
