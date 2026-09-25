// Nutrition engine golden-ish tests (spec §12). Deterministic math only.
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/food_db.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/nutrition/nutrition_engine.dart';
import 'package:roozehyar/domain/parser/food_parser.dart';

void main() {
  final ghormeh = bundledFoods.firstWhere((f) => f.id == 'ghormeh-sabzi');
  final rice = bundledFoods.firstWhere((f) => f.id == 'chelo');
  final sangak = bundledFoods.firstWhere((f) => f.id == 'nan-sangak');
  final egg = bundledFoods.firstWhere((f) => f.id == 'tokhm-morgh');
  final walnut = bundledFoods.firstWhere((f) => f.id == 'gardu');

  group('food calculation per 100g', () {
    test('250g قورمه‌سبزی scales linearly', () {
      final n = ghormeh.forGrams(250);
      expect(n.kcal, closeTo(295, 0.5));
      expect(n.protein, closeTo(18.75, 0.01));
    });

    test('net carbs = total carbs - fibre', () {
      expect(rice.per100.netCarbs, closeTo(27.6, 0.01));
      expect(egg.per100.netCarbs, closeTo(1.1, 0.01));
    });

    test('zero-kcal foods stay zero', () {
      final ab = bundledFoods.firstWhere((f) => f.id == 'ab');
      expect(ab.forGrams(500).kcal, 0);
    });
  });

  group('household units → grams', () {
    test('قاشق غذاخوری = 12g، کفگیر = 60g، کف دست = 30g', () {
      final q = servingUnits.firstWhere((u) => u.id == 'qashogh_ghaza');
      final k = servingUnits.firstWhere((u) => u.id == 'kafgire');
      final d = servingUnits.firstWhere((u) => u.id == 'kaf_dast');
      expect(q.grams, 12);
      expect(k.grams, 60);
      expect(d.grams, 30);
    });

    test('user calibration overrides default (کفگیر من = ۹۰ گرم)', () {
      final g = resolveGrams(
        food: rice,
        count: 2,
        unit: servingUnits.firstWhere((u) => u.id == 'kafgire'),
        calibration: {'kafgire': 90},
      );
      expect(g, 180);
    });

    test('نان کف دست سنگک = ۳۰ گرم', () {
      final g = resolveGrams(
        food: sangak,
        count: 1,
        unit: servingUnits.firstWhere((u) => u.id == 'kaf_dast'),
        calibration: {},
      );
      expect(g, 30);
    });
  });

  group('recipe math', () {
    test('per-serving and per-100g-cooked with yield', () {
      final r = computeRecipe(
        ingredients: [(food: rice, grams: 600), (food: ghormeh, grams: 1000)],
        finalCookedWeight: 1600,
        servings: 4,
      );
      final total = rice.forGrams(600) + ghormeh.forGrams(1000);
      expect(r.total.kcal, closeTo(total.kcal, 0.01));
      expect(r.perServing.kcal, closeTo(total.kcal / 4, 0.01));
      expect(r.per100gCooked.kcal, closeTo(total.kcal * 100 / 1600, 0.01));
    });

    test('mixed-dish uncertainty never worse than ingredient worst', () {
      final r = computeRecipe(
        ingredients: [(food: walnut, grams: 50), (food: egg, grams: 100)],
        finalCookedWeight: 140,
        servings: 1,
      );
      expect(r.confidence.index, lessThanOrEqualTo(Confidence.medium.index));
    });

    test('oil level adjusts oil-sensitive dishes', () {
      final normal = computeRecipe(
        ingredients: [(food: ghormeh, grams: 250)],
        finalCookedWeight: 250,
        servings: 1,
      );
      final high = computeRecipe(
        ingredients: [(food: ghormeh, grams: 250)],
        finalCookedWeight: 250,
        servings: 1,
        oil: OilLevel.high,
      );
      expect(high.total.kcal, greaterThan(normal.total.kcal));
      expect(high.confidence.index, greaterThan(Confidence.high.index));
    });
  });

  group('estimates: no false precision', () {
    test('estimated food shows a range, high-confidence does not', () {
      final estG = kcalEstimate(ghormeh, 250);
      final estE = kcalEstimate(egg, 50);
      expect(estG.isRange, isTrue);
      expect(estE.isRange, isFalse);
    });
  });

  group('Mifflin–St Jeor & plan safety', () {
    const male = BodyProfile(
      age: 30,
      sex: Sex.male,
      heightCm: 175,
      weightKg: 80,
      activity: ActivityLevel.moderate,
    );

    test('basal ~ Mifflin formula', () {
      // 10*80 + 6.25*175 - 5*30 + 5 = 800 + 1093.75 - 150 + 5 = 1748.75
      expect(basalEnergy(male), closeTo(1748.75, 0.01));
    });

    test('keto mode caps net carbs at 30g', () {
      final plan = computePlan(
        profile: male,
        mode: AppMode.keto,
        targetWeightKg: 75,
      );
      expect(plan.targets.netCarbs, 30);
      expect(plan.targets.fiber, greaterThan(0));
    });

    test('weight goal changes calories in the intended direction', () {
      final losing = computePlan(
        profile: male,
        mode: AppMode.caloriesOnly,
        targetWeightKg: 75,
      );
      final gaining = computePlan(
        profile: male,
        mode: AppMode.caloriesOnly,
        targetWeightKg: 85,
      );
      expect(losing.targets.kcal, lessThan(tdee(male)));
      expect(gaining.targets.kcal, greaterThan(tdee(male)));
    });

    test('never below safety floor', () {
      const smallFemale = BodyProfile(
        age: 25,
        sex: Sex.female,
        heightCm: 150,
        weightKg: 60,
        targetWeightKg: 40,
        activity: ActivityLevel.sedentary,
      );
      final plan = computePlan(
        profile: smallFemale,
        mode: AppMode.caloriesOnly,
        targetWeightKg: 40,
      );
      expect(plan.targets.kcal, greaterThanOrEqualTo(1200));
      expect(
        plan.clampedToSafetyFloor || plan.deficitKgPerWeek.abs() <= 0.4,
        isTrue,
      );
    });
  });

  group('day quality layer', () {
    test('low protein + low fibre day is flagged even if carbs are low', () {
      final consumed = Nutrients(
        kcal: 1400,
        protein: 40,
        fat: 90,
        carbs: 20,
        fiber: 5,
      );
      const t = MacroTargets(
        kcal: 1900,
        protein: 120,
        fat: 140,
        netCarbs: 30,
        fiber: 25,
        waterMl: 2500,
      );
      final q = assessDayQuality(
        consumed: consumed,
        targets: t,
        distinctFoodGroups: 2,
      );
      expect(q.ok, isFalse);
      expect(q.issuesFa.length, greaterThanOrEqualTo(3));
    });
  });
}
