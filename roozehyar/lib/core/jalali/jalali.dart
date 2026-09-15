/// Pure-Dart Jalali (Persian/Shamsi) calendar.
/// Faithful port of the canonical `jalaali-js` 33-year-cycle algorithm
/// (jalCal / j2d / d2j / g2d / d2g), so conversions match the official
/// Iranian calendar for years -61..3177. Fully offline & deterministic.
library;

import '../persian/fa.dart';

int _div(int a, int b) => a ~/ b; // inputs chosen so truncation == floor here
int _mod(int a, int b) => a - _div(a, b) * b;

class JalaliDate implements Comparable<JalaliDate> {
  const JalaliDate(this.year, this.month, this.day);

  final int year; // Jalali year (e.g. 1405)
  final int month; // 1..12
  final int day; // 1..31

  static const months = <String>[
    'فروردین', 'اردیبهشت', 'خرداد', 'تیر', 'مرداد', 'شهریور',
    'مهر', 'آبان', 'آذر', 'دی', 'بهمن', 'اسفند',
  ];

  /// Weekday names starting Saturday (Iranian week).
  static const weekDays = <String>[
    'شنبه', 'یکشنبه', 'دوشنبه', 'سه‌شنبه', 'چهارشنبه', 'پنجشنبه', 'جمعه',
  ];

  static const _breaks = <int>[
    -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181, 1210,
    1635, 2060, 2097, 2192, 2262, 2324, 2394, 2456, 3178,
  ];

  /// jalCal: leap offset, Gregorian year of Norooz, March day of 1 Farvardin.
  static (int leap, int gy, int march) _jalCal(int jy) {
    var bl = _breaks.length;
    var gy = jy + 621;
    var leapJ = -14;
    var jp = _breaks[0];
    var jump = 0;
    var n = 0;
    for (var i = 1; i < bl; i++) {
      final jm = _breaks[i];
      jump = jm - jp;
      if (jy < jm) break;
      leapJ = leapJ + _div(jump, 33) * 8 + _div(_mod(jump, 33), 4);
      jp = jm;
    }
    n = jy - jp;
    leapJ = leapJ + _div(n, 33) * 8 + _div(_mod(n, 33) + 3, 4);
    if (_mod(jump, 33) == 4 && jump - n == 4) leapJ += 1;
    final leapG = _div(gy, 4) - _div((_div(gy, 100) + 1) * 3, 4) - 150;
    final march = 20 + leapJ - leapG;
    if (jump - n < 6) n = n - jump + _div(jump + 4, 33) * 33;
    var leap = _mod(_mod(n + 1, 33) - 1, 4);
    if (leap == -1) leap = 4;
    return (leap, gy, march);
  }

  static bool isLeapYear(int jy) => _jalCal(jy).$1 == 0;

  static int daysInMonth(int jy, int jm) {
    if (jm <= 6) return 31;
    if (jm <= 11) return 30;
    return isLeapYear(jy) ? 30 : 29;
  }

  static int daysInYear(int jy) {
    var d = 0;
    for (var m = 1; m <= 12; m++) {
      d += daysInMonth(jy, m);
    }
    return d;
  }

  /// Days since 0000-03-01 proleptic Julian Day Number (as in jalaali-js).
  static int _g2d(int gy, int gm, int gd) {
    var d = _div((gy + _div(gm - 8, 6) + 100100) * 1461, 4) +
        _div(153 * _mod(gm + 9, 12) + 2, 5) +
        gd -
        34840408;
    d = d - _div(_div(gy + 100100 + _div(gm - 8, 6), 100) * 3, 4) + 752;
    return d;
  }

  static (int, int, int) _d2g(int jdn) {
    var j = 4 * jdn + 139361631;
    j = j + _div(_div(4 * jdn + 183187720, 146097) * 3, 4) * 4 - 3908;
    final i = _div(_mod(j, 1461), 4) * 5 + 308;
    final gd = _div(_mod(i, 153), 5) + 1;
    final gm = _mod(_div(i, 153), 12) + 1;
    final gy = _div(j, 1461) - 100100 + _div(8 - gm, 6);
    return (gy, gm, gd);
  }

