/// Display formatting helpers (Persian digits option, grams, kcal, minutes).
library;

import 'persian/fa.dart';

class Fmt {
  /// Toggled from settings; false → Latin digits.
  static bool persianDigits = true;

  static String n(Object v) => Fa.toPersianDigits('$v');

  static String num(String s) => persianDigits ? Fa.toPersianDigits(s) : s;

  static String kcal(double v) =>
      "${num('${v.round()}')} کیلوکالری";

  static String grams(double v) {
    if (v >= 1000) {
      return num('${(v / 1000).toStringAsFixed(1)} کیلوگرم');
    }
    return num('${v.round()} گرم');
  }

  static String macroGrams(double v) => num('${v.round()}گ');

  /// HH:MM:SS with digit preference.
  static String clock(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    final t = h > 0
        ? '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
        : '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    return num(t);
  }

  /// "۱۲ ساعت و ۳۴ دقیقه"
  static String durationFa(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (h == 0) return '${num('$m')} دقیقه';
    if (m == 0) return '${num('$h')} ساعت';
    return '${num('$h')} ساعت و ${num('$m')} دقیقه';
  }

  static String timeOfDay(DateTime t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return num('$h:$m');
  }
}
