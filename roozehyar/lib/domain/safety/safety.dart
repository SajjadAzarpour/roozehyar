/// Health & safety screening (spec §6). Deterministic flagging — flagged users
/// never receive an automatic aggressive plan; safe tracking remains available.
library;

import '../nutrition/nutrition_engine.dart';

enum HealthFlag {
  under18('زیر ۱۸ سال'),
  pregnant('بارداری یا شیردهی'),
  eatingDisorder('اختلال خوردن (فعال یا سابقه)'),
  type1Diabetes('دیابت نوع ۱'),
  glucoseMeds('مصرف داروی کنترل قند خون (انسولین/متفورمین و...)'),
  kidneyLiver('بیماری کلیه یا کبد'),
  underweight('کمبود وزن'),
  recentSurgery('جراحی اخیر'),
  none('هیچ‌کدام');

  const HealthFlag(this.labelFa);
  final String labelFa;
}

class ScreeningAnswers {
  const ScreeningAnswers({
    required this.flags,
  });
  final Set<HealthFlag> flags;

  bool get hasRisk => flags.any((f) => f != HealthFlag.none);

  /// Aggressive modes blocked for flagged users: keto + fasting >=16h.
  bool get blockAggressivePlans => hasRisk;

  bool allowsMode(AppMode mode) {
    if (!hasRisk) return true;
    return mode == AppMode.caloriesOnly || mode == AppMode.fastingOnly;
  }

  double maxSafeFastHours() => hasRisk ? 14 : 20;

  static const generalNoticeFa =
      'این برنامه جایگزین پزشک یا متخصص تغذیه نیست.';
  static const diabetesNoticeFa =
      'اگر داروی کنترل قند خون مصرف می‌کنید، پیش از شروع فستینگ یا کیتو با پزشک مشورت کنید.';
  static const emergencyContentFreeFa =
      'محتوای اورژانسی و ایمنی همیشه در دسترس و رایگان است.';

  String get explanationFa {
    if (!hasRisk) return 'بر اساس پاسخ‌ها، محدودیت خاصی برای برنامه شما وجود ندارد.';
    return 'برخی پاسخ‌های شما نشان می‌دهد که برنامه‌های خودکار کاهنده یا '
        'کیتو/فست طولانی برای شما مناسب نیست. فقط ثبت غذا و پیگیری ملایم '
        'فعال است. پیش از هر تغییری با پزشک یا متخصص تغذیه مشورت کنید.';
  }
}

/// Versioned safety copy displayed across screens (spec §6).
class SafetyCopy {
  static const notice =
      'این برنامه جایگزین پزشک یا متخصص تغذیه نیست.';
}

/// BMI-based underweight flag helper.
bool isUnderweight(BodyProfile p) => p.bmi < 18.5;