  static int j2d(JalaliDate j) {
    final r = _jalCal(j.year);
    return _g2d(r.$2, 3, r.$3) +
        (j.month - 1) * 31 -
        _div(j.month, 7) * (j.month - 7) +
        j.day -
        1;
  }

  static JalaliDate d2j(int jdn) {
    final g = _d2g(jdn);
    var jy = g.$1 - 621;
    final r = _jalCal(jy);
    final jdn1f = _g2d(g.$1, 3, r.$3);
    int jd, jm;
    var k = jdn - jdn1f;
    if (k >= 0) {
      if (k <= 185) {
        jm = 1 + _div(k, 31);
        jd = _mod(k, 31) + 1;
        return JalaliDate(jy, jm, jd);
      } else {
        k -= 186;
      }
    } else {
      jy -= 1;
      k += 179;
      if (k == 179) return JalaliDate(jy, 12, 30);
    }
    jm = 7 + _div(k, 30);
    jd = _mod(k, 30) + 1;
    return JalaliDate(jy, jm, jd);
  }

  static JalaliDate fromGregorian(DateTime g) =>
      d2j(_g2d(g.year, g.month, g.day));

  static DateTime toGregorianDate(JalaliDate j) {
    final g = _d2g(j2d(j));
    return DateTime(g.$1, g.$2, g.$3);
  }

  static JalaliDate today() => fromGregorian(DateTime.now());

  static JalaliDate fromKey(String k) {
    final p = k.split('-').map(int.parse).toList();
    return JalaliDate(p[0], p[1], p[2]);
  }

  /// Shift by [n] days.
  JalaliDate addDays(int n) => JalaliDate.d2j(JalaliDate.j2d(this) + n);

  JalaliDate addYears(int n) =>
      JalaliDate(year + n, month, day.clamp(1, JalaliDate.daysInMonth(year + n, month)));

  /// Ordinal (days since epoch JDN 0) for cheap comparisons/arithmetic.
  int get epochDay => j2d(this);

  static JalaliDate fromEpochDay(int d) => d2j(d);

  /// Index into [weekDays]: Saturday=0 ... Friday=6.
  int get weekday {
    // 2024-03-20 (1 Farvardin 1403) was a Wednesday = چهارشنبه = 4 in the
    // Saturday-first list [شنبه یکشنبه دوشنبه سه‌شنبه چهارشنبه پنجشنبه جمعه].
    final anchor = JalaliDate(1403, 1, 1).epochDay;
    return ((epochDay - anchor) % 7 + 7 + 4) % 7;
  }

  String get weekdayName => weekDays[weekday];
  String get monthName => months[month - 1];

  static JalaliDate fromDateTime(DateTime d) =>
      fromGregorian(DateTime(d.year, d.month, d.day));

  /// Persian long display: «جمعه ۲۴ شهریور ۱۴۰۵».
  String get longFa =>
      '$weekdayName ${Fa.toPersianDigits('$day')} $monthName '
      '${Fa.toPersianDigits('$year')}';

  /// «۱۴۰۵/۰۶/۲۴»
  String get shortFa =>
      '${Fa.toPersianDigits(year.toString())}/'
      '${Fa.toPersianDigits(month.toString().padLeft(2, '0'))}/'
      '${Fa.toPersianDigits(day.toString().padLeft(2, '0'))}';

  /// Stable storage key "YYYY-MM-DD".
  String get key =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  bool get isToday => this == JalaliDate.today();

  JalaliDate get saturdayOfWeek => addDays(-weekday);

  /// The 7-day period (Sat..Fri) containing this date as keys.
  List<String> get weekKeys =>
      List.generate(7, (i) => saturdayOfWeek.addDays(i).key);

  @override
  int compareTo(JalaliDate other) => epochDay.compareTo(other.epochDay);

  @override
  bool operator ==(Object other) =>
      other is JalaliDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => key;
}
