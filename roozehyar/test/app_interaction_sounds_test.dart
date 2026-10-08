import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/app_sounds.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/domain/fasting/fasting.dart';
import 'package:roozehyar/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ir.roozehyar/sounds');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final played = <({String cue, AppData? persisted})>[];
  late Directory directory;
  AppState? state;

  Future<void> flushAudio() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  Future<void> armSounds({bool enabled = true}) async {
    AppSounds.instance.detach();
    await flushAudio();
    AppSounds.instance.attach(enabled: enabled);
    await flushAudio();
    played.clear();
  }

  Future<AppState> boot() async {
    final app = await AppState.boot();
    state = app;
    return app;
  }

  Directory blockDataSave() {
    final file = File('${directory.path}/roozehyar.data.v1.json');
    if (file.existsSync()) file.deleteSync();
    return Directory(file.path)..createSync();
  }

  UserRecipe recipe() => UserRecipe(
    uid: 'calm-recipe',
    nameFa: 'دستور آزمایشی',
    ingredients: const [],
    finalCookedWeight: 400,
    servings: 2,
  );

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('fastino_action_sounds_');
    Store.dirOverride = directory;
    state = null;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'prepare') return true;
      if (call.method == 'play') {
        // Observe the disk state at playback, not only the in-memory mutation.
        final dataFile = File('${directory.path}/roozehyar.data.v1.json');
        final persisted = dataFile.existsSync()
            ? AppData.fromJson(
                jsonDecode(dataFile.readAsStringSync()) as Map<String, dynamic>,
              )
            : null;
        played.add((
          cue: (call.arguments as Map)['cue'] as String,
          persisted: persisted,
        ));
        return true;
      }
      return null;
    });
    await armSounds();
  });

  tearDown(() async {
    AppSounds.instance.detach();
    await flushAudio();
    final app = state;
    if (app != null) {
      app.dispose();
      await app.subscription.flush();
    }
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
    Store.dirOverride = null;
    directory.deleteSync(recursive: true);
  });

  test('boot and state hydration do not duplicate the UI water cue', () async {
    final app = await boot();
    await flushAudio();
    expect(played, isEmpty);
    await app.addWater(250);
    await flushAudio();
    expect(played, isEmpty);
    expect((await Store().load()).waterFor(todayKey()), 250);
  });

  test(
    'fasting start plays after persistence and not for a repeated start',
    () async {
      final app = await boot();
      await app.startFast(targetHoursOverride: 12);
      await flushAudio();
      expect(played.map((event) => event.cue), ['fastingStart']);
      expect(played.single.persisted!.sessions?.status, SessionStatus.running);
      await app.startFast(targetHoursOverride: 12);
      await flushAudio();
      expect(played, hasLength(1));
    },
  );

  test(
    'failed fasting persistence never announces a successful start',
    () async {
      final app = await boot();
      blockDataSave();
      await expectLater(app.startFast(), throwsA(isA<FileSystemException>()));
      await flushAudio();
      expect(played, isEmpty);
    },
  );

  test(
    'completed fasting uses its distinct persisted completion cue',
    () async {
      final app = await boot();
      app.data = app.data.copyWith(
        sessions: FastingSession(
          id: 'completed-fast',
          scheduleId: '16x8',
          targetHours: 12,
          startedAtUtc: DateTime.now().toUtc().subtract(
            const Duration(hours: 13),
          ),
        ),
      );
      await app.stopFast();
      await flushAudio();
      expect(played.map((event) => event.cue), ['fastingComplete']);
      expect(played.single.persisted!.sessions, isNull);
      expect(played.single.persisted!.history.single.completed, isTrue);
    },
  );

  test(
    'ending fasting early acknowledges the save without a completion cue',
    () async {
      final app = await boot();
      app.data = app.data.copyWith(
        sessions: FastingSession(
          id: 'early-fast',
          scheduleId: '16x8',
          targetHours: 12,
          startedAtUtc: DateTime.now().toUtc().subtract(
            const Duration(hours: 1),
          ),
        ),
      );
      await app.stopFast(endedEarly: true);
      await flushAudio();
      expect(played.map((event) => event.cue), ['dismiss']);
      expect(played.single.persisted!.history.single.completed, isFalse);
    },
  );

  test('water undo sounds once after its own persisted deletion', () async {
    final app = await boot();
    final entry = (await app.addWaterWithUndo(250))!;
    expect(await app.undoWater(entry), isTrue);
    await flushAudio();
    expect(played.map((event) => event.cue), ['undo']);
    expect(played.single.persisted!.water, isEmpty);
    expect(await app.undoWater(entry), isFalse);
    await flushAudio();
    expect(played, hasLength(1));
  });

  test('failed water undo stays silent and retains its entry', () async {
    final app = await boot();
    final entry = (await app.addWaterWithUndo(250))!;
    blockDataSave();
    await expectLater(
      app.undoWater(entry),
      throwsA(isA<FileSystemException>()),
    );
    await flushAudio();
    expect(played, isEmpty);
    expect(app.data.water, [entry]);
  });

  test('recipe save confirms the persisted recipe', () async {
    final app = await boot();
    await app.saveRecipe(recipe());
    await flushAudio();
    expect(played.map((event) => event.cue), ['success']);
    expect(played.single.persisted!.recipes.single.uid, 'calm-recipe');
  });

  test('failed recipe save never plays a success confirmation', () async {
    final app = await boot();
    blockDataSave();
    await expectLater(
      app.saveRecipe(recipe()),
      throwsA(isA<FileSystemException>()),
    );
    await flushAudio();
    expect(played, isEmpty);
  });

  test(
    'lesson completion is confirmed once after its progress is saved',
    () async {
      final app = await boot();
      await app.markLessonRead(1);
      await flushAudio();
      expect(played.map((event) => event.cue), ['success']);
      expect(played.single.persisted!.lessonsRead, 1);
      await app.markLessonRead(1);
      await flushAudio();
      expect(played, hasLength(1));
    },
  );

  test(
    'an unlocked cosmetic selection sounds, unchanged and locked ones do not',
    () async {
      final app = await boot();
      app.data = app.data.copyWith(xp: 150);
      await app.setTimerTheme('timer-emerald');
      await flushAudio();
      expect(played.map((event) => event.cue), ['favorite']);
      expect(played.single.persisted!.activeTimerThemeId, 'timer-emerald');
      await app.setTimerTheme('timer-emerald');
      await app.setTimerTheme('timer-talaee');
      await flushAudio();
      expect(played, hasLength(1));
    },
  );

  test('shopping checks emit their persisted on and off state once', () async {
    final app = await boot();
    await app.setShoppingChecked('ingredient', true);
    await flushAudio();
    expect(played.map((event) => event.cue), ['toggleOn']);
    expect(played.single.persisted!.shoppingChecked['ingredient'], isTrue);
    await app.setShoppingChecked('ingredient', true);
    await flushAudio();
    expect(played, hasLength(1));
    await armSounds();
    await app.setShoppingChecked('ingredient', false);
    await flushAudio();
    expect(played.map((event) => event.cue), ['toggleOff']);
    expect(played.single.persisted!.shoppingChecked, isEmpty);
  });

  test('muted and background saves remain silent', () async {
    final app = await boot();
    await app.setSoundEnabled(false);
    await app.saveRecipe(recipe());
    await flushAudio();
    expect(played, isEmpty);
    expect((await Store().load()).recipes.single.uid, 'calm-recipe');
    await app.setSoundEnabled(true);
    await armSounds();
    AppSounds.instance.didChangeAppLifecycleState(AppLifecycleState.paused);
    await app.markLessonRead(1);
    await flushAudio();
    expect(played, isEmpty);
    expect((await Store().load()).lessonsRead, 1);
  });
}
