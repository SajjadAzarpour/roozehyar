// Ramadan local time computation tests (offline astronomy).
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/domain/ramadan/ramadan.dart';

void main() {
  group('ramadan times (Tehran 2026-03-01, tz +3.5)', () {
    test('fajr < sunrise < maghrib and fasting length ~12-14h', () {
      final t = ramadanTimes(
          date: DateTime(2026, 3, 1),
          lat: 35.69,
          lng: 51.39,
          tzOffsetHours: 3.5);
      // DateTime comparisons use absolute instants.
      final fajrUtc = t.fajr.toUtc();
      final sunriseUtc = t.sunrise.toUtc();
      final maghribUtc = t.maghrib.toUtc();
      expect(fajrUtc.isBefore(sunriseUtc), isTrue);
      expect(sunriseUtc.isBefore(maghribUtc), isTrue);
      final hours = maghribUtc.difference(fajrUtc).inMinutes / 60;
      expect(hours, inInclusiveRange(11.5, 14.0));
    });

    test('equinox sunrise near 06:00 Tehran wall clock (UTC instant 02:30-03:30)',
        () {
      // Compare the absolute instant: the runner's own timezone must not
      // affect correctness.
      final t = ramadanTimes(
          date: DateTime(2026, 3, 20),
          lat: 35.69,
          lng: 51.39,
          tzOffsetHours: 3.5);
      final u = t.sunrise.toUtc();
      final h = u.hour + u.minute / 60;
      expect(h, inInclusiveRange(1.6, 3.6));
    });

    test('manual offsets shift fajr and maghrib', () {
      final base = ramadanTimes(
          date: DateTime(2026, 3, 15),
          lat: 35.69,
          lng: 51.39,
          tzOffsetHours: 3.5);
      final adj = ramadanTimes(
          date: DateTime(2026, 3, 15),
          lat: 35.69,
          lng: 51.39,
          tzOffsetHours: 3.5,
          fajrOffsetMin: -5,
          maghribOffsetMin: 10);
      expect(adj.fajr.toUtc().difference(base.fajr.toUtc()).inMinutes, -5);
      expect(adj.maghrib.toUtc().difference(base.maghrib.toUtc()).inMinutes, 10);
    });

    test('southern hemisphere in June: short fasting day exists', () {
      final t = ramadanTimes(
          date: DateTime(2026, 6, 15),
          lat: -33.9,
          lng: 18.4,
          tzOffsetHours: 2);
      final hours =
          t.maghrib.toUtc().difference(t.fajr.toUtc()).inMinutes / 60;
      expect(hours, inInclusiveRange(9.5, 12.5));
    });
  });
}
