/// Deterministic nutrition engine (spec §5.1 & §5.5). Pure functions, no UI,
/// no AI, no randomness. All values are estimates and must be labelled as
/// such by the presentation layer.
library;

import '../food/food.dart';

enum Sex { male, female }

enum ActivityLevel {
  sedentary(1.2, 'کم‌تحرک (کار پشت‌میزنشینی)'),
  light(1.375, 'سبک (۱–۳ روز فعالیت)'),
  moderate(1.55, 'متوسط (۳–۵ روز فعالیت)'),
  active(1.725, 'زیاد (۶–۷ روز فعالیت)'),
  athlete(1.9, 'ورزشکار');

  const ActivityLevel(this.multiplier, this.labelFa);
  final double multiplier;
  final String labelFa;
}

enum AppMode {
  caloriesOnly('فقط کالری‌شماری'),
  fastingOnly('فقط فستینگ'),
  lowCarb('کم‌کربوهیدرات'),
  keto('کیتو'),
  custom('هدف سفارشی');

  const AppMode(this.labelFa);
  final String labelFa;
}

class BodyProfile {
  const BodyProfile({
    required this.age,
    required this.sex,
    required this.heightCm,
    required this.weightKg,
    this.targetWeightKg,
    required this.activity,
  });

  final int age;
  final Sex sex;
  final double heightCm;
  final double weightKg;
  final double? targetWeightKg;
  final ActivityLevel activity;

  double get bmi => weightKg / ((heightCm / 100) * (heightCm / 100));
}

/// Mifflin–St Jeor basal energy estimate.
double basalEnergy(BodyProfile p) {
  final s = p.sex == Sex.male ? 5 : -161;
  return 10 * p.weightKg + 6.25 * p.heightCm - 5 * p.age + s;
}

/// Total daily energy expenditure estimate.
double tdee(BodyProfile p) => basalEnergy(p) * p.activity.multiplier;

class MacroTargets {
  const MacroTargets({
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.netCarbs,
    required this.fiber,
    required this.waterMl,
  });

  final double kcal;
  final double protein; // g
  final double fat; // g
  final double netCarbs; // g
  final double fiber; // g
  final double waterMl;
}

/// Safety floors (kcal). Never silently go below these. Approved-style
/// conservative bounds; UI presents them as editable estimates, not
/// prescriptions.
const double minKcalFemale = 1200;
const double minKcalMale = 1500;
const double maxDeficitPerWeekKg = 0.75; // conservative upper bound
const double kcalPerKg = 7700;

class PlanResult {
  const PlanResult({
    required this.targets,
    required this.deficitKgPerWeek,
    required this.clampedToSafetyFloor,
    required this.notesFa,
  });

  final MacroTargets targets;
  final double deficitKgPerWeek;
  final bool clampedToSafetyFloor;
  final List<String> notesFa;
}

/// Produce calorie + macro targets for a profile in a given mode.
PlanResult computePlan({
  required BodyProfile profile,
  required AppMode mode,
  required double? targetWeightKg,
}) {
  final notes = <String>[];
  final t = tdee(profile);
  double kcal = t;
  var deficitKg = 0.0;

  if (mode != AppMode.fastingOnly && targetWeightKg != null) {
    final delta = profile.weightKg - targetWeightKg;
    if (delta.abs() > 0.5) {
      // Aim to reach target over ~12 weeks, capped at the safety limit.
      var weekly = delta / 12;
      // Positive delta means weight loss, so the target must sit below TDEE.
      // Keep the same conservative pace for weight gain as well; the previous
      // formula reversed both directions of the goal.
      weekly = weekly
          .clamp(-maxDeficitPerWeekKg / 2, maxDeficitPerWeekKg / 2)
          .toDouble();
      kcal = t - weekly * kcalPerKg / 7;
      deficitKg = weekly;
    }
  }

  var clamped = false;
  final floor = profile.sex == Sex.male ? minKcalMale : minKcalFemale;
  if (kcal < floor) {
    kcal = floor;
    clamped = true;
    notes.add('کالری هدف به حداقل امن محدود شد؛ کاهش بیشتر توصیه نمی‌شود.');
  }
  kcal = kcal.roundToDouble();

  MacroTargets targets;
  switch (mode) {
    case AppMode.keto:
      targets = _ketoMacros(kcal, profile);
    case AppMode.lowCarb:
      targets = _lowCarbMacros(kcal, profile);
    case AppMode.caloriesOnly:
    case AppMode.fastingOnly:
    case AppMode.custom:
      targets = _balancedMacros(kcal, profile);
  }
  return PlanResult(
    targets: targets,
    deficitKgPerWeek: deficitKg,
    clampedToSafetyFloor: clamped,
    notesFa: notes,
  );
}

