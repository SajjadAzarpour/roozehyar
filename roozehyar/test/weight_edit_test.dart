// Weight history editing (spec screen 22): past entries can be corrected or
// removed; the profile weight follows only the most recent entry.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/jalali/jalali.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('rz_weight'));
  tearDown(() => tmp.deleteSync(recursive: true));

  Future<AppState> freshState() async {
    Store.dirOverride = tmp;
    return AppState.boot();
  }

  test('editing a past entry changes only that entry and leaves the profile',
      () async {
    final s = await freshState();
    final older = JalaliDate.today().addDays(-2).key;
    await s.editWeight(older, 80);
    await s.updateWeight(79.5);
    final profileBefore = s.data.profile.body.weightKg;

    await s.editWeight(older, 81.2);
    expect(
      s.data.weights.map((w) => '${w.dateKey}:${w.kg}'),
      contains('$older:81.2'),
    );
    expect(s.data.weights, hasLength(2));
    expect(s.data.profile.body.weightKg, profileBefore,
        reason: 'older edits must not move the profile');
  });

  test('editing the latest entry moves the profile weight with it', () async {
    final s = await freshState();
    await s.updateWeight(80);
    await s.editWeight(todayKey(), 78.4);
    expect(s.data.weights.last.kg, 78.4);
    expect(s.data.profile.body.weightKg, 78.4);
  });

  test('deleting the latest entry falls back to the new latest', () async {
    final s = await freshState();
    final older = JalaliDate.today().addDays(-2).key;
    await s.editWeight(older, 82);
    await s.updateWeight(80);
    await s.deleteWeight(todayKey());
    expect(s.data.weights, hasLength(1));
    expect(s.data.profile.body.weightKg, 82);
  });

  test('deleting an older entry leaves the profile alone', () async {
    final s = await freshState();
    final older = JalaliDate.today().addDays(-2).key;
    await s.updateWeight(80);
    await s.editWeight(older, 82);
    await s.deleteWeight(older);
    expect(s.data.weights, hasLength(1));
    expect(s.data.profile.body.weightKg, 80);
  });

  test('deleting the only entry clears history and survives reload',
      () async {
    final s = await freshState();
    await s.updateWeight(80);
    await s.deleteWeight(todayKey());
    expect(s.data.weights, isEmpty);

    final reloaded = await AppState.boot();
    expect(reloaded.data.weights, isEmpty);
    // Profile keeps its last known weight — never a crash or silent zero.
    expect(reloaded.data.profile.body.weightKg, isPositive);
  });
}
