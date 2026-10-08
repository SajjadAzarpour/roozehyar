import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/core/app_music.dart';
import 'package:roozehyar/core/app_sounds.dart';
import 'package:roozehyar/core/ui/theme.dart';
import 'package:roozehyar/data/models.dart';
import 'package:roozehyar/data/store.dart';
import 'package:roozehyar/state/app_state.dart';
import 'package:roozehyar/ui/screens/settings_screen.dart';
import 'package:roozehyar/ui/widgets/common.dart';

class _JsonBundle extends CachingAssetBundle {
  _JsonBundle(this.json);
  final Object json;
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(jsonEncode(json))));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test.roozehyar/audio');
  final calls = <MethodCall>[];
  final disposals = <void Function()>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const tracks = [
    MusicTrack(
      id: 'calm_01',
      titleFa: 'باغ آرام',
      asset: 'assets/audio/music/calm_01.ogg',
    ),
    MusicTrack(
      id: 'calm_02',
      titleFa: 'نور صبح',
      asset: 'assets/audio/music/calm_02.ogg',
    ),
  ];

  Future<void> flush() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return ['prepare', 'play', 'playMusic'].contains(call.method)
          ? true
          : null;
    });
  });
  tearDown(() async {
    for (final dispose in disposals.reversed) {
      dispose();
    }
    disposals.clear();
    await flush();
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });
  AppSounds sounds({DateTime Function()? clock}) {
    final result = AppSounds(channel: channel, clock: clock);
    disposals.add(result.detach);
    return result;
  }

  AppMusic music({Future<List<MusicTrack>> Function()? catalog}) {
    final result = AppMusic(
      channel: channel,
      tracks: catalog ?? () async => tracks,
    );
    disposals.add(() {
      result.detach();
      result.dispose();
    });
    return result;
  }

  test(
    'default launch starts one quiet track without an interaction cue',
    () async {
      final preferences = AppData.initial();
      sounds().attach(enabled: true);
      music().attach(
        enabled: preferences.musicEnabled,
        trackId: preferences.musicTrackId,
        volume: preferences.musicVolume,
      );
      await flush();
      expect(calls.where((call) => call.method == 'prepare'), hasLength(1));
      expect(calls.where((call) => call.method == 'play'), isEmpty);
      final playback = calls.where((call) => call.method == 'playMusic').single;
      expect((playback.arguments as Map)['asset'], tracks.first.asset);
      expect((playback.arguments as Map)['volume'], 0.12);
    },
  );
  test('an explicit saved mute stays silent on launch and resume', () async {
    final preferences = AppData.fromJson(
      AppData.initial().copyWith(musicEnabled: false).toJson(),
    );
    final player = music()
      ..attach(
        enabled: preferences.musicEnabled,
        trackId: preferences.musicTrackId,
        volume: preferences.musicVolume,
      );
    await flush();
    player.didChangeAppLifecycleState(AppLifecycleState.paused);
    player.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await flush();
    expect(calls.where((call) => call.method == 'playMusic'), isEmpty);
    expect(player.status, MusicStatus.off);
  });
  test('rapid cues are discarded and confirmation can replace a tap', () async {
    var now = DateTime(2026);
    final player = sounds(clock: () => now)..attach(enabled: true);
    await flush();
    expect(await player.play(UiSound.selection), isTrue);
    expect(await player.play(UiSound.selection), isFalse);
    expect(await player.play(UiSound.water), isTrue);
    expect(await player.play(UiSound.selection), isFalse);
    expect(await player.play(UiSound.success), isTrue);
    expect(await player.play(UiSound.water), isFalse);
    now = now.add(const Duration(seconds: 1));
    expect(await player.play(UiSound.selection), isTrue);
    expect(calls.where((call) => call.method == 'play'), hasLength(4));
    expect(
      (calls.firstWhere((call) => call.method == 'play').arguments
          as Map)['volume'],
      0.18,
    );
  });
  test('muted/background effects stop without replaying on return', () async {
    final player = sounds()..attach(enabled: true);
    await flush();
    player.configure(enabled: false);
    expect(await player.play(UiSound.success), isFalse);
    player.configure(enabled: true);
    await flush();
    player.didChangeAppLifecycleState(AppLifecycleState.paused);
    expect(await player.play(UiSound.water), isFalse);
    player.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await flush();
    expect(calls.where((call) => call.method == 'play'), isEmpty);
    expect(calls.where((call) => call.method == 'stop'), hasLength(2));
  });
  test(
    'expanded cue bank stays quiet until requested and respects mute',
    () async {
      var now = DateTime(2026);
      final player = sounds(clock: () => now)..attach(enabled: true);
      await flush();
      expect(calls.where((call) => call.method == 'play'), isEmpty);
      for (final cue in UiSound.values) {
        now = now.add(const Duration(seconds: 1));
        expect(await player.play(cue), isTrue, reason: cue.name);
        expect((calls.last.arguments as Map)['cue'], cue.name);
        expect((calls.last.arguments as Map)['volume'], 0.18);
      }
      final played = calls.where((call) => call.method == 'play').length;
      player.configure(enabled: false);
      for (final cue in UiSound.values) {
        expect(await player.play(cue), isFalse, reason: cue.name);
      }
      expect(calls.where((call) => call.method == 'play'), hasLength(played));
    },
  );
  test('new cues do not stack or replay after leaving the app', () async {
    var now = DateTime(2026);
    final player = sounds(clock: () => now)..attach(enabled: true);
    await flush();
    expect(await player.play(UiSound.reveal), isTrue);
    expect(await player.play(UiSound.dismiss), isFalse);
    expect(await player.play(UiSound.fastingStart), isTrue);
    expect(await player.play(UiSound.fastingComplete), isTrue);
    expect(await player.play(UiSound.capture), isFalse);
    player.didChangeAppLifecycleState(AppLifecycleState.paused);
    now = now.add(const Duration(seconds: 2));
    for (final cue in UiSound.values) {
      expect(await player.play(cue), isFalse);
    }
    player.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await flush();
    expect(calls.where((call) => call.method == 'play'), hasLength(3));
    expect(await player.play(UiSound.navigation), isTrue);
  });
  test('an in-flight prepare cannot enable muted effects', () async {
    final prepared = Completer<bool>();
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'prepare' ? prepared.future : null,
    );
    final player = sounds()..attach(enabled: true);
    player.configure(enabled: false);
    prepared.complete(true);
    await flush();
    expect(await player.play(UiSound.selection), isFalse);
  });
  test(
    'music resumes only enabled selection and volume avoids restarting',
    () async {
      final player = music()
        ..attach(enabled: true, trackId: 'calm_02', volume: 0.12);
      await flush();
      expect(player.status, MusicStatus.playing);
      expect(
        (calls.firstWhere((call) => call.method == 'playMusic').arguments
            as Map)['asset'],
        tracks[1].asset,
      );
      player.configure(enabled: true, trackId: 'calm_02', volume: 0.2);
      await flush();
      expect(calls.where((call) => call.method == 'playMusic'), hasLength(1));
      expect(
        calls.where((call) => call.method == 'setMusicVolume'),
        hasLength(1),
      );
      player.didChangeAppLifecycleState(AppLifecycleState.paused);
      await flush();
      expect(calls.last.method, 'pauseMusic');
      expect(player.status, MusicStatus.off);
      player.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await flush();
      expect(calls.where((call) => call.method == 'playMusic'), hasLength(2));
      player.configure(enabled: false, trackId: 'calm_02', volume: 0.2);
      player.didChangeAppLifecycleState(AppLifecycleState.paused);
      player.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await flush();
      expect(calls.where((call) => call.method == 'playMusic'), hasLength(2));
    },
  );
  test('stale catalog loading cannot restart disabled music', () async {
    final catalog = Completer<List<MusicTrack>>();
    final player = music(catalog: () => catalog.future)
      ..attach(enabled: true, trackId: 'calm_01', volume: 0.12);
    player.configure(enabled: false, trackId: 'calm_02', volume: 0.12);
    catalog.complete(tracks);
    await flush();
    expect(calls.where((call) => call.method == 'playMusic'), isEmpty);
    expect(player.status, MusicStatus.off);
  });
  test(
    'changing music replaces asset and ignores stale native completion',
    () async {
      final first = Completer<bool>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return call.method == 'playMusic' &&
                (call.arguments as Map)['asset'] == tracks[0].asset
            ? first.future
            : true;
      });
      final player = music()
        ..attach(enabled: true, trackId: 'calm_01', volume: 0.12);
      await flush();
      player.configure(enabled: true, trackId: 'calm_02', volume: 0.12);
      await flush();
      expect(player.status, MusicStatus.playing);
      first.complete(false);
      await flush();
      expect(player.status, MusicStatus.playing);
      expect(calls.where((call) => call.method == 'playMusic'), hasLength(2));
    },
  );
  test('music ignores stale status callbacks after changing tracks', () async {
    final completion = Completer<bool>();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'playMusic' &&
              (call.arguments as Map)['asset'] == tracks[1].asset
          ? completion.future
          : true;
    });
    final player = music()
      ..attach(enabled: true, trackId: 'calm_01', volume: 0.12);
    await flush();
    final oldRequest = Map<String, Object?>.from(
      calls.firstWhere((call) => call.method == 'playMusic').arguments as Map,
    );
    player.configure(enabled: true, trackId: 'calm_02', volume: 0.12);
    await flush();
    expect(player.status, MusicStatus.loading);
    await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('musicResumed', oldRequest),
      ),
      null,
    );
    expect(player.status, MusicStatus.loading);
    completion.complete(true);
    await flush();
    await messenger.handlePlatformMessage(
      channel.name,
      const StandardMethodCodec().encodeMethodCall(
        MethodCall('musicInterrupted', oldRequest),
      ),
      null,
    );
    expect(player.status, MusicStatus.playing);
  });

  test('native failures and unsupported hosts remain quiet', () async {
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw PlatformException(code: 'muted'),
    );
    final cues = sounds()..attach(enabled: true);
    final songs = music()
      ..attach(enabled: true, trackId: 'calm_01', volume: 0.12);
    await flush();
    expect(await cues.play(UiSound.water), isFalse);
    expect(songs.status, MusicStatus.unavailable);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final unsupported = music()
      ..attach(enabled: true, trackId: 'calm_01', volume: 0.12);
    await flush();
    expect(unsupported.status, MusicStatus.off);
  });
  test('catalog rejects duplicate IDs and remote/traversal paths', () async {
    final valid = {
      'id': 'calm_01',
      'titleFa': 'آرام',
      'asset': 'assets/audio/music/calm_01.ogg',
    };
    expect(await MusicTrack.load(_JsonBundle([valid])), hasLength(1));
    await expectLater(
      MusicTrack.load(_JsonBundle([valid, valid])),
      throwsFormatException,
    );
    await expectLater(
      MusicTrack.load(
        _JsonBundle([
          {...valid, 'asset': 'https://example.com/music.mp3'},
        ]),
      ),
      throwsFormatException,
    );
    await expectLater(
      MusicTrack.load(
        _JsonBundle([
          {...valid, 'asset': 'assets/audio/music/../secret.wav'},
        ]),
      ),
      throwsFormatException,
    );
  });
  test('legacy/malformed audio preferences use quiet compatible defaults', () {
    final json = AppData.initial().toJson()
      ..remove('soundEnabled')
      ..remove('musicEnabled')
      ..remove('musicTrackId')
      ..remove('musicVolume');
    final old = AppData.fromJson(json);
    expect(old.soundEnabled, isTrue);
    expect(old.musicEnabled, isTrue);
    expect(old.musicVolume, 0.12);
    expect(old.musicTrackId, isNull);
    json.addAll({
      'soundEnabled': 'yes',
      'musicEnabled': 1,
      'musicTrackId': 42,
      'musicVolume': double.nan,
    });
    expect(AppData.fromJson(json).musicVolume, 0.12);
    expect(AppData.fromJson(json).musicEnabled, isTrue);
    json['musicVolume'] = 50;
    expect(AppData.fromJson(json).musicVolume, 0.35);
    json['musicVolume'] = -10;
    expect(AppData.fromJson(json).musicVolume, 0);
    final restored = AppData.fromJson(
      old
          .copyWith(
            soundEnabled: false,
            musicEnabled: true,
            musicTrackId: 'calm_02',
            musicVolume: 0.18,
          )
          .toJson(),
    );
    expect(restored.soundEnabled, isFalse);
    expect(restored.musicEnabled, isTrue);
    expect(restored.musicTrackId, 'calm_02');
    expect(restored.musicVolume, 0.18);
  });
  test('untouched legacy music defaults adopt enabled without losing logs', () {
    final original = AppData.initial().copyWith(
      musicEnabled: false,
      water: [WaterEntry(dateKey: todayKey(), ml: 250)],
      xp: 80,
    );
    final legacy = original.toJson()..remove('musicPreferenceVersion');
    final migrated = AppData.fromJson(legacy);
    expect(migrated.musicEnabled, isTrue);
    expect(migrated.musicVolume, 0.12);
    expect(migrated.waterFor(todayKey()), 250);
    expect(migrated.xp, 80);
    expect(migrated.toJson()['musicPreferenceVersion'], 1);
    expect(AppData.fromJson(migrated.toJson()).musicEnabled, isTrue);
  });
  test('legacy configured mutes and new explicit mutes survive reload', () {
    for (final configured in [
      AppData.initial().copyWith(musicEnabled: false, musicTrackId: 'calm_02'),
      AppData.initial().copyWith(musicEnabled: false, musicVolume: 0),
    ]) {
      final legacy = configured.toJson()..remove('musicPreferenceVersion');
      final restored = AppData.fromJson(legacy);
      expect(restored.musicEnabled, isFalse);
      expect(AppData.fromJson(restored.toJson()).musicEnabled, isFalse);
    }
    final mute = AppData.initial().copyWith(musicEnabled: false);
    final restored = AppData.fromJson(mute.toJson());
    expect(restored.musicEnabled, isFalse);
    expect(AppData.fromJson(restored.toJson()).musicEnabled, isFalse);
  });

  group('saved audio preferences', () {
    late Directory temp;
    final states = <AppState>[];
    setUp(() {
      temp = Directory.systemTemp.createTempSync('rz_audio');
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

    test(
      'default music can be turned off and stays off after repeated boots',
      () async {
        final initial = await boot();
        expect(initial.data.musicEnabled, isTrue);
        await initial.setMusic(enabled: false);
        final restored = await boot();
        expect(restored.data.musicEnabled, isFalse);
        await restored.addWater(250);
        final restarted = await boot();
        expect(restarted.data.musicEnabled, isFalse);
        expect(restarted.data.waterFor(todayKey()), 250);
      },
    );

    test('music/volume/effects persist independently after reload', () async {
      final catalog = await MusicTrack.catalog();
      expect(catalog, hasLength(10));
      final state = await boot();
      await Future.wait([
        state.setSoundEnabled(false),
        state.setMusic(trackId: catalog.last.id, enabled: true, volume: 0.2),
      ]);
      final restored = await boot();
      expect(restored.data.soundEnabled, isFalse);
      expect(restored.data.musicEnabled, isTrue);
      expect(restored.data.musicTrackId, catalog.last.id);
      expect(restored.data.musicVolume, 0.2);
      await restored.setMusic(trackId: 'unknown_track');
      await restored.setMusic(volume: double.nan);
      expect(restored.data.musicTrackId, catalog.last.id);
      await restored.setMusic(enabled: false);
      expect(restored.data.soundEnabled, isFalse);
      expect(restored.data.musicTrackId, catalog.last.id);
    });
    test(
      'failed writes roll back audio preferences without losing logs',
      () async {
        final state = await boot();
        await state.addWater(250);
        final blocked = File('${temp.path}/blocked')..writeAsStringSync('keep');
        Store.dirOverride = Directory(blocked.path);
        await expectLater(
          state.setSoundEnabled(false),
          throwsA(isA<FileSystemException>()),
        );
        await expectLater(
          state.setMusic(volume: 0.3),
          throwsA(isA<FileSystemException>()),
        );
        expect(state.data.soundEnabled, isTrue);
        expect(state.data.musicVolume, 0.12);
        expect(state.data.waterFor(todayKey()), 250);
        Store.dirOverride = temp;
        await state.setSoundEnabled(false);
        expect(state.data.soundEnabled, isFalse);
      },
    );
    testWidgets(
      'music selection works at narrow width with large Persian text',
      (tester) async {
        debugDefaultTargetPlatformOverride = null;
        tester.view.physicalSize = const Size(360, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        late AppState state;
        late List<MusicTrack> catalog;
        await tester.runAsync(() async {
          state = await boot();
          catalog = await MusicTrack.catalog();
          await state.setMusic(enabled: false);
        });
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.6)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: AppScope(state: state, child: const SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('music-picker-open')),
          400,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 25,
        );
        await tester.runAsync(flush);
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('music-picker-open')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('music-picker-open')));
        await tester.pumpAndSettle();
        final picker = find.descendant(
          of: find.byKey(const ValueKey('music-picker-list')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.byKey(ValueKey('music-track-${catalog.last.id}')),
          250,
          scrollable: picker,
          maxScrolls: 20,
        );
        await tester.runAsync(() async {
          await tester.tap(
            find.byKey(ValueKey('music-track-${catalog.last.id}')),
          );
          // Drain the queued UI save before asserting or deleting its store.
          await state.setMusic(trackId: catalog.last.id);
        });
        await tester.pumpAndSettle();
        expect(state.data.musicTrackId, catalog.last.id);
        expect(state.data.musicEnabled, isFalse);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}
