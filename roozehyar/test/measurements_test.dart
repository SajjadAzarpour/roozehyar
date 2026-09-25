// Body-measurement persistence (spec screen 23): same-day upsert instead of
// duplicate rows, chronological ordering, latest-value accessor.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('rz_meas'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<AppState> freshState() async {
    Store.dirOverride = tmp;
    return AppState.boot();
  }

  test('re-saving today replaces the earlier entry instead of stacking',
      () async {
    final s = await freshState();
    await s.addMeasurement(
      BodyMeasurement(dateKey: todayKey(), waistCm: 90, hipCm: 100),
    );
    await s.addMeasurement(
      BodyMeasurement(dateKey: todayKey(), waistCm: 89, hipCm: 100),
    );
    expect(s.data.measurements, hasLength(1));
    expect(s.latestMeasurement!.waistCm, 89);
  });

  test('history sorts by Jalali date across days and survives reload',
      () async {
    final s = await freshState();
    await s.addMeasurement(BodyMeasurement(dateKey: '1405-07-02', waistCm: 92));
    await s.addMeasurement(BodyMeasurement(dateKey: '1405-07-01', waistCm: 93));
    await s.addMeasurement(
      BodyMeasurement(dateKey: todayKey(), waistCm: 90),
    );
    expect(
      s.measurementsSorted.map((m) => m.dateKey).toList(),
      orderedEquals([
        '1405-07-01',
        '1405-07-02',
        todayKey(),
      ]),
    );

    final reloaded = await AppState.boot();
    expect(reloaded.measurementsSorted, hasLength(3));
    expect(reloaded.latestMeasurement!.dateKey, todayKey());
  });
}