MacroTargets _ketoMacros(double kcal, BodyProfile p) {
  final netCarbs = 30.0; // fixed conservative keto cap
  final protein = p.weightKg * 1.6;
  final fat = ((kcal - protein * 4 - netCarbs * 4) * 0.99 / 9);
  return MacroTargets(
    kcal: kcal,
    protein: protein.roundToDouble(),
    fat: (fat > 0 ? fat : kcal * 0.75 / 9).roundToDouble(),
    netCarbs: netCarbs,
    fiber: 25,
    waterMl: (p.weightKg * 35).roundToDouble(),
  );
}

MacroTargets _lowCarbMacros(double kcal, BodyProfile p) {
  final netCarbs = (kcal * 0.20 / 4).roundToDouble();
  final protein = p.weightKg * 1.5;
  final fat = ((kcal - protein * 4 - netCarbs * 4) / 9);
  return MacroTargets(
    kcal: kcal,
    protein: protein.roundToDouble(),
    fat: (fat > 0 ? fat : kcal * 0.55 / 9).roundToDouble(),
    netCarbs: netCarbs,
    fiber: 28,
    waterMl: (p.weightKg * 35).roundToDouble(),
  );
}

MacroTargets _balancedMacros(double kcal, BodyProfile p) {
  final protein = p.weightKg * 1.2;
  final fat = kcal * 0.30 / 9;
  final carbs = kcal * 0.45 / 4;
  return MacroTargets(
    kcal: kcal,
    protein: protein.roundToDouble(),
    fat: fat.roundToDouble(),
    netCarbs: carbs.roundToDouble(),
    fiber: 25,
    waterMl: (p.weightKg * 33).roundToDouble(),
  );
}

/// Deterministic recipe math (spec §5.5): totals, per-serving, per-100g
/// cooked, accounting for yield and optional oil absorption.
class RecipeTotals {
  const RecipeTotals({
    required this.total,
    required this.perServing,
    required this.per100gCooked,
    required this.confidence,
  });
  final Nutrients total;
  final Nutrients perServing;
  final Nutrients per100gCooked;
  final Confidence confidence;
}

RecipeTotals computeRecipe({
  required List<({Food food, double grams})> ingredients,
  required double finalCookedWeight,
  required int servings,
  OilLevel oil = OilLevel.normal,
}) {
  var total = Nutrients.zero;
  var worst = Confidence.high;
  for (final ing in ingredients) {
    var g = ing.grams;
    // crude oil-absorption model: high adds 5g oil / 100g food, low subtracts.
    if (ing.food.oilSensitive) {
      if (oil == OilLevel.high) g *= 1.06;
      if (oil == OilLevel.low) g *= 0.96;
    }
    total = total + ing.food.forGrams(g);
    if (ing.food.confidence.index > worst.index) worst = ing.food.confidence;
  }
  final s = servings < 1 ? 1 : servings;
  final cooked = finalCookedWeight <= 0 ? 1.0 : finalCookedWeight;
  if (worst == Confidence.high && oil != OilLevel.normal) {
    worst = Confidence.medium;
  }
  return RecipeTotals(
    total: total,
    perServing: total.scale(1 / s),
    per100gCooked: total.scale(100 / cooked),
    confidence: worst,
  );
}

/// Quality-of-day layer (spec §5.3): a day is not "good" just because net
/// carbs are low. Returns Persian-labelled quality issues.
class DayQuality {
  const DayQuality({required this.ok, required this.issuesFa});
  final bool ok;
  final List<String> issuesFa;
}

DayQuality assessDayQuality({
  required Nutrients consumed,
  required MacroTargets targets,
  required int distinctFoodGroups,
}) {
  final issues = <String>[];
  if (consumed.protein < targets.protein * 0.7) {
    issues.add('پروتئین امروز کمتر از حد مطلوب است.');
  }
  if (consumed.fiber < targets.fiber * 0.7) {
    issues.add('فیبر امروز کم است؛ سبزی و سالاد را فراموش نکن.');
  }
  if (distinctFoodGroups < 3) {
    issues.add('تنوع غذایی امروز کم است.');
  }
  final satShare = consumed.kcal > 0
      ? consumed.saturatedFat * 9 / consumed.kcal
      : 0.0;
  if (satShare > 0.20) {
    issues.add('سهم چربی اشباع امروز بالاست.');
  }
  return DayQuality(ok: issues.isEmpty, issuesFa: issues);
}

/// Present uncertain values as a range (spec: never false precision).
Estimate kcalEstimate(Food food, double grams) {
  final base = food.per100.kcal * grams / 100;
  switch (food.confidence) {
    case Confidence.high:
      return Estimate(base, confidence: Confidence.high);
    case Confidence.medium:
      return Estimate(
        base,
        low: base * 0.9,
        high: base * 1.1,
        confidence: Confidence.medium,
      );
    case Confidence.estimated:
      return Estimate(
        base,
        low: base * 0.78,
        high: base * 1.22,
        confidence: Confidence.estimated,
      );
  }
}
