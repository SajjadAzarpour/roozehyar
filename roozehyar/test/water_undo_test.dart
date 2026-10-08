import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/gamification/gamification.dart';
import 'package:roozehyar/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  final states = <AppState>[];

  setUp(() {
    temp = Directory.systemTemp.createTempSync('rz_water_undo');
    Store.dirOverride = temp;
  });
  tearDown(() {
    for (final state in states) {
      state.dispose();
    }
    states.clear();
    Store.dirOverride = null;
    temp.deleteSync(recursive: true);
  });

  Future<AppState> boot() async {
    final state = await AppState.boot();
    states.add(state);
    return state;
  }

  test('undo removes its own entry when later identical logs exist', () async {
    final state = await boot();
    final first = (await state.addWaterWithUndo(250))!;
    final later = (await state.addWaterWithUndo(250))!;
    await state.addWater(500);

    expect(await state.undoWater(first), isTrue);
    expect(state.data.waterFor(todayKey()), 750);
    expect(state.data.water, contains(later));
    expect(state.data.water.any((entry) => identical(entry, first)), isFalse);
    expect(await state.undoWater(first), isFalse);
    expect(state.data.waterFor(todayKey()), 750);

    final reloaded = await boot();
    expect(reloaded.data.waterFor(todayKey()), 750);
  });

  test('an equal-valued or stale token cannot erase another log', () async {
    final state = await boot();
    final entry = (await state.addWaterWithUndo(250))!;
    expect(
      await state.undoWater(WaterEntry(dateKey: entry.dateKey, ml: entry.ml)),
      isFalse,
    );
    final reloaded = await boot();
    expect(await reloaded.undoWater(entry), isFalse);
    expect(reloaded.data.waterFor(todayKey()), 250);
  });

  test('nonpositive additions create no entry, token, or XP', () async {
    final state = await boot();
    expect(await state.addWaterWithUndo(0), isNull);
    expect(await state.addWaterWithUndo(-250), isNull);
    await state.addWater(-500);
    expect(state.data.water, isEmpty);
    expect(state.xp, 0);
  });

  test(
    'concurrent logs and repeated undo preserve unrelated entries',
    () async {
      final state = await boot();
      final entries = await Future.wait([
        state.addWaterWithUndo(250),
        state.addWaterWithUndo(250),
        state.addWaterWithUndo(500),
      ]);
      final undoResults = await Future.wait([
        state.undoWater(entries[1]!),
        state.undoWater(entries[1]!),
      ]);
      expect(undoResults, [true, false]);
      expect(state.data.waterFor(todayKey()), 750);
      expect(state.data.water, containsAll([entries[0], entries[2]]));
      final reloaded = await boot();
      expect(reloaded.data.waterFor(todayKey()), 750);
    },
  );

  test('undo and re-add cannot repeatedly earn daily water goal XP', () async {
    final state = await boot();
    final goal = state.targets.waterMl.ceil();
    await state.addWater(goal - 250);
    expect(state.xp, 0);
    final crossing = (await state.addWaterWithUndo(250))!;
    final awarded = xpRules['water_goal']!.xp;
    expect(state.xp, awarded);

    expect(await state.undoWater(crossing), isTrue);
    expect(state.data.waterFor(todayKey()), goal - 250);
    await state.addWater(250);
    expect(state.xp, awarded);

    final reloaded = await boot();
    final last = reloaded.data.water.last;
    expect(await reloaded.undoWater(last), isTrue);
    await reloaded.addWater(250);
    expect(reloaded.xp, awarded);
  });

  test('daily water goal claim survives undo of the entire goal log', () async {
    final state = await boot();
    final entry = (await state.addWaterWithUndo(state.targets.waterMl.ceil()))!;
    final awarded = state.xp;
    expect(await state.undoWater(entry), isTrue);
    expect(state.data.waterFor(todayKey()), 0);
    expect(state.data.waterGoalClaimedDays, contains(todayKey()));

    final reloaded = await boot();
    expect(reloaded.data.water, isEmpty);
    await reloaded.addWater(reloaded.targets.waterMl.ceil());
    expect(reloaded.xp, awarded);
  });

  test(
    'a legacy goal log is treated as already rewarded during undo',
    () async {
      final state = await boot();
      final entry = WaterEntry(
        dateKey: todayKey(),
        ml: state.targets.waterMl.ceil(),
      );
      state.data = state.data.copyWith(
        water: [entry],
        xp: xpRules['water_goal']!.xp,
      );
      expect(await state.undoWater(entry), isTrue);
      await state.addWater(state.targets.waterMl.ceil());
      expect(state.xp, xpRules['water_goal']!.xp);
    },
  );

  test('older award claims do not prevent earning todays goal', () async {
    final state = await boot();
    state.data = state.data.copyWith(waterGoalClaimedDays: {'1405-01-01'});
    await state.addWater(state.targets.waterMl.ceil());
    expect(state.xp, xpRules['water_goal']!.xp);
    expect(
      state.data.waterGoalClaimedDays,
      containsAll(['1405-01-01', todayKey()]),
    );
  });

  test('older saved data without award claims remains readable', () {
    final json = AppData.initial().toJson()..remove('waterGoalClaimedDays');
    final restored = AppData.fromJson(json);
    expect(restored.waterGoalClaimedDays, isEmpty);
    expect(restored.water, isEmpty);
    json['waterGoalClaimedDays'] = null;
    expect(AppData.fromJson(json).waterGoalClaimedDays, isEmpty);
    json['waterGoalClaimedDays'] = ['1405-01-01', null, 42, '1405-01-01'];
    expect(AppData.fromJson(json).waterGoalClaimedDays, {'1405-01-01'});
  });

  test('concurrent goal crossings award water XP only once', () async {
    final state = await boot();
    final goal = state.targets.waterMl.ceil();
    await Future.wait([
      state.addWaterWithUndo(goal),
      state.addWaterWithUndo(goal),
    ]);
    expect(state.data.waterFor(todayKey()), goal * 2);
    expect(state.xp, xpRules['water_goal']!.xp);
    final reloaded = await boot();
    expect(reloaded.xp, xpRules['water_goal']!.xp);
  });

  test(
    'erasing app data clears daily goal claims and stale undo tokens',
    () async {
      final state = await boot();
      final entry = (await state.addWaterWithUndo(
        state.targets.waterMl.ceil(),
      ))!;
      await state.eraseEverything();
      expect(state.data.waterGoalClaimedDays, isEmpty);
      expect(await state.undoWater(entry), isFalse);
      final reloaded = await boot();
      expect(reloaded.data.waterGoalClaimedDays, isEmpty);
      expect(reloaded.xp, 0);
    },
  );

  test(
    'failed logging rolls back its goal reward and can be retried',
    () async {
      final state = await boot();
      final blocker = Directory('${temp.path}/roozehyar.data.v1.json')
        ..createSync();
      await expectLater(
        state.addWaterWithUndo(state.targets.waterMl.ceil()),
        throwsA(isA<FileSystemException>()),
      );
      expect(state.data.water, isEmpty);
      expect(state.data.waterGoalClaimedDays, isEmpty);
      expect(state.xp, 0);

      blocker.deleteSync();
      final entry = await state.addWaterWithUndo(state.targets.waterMl.ceil());
      expect(entry, isNotNull);
      expect(state.xp, xpRules['water_goal']!.xp);
      final reloaded = await boot();
      expect(reloaded.data.waterFor(todayKey()), state.targets.waterMl.ceil());
    },
  );

  test('failed undo restores its entry and permits retry', () async {
    final state = await boot();
    final entry = (await state.addWaterWithUndo(250))!;
    File('${temp.path}/roozehyar.data.v1.json').deleteSync();
    final blocker = Directory('${temp.path}/roozehyar.data.v1.json')
      ..createSync();
    await expectLater(
      state.undoWater(entry),
      throwsA(isA<FileSystemException>()),
    );
    expect(state.data.water, [entry]);
    expect(state.data.waterGoalClaimedDays, isEmpty);

    blocker.deleteSync();
    expect(await state.undoWater(entry), isTrue);
    final reloaded = await boot();
    expect(reloaded.data.waterFor(todayKey()), 0);
  });

  test('failed logging preserves unrelated concurrent state changes', () async {
    final state = await boot();
    Directory('${temp.path}/roozehyar.data.v1.json').createSync();
    final failedWater = state.addWaterWithUndo(state.targets.waterMl.ceil());
    // Enter the queued hydration mutation, then simulate another state
    // action's synchronous delta while its file write remains in flight.
    await Future<void>.value();
    expect(state.data.water, isNotEmpty);
    state.data = state.data.copyWith(
      darkMode: true,
      lessonsRead: 1,
      xp: state.xp + xpRules['lesson_done']!.xp,
    );
    await expectLater(failedWater, throwsA(isA<FileSystemException>()));
    expect(state.data.water, isEmpty);
    expect(state.data.waterGoalClaimedDays, isEmpty);
    expect(state.data.darkMode, isTrue);
    expect(state.data.lessonsRead, 1);
    expect(state.xp, xpRules['lesson_done']!.xp);
  });
}
