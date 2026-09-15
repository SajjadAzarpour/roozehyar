/// Local Ramadan/fasting times via self-contained astronomical calculation.
/// Sun position uses the standard low-precision (Meeus-10) algorithm —
/// accurate to ~1 minute for these purposes. Fully offline; no API calls
/// (spec §2.8).
library;

import 'dart:math' as math;

class RamadanTimes {
  const RamadanTimes({
    required this.fajr, // اذان صبح
    required this.sunrise, // طلوع
    required this.maghrib, // غروب / افطار
    required this.midday, // ظهر شرعی
  });

  final DateTime fajr;
  final DateTime sunrise;
  final DateTime maghrib;
  final DateTime midday;

  Duration get fastingLength => maghrib.difference(fajr);
}

/// Methods: Tehran (17.7°), Karachi (18°), MWL (18°), ISNA (15°), Egypt (19.5).
enum PrayerMethod {
  tehran('تهران (۱۷٫۷°)', 17.7),
  karachi('کراچی (۱۸°)', 18.0),
  mwl('اسلامی جهان (۱۸°)', 18.0),
  isna('امریکا (۱۵°)', 15.0),
  egypt('مصر (۱۹٫۵°)', 19.5);

  const PrayerMethod(this.labelFa, this.fajrAngle);
  final String labelFa;
  final double fajrAngle;
}

/// Compute fasting/prayer times for local [date] at [lat]/[lng] with UTC
/// offset [tzOffsetHours]. Manual adjustment minutes shift fajr/maghrib.
RamadanTimes ramadanTimes({
  required DateTime date,
  required double lat,
  required double lng,
  required double tzOffsetHours,
  PrayerMethod method = PrayerMethod.tehran,
  int fajrOffsetMin = 0,
  int maghribOffsetMin = 0,
}) {
  // Julian day at 0h UT.
  final jd = _julianDay(date.year, date.month, date.day) + 0.5 -
          (tzOffsetHours) / 24; // local midnight expressed in UT
  final n = jd - 2451545.0;

  // Sun's ecliptic longitude, RA, declination (Meeus low precision).
  final l = (280.460 + 0.9856474 * n) % 360.0;
  final g = ((357.528 + 0.9856003 * n) % 360.0) * math.pi / 180;
  final lambda = (l + 1.915 * math.sin(g) + 0.020 * math.sin(2 * g)) *
      math.pi /
      180;
  final eps = (23.439 - 0.0000004 * n) * math.pi / 180;
  final alpha = math
      .atan2(math.cos(eps) * math.sin(lambda), math.cos(lambda)); // radians
  final decl = math.asin(math.sin(eps) * math.sin(lambda));
  final raHours = (alpha * 12 / math.pi + 24) % 24;

  // Equation of time.
  final eot = (l - raHours * 15 + 360) % 360;
  final eotHours = (eot > 180 ? eot - 360 : eot) / 15.0;

  // Local solar noon (clock hours, local).
  final transitClock = 12.0 - lng / 15.0 + tzOffsetHours - eotHours;
  // Ensure within the local day.
  var tNoon = transitClock;
  if (tNoon < 0) tNoon += 24;
  if (tNoon >= 24) tNoon -= 24;

  // Hour angle for a given altitude (degrees below horizon as negative alt).
  double hourAngleDeg(double altDeg) {
    final a = altDeg * math.pi / 180;
    final latR = lat * math.pi / 180;
    final cosH =
        (math.sin(a) - math.sin(latR) * math.sin(decl)) /
            (math.cos(latR) * math.cos(decl));
    final clamped = cosH.clamp(-1.0, 1.0);
    return math.acos(clamped) * 180 / math.pi;
  }


  DateTime at(double clockHoursLocal, {int offsetMin = 0}) {
    final dayStartUtc =
        DateTime.utc(date.year, date.month, date.day, 0, 0)
            .subtract(Duration(minutes: (tzOffsetHours * 60).round()));
    return dayStartUtc.add(Duration(minutes: (clockHoursLocal * 60).round() + offsetMin))
        .toLocal(); // return local wall-clock DateTime
  }

  double deltaHoursFor(double altDeg) =>
      hourAngleDeg(altDeg) * 4 / 60.0; // 1 deg = 4 min

  final sunrise = at(tNoon - deltaHoursFor(-0.833));
  final maghrib = at(tNoon + deltaHoursFor(-0.833), offsetMin: maghribOffsetMin);
  final fajr = at(tNoon - deltaHoursFor(-method.fajrAngle), offsetMin: fajrOffsetMin);
  final midday = at(tNoon);

  return RamadanTimes(fajr: fajr, sunrise: sunrise, maghrib: maghrib, midday: midday);
}

double _julianDay(int y, int m, int d) {
  if (m <= 2) {
    y -= 1;
    m += 12;
  }
  final a = (y / 100).floor();
  final b = 2 - a + (a / 4).floor();
  return (365.25 * (y + 4716)).floor() +
      (30.6001 * (m + 1)).floor() +
      d +
      b -
      1524.5;
}
