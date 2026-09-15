/// Core food domain model: bundled reference foods, household serving units,
/// nutrient facts with confidence labels. Pure data + deterministic logic.
library;

/// Confidence labels shown verbatim in the UI (spec §5.5).
enum Confidence {
  high('اطمینان بالا'),
  medium('اطمینان متوسط'),
  estimated('تخمینی');

  const Confidence(this.labelFa);
  final String labelFa;
}

class Nutrients {
  const Nutrients({
    required this.kcal,
    required this.protein,
    required this.fat,
    required this.carbs,
    this.fiber = 0,
    this.saturatedFat = 0,
    this.sugar = 0,
    this.sodium = 0,
  });

  final double kcal;
  final double protein;
  final double fat;
  final double carbs;
  final double fiber;
  final double saturatedFat;
  final double sugar;
  final double sodium; // mg

  double get netCarbs {
    // Net carbs policy: total carbs minus eligible fibre (>=1g counted fully;
    // sugar alcohols are not bundled in the MVP dataset).
    final f = fiber;
    return (carbs - f).clamp(0, double.infinity).toDouble();
  }

  Nutrients scale(double factor) => Nutrients(
        kcal: kcal * factor,
        protein: protein * factor,
        fat: fat * factor,
        carbs: carbs * factor,
        fiber: fiber * factor,
        saturatedFat: saturatedFat * factor,
        sugar: sugar * factor,
        sodium: sodium * factor,
      );

  Nutrients operator +(Nutrients b) => Nutrients(
        kcal: kcal + b.kcal,
        protein: protein + b.protein,
        fat: fat + b.fat,
        carbs: carbs + b.carbs,
        fiber: fiber + b.fiber,
        saturatedFat: saturatedFat + b.saturatedFat,
        sugar: sugar + b.sugar,
        sodium: sodium + b.sodium,
      );

  static const zero = Nutrients(
      kcal: 0, protein: 0, fat: 0, carbs: 0);
}

enum FoodGroup {
  bread('نان و غلات'),
  rice('برنج و پلو'),
  stew('خورش'),
  kebab('کباب و گریل'),
  dairy('لبنیات'),
  meat('گوشت و مرغ'),
  egg('تخم‌مرغ'),
  legume('حبوبات و آش'),
  vegetable('سبزیجات'),
  fruit('میوه'),
  nut('مغز و آجیل'),
  sweet('شیرینی و دسر'),
  drink('نوشیدنی'),
  condiment('روغن، کره، چاشنی'),
  packaged('بسته‌بندی'),
  ketoDish('غذای کتویی'),
  fastFood('فست‌فود'),
  soupSoup('سوپ و حلیم');

  const FoodGroup(this.labelFa);
  final String labelFa;
}

class Food {
  const Food({
    required this.id,
    required this.nameFa,
    required this.group,
    required this.per100,
    this.aliases = const [],
    this.defaultGrams = 100,
    this.defaultUnitId,
    this.confidence = Confidence.medium,
    this.ketoFriendly = false,
    this.image,
    this.isMixedDish = false,
    this.oilSensitive = false,
    this.region,
  });

  final String id;
  final String nameFa;
  final FoodGroup group;
  final Nutrients per100; // per 100 g edible portion
  final List<String> aliases;
  final double defaultGrams;
  final String? defaultUnitId;
  final Confidence confidence;
  final bool ketoFriendly;
  final String? image;
  final bool isMixedDish; // recipes with variable oil/recipe -> estimation
  final bool oilSensitive; // portion editor offers کم/معمولی/پر روغن
  final String? region;

  Nutrients forGrams(double grams) => per100.scale(grams / 100);
}

/// Iranian household measure (spec §5.4). Grams are typical defaults and the
/// user can calibrate per-utensil values locally.
class ServingUnit {
  const ServingUnit({
    required this.id,
    required this.nameFa,
    required this.grams,
    this.keywords = const [],
    this.calibratable = true,
  });

  final String id;
  final String nameFa;
  final double grams; // default gram weight of one unit
  final List<String> keywords; // parser aliases
  final bool calibratable;

  /// units measured per-food (e.g. a spoon of rice vs a spoon of oil differ).
}

class ServingContext {
  const ServingContext(this.unit, this.grams);
  final ServingUnit unit;
  final double grams;
}

/// Portion estimate for display: value + optional ±range for uncertain data.
class Estimate {
  const Estimate(this.value, {this.low, this.high, this.confidence});
  final double value;
  final double? low;
  final double? high;
  final Confidence? confidence;

  bool get isRange => low != null && high != null && (high! - low!) > value * 0.08;

  String get displayFa {
    final r = value.round();
    if (isRange) {
      return '${low!.round()}–${high!.round()}';
    }
    return '$r';
  }
}

/// Oil level for stew/rice adjustment in the portion editor.
enum OilLevel { low, normal, high }
