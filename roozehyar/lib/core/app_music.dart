/// Optional, foreground-only playback of the bundled calm music collection.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class MusicTrack {
  const MusicTrack({
    required this.id,
    required this.titleFa,
    required this.asset,
  });

  final String id;
  final String titleFa;
  final String asset;

  static Future<List<MusicTrack>>? _catalog;
  static Future<List<MusicTrack>> catalog() => _catalog ??= load(rootBundle);

  static Future<List<MusicTrack>> load(AssetBundle bundle) async {
    final raw = jsonDecode(
      await bundle.loadString('assets/data/music_tracks.json'),
    );
    if (raw is! List) throw const FormatException('Invalid music collection');
    final ids = <String>{};
    final tracks = <MusicTrack>[];
    for (final item in raw) {
      if (item is! Map) throw const FormatException('Invalid music track');
      final id = item['id'];
      final title = item['titleFa'];
      final asset = item['asset'];
      if (id is! String ||
          !RegExp(r'^[a-z][a-z0-9_]{0,63}$').hasMatch(id) ||
          !ids.add(id) ||
          title is! String ||
          title.trim().isEmpty ||
          asset is! String ||
          !RegExp(
            r'^assets/audio/music/[a-zA-Z0-9_-]+\.(ogg|mp3|wav|m4a)$',
          ).hasMatch(asset)) {
        throw const FormatException('Invalid music track');
      }
      tracks.add(MusicTrack(id: id, titleFa: title.trim(), asset: asset));
    }
    return List.unmodifiable(tracks);
  }
}

enum MusicStatus { off, loading, playing, unavailable }

class AppMusic extends ChangeNotifier with WidgetsBindingObserver {
  AppMusic({
    MethodChannel? channel,
    Future<List<MusicTrack>> Function()? tracks,
  }) : _channel = channel ?? const MethodChannel('ir.roozehyar/sounds'),
       _tracks = tracks ?? MusicTrack.catalog;

  static final instance = AppMusic();
  static const defaultVolume = 0.12;
  static const maxVolume = 0.35;
  final MethodChannel _channel;
  final Future<List<MusicTrack>> Function() _tracks;
  bool _attached = false;
  bool _foreground = true;
  bool _enabled = false;
  String? _trackId;
  double _volume = defaultVolume;
  int _generation = 0;
  String? _activeAsset;
  MusicStatus _status = MusicStatus.off;

  MusicStatus get status => _status;
  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void attach({
    required bool enabled,
    required String? trackId,
    required double volume,
  }) {
    if (!_attached) {
      _attached = true;
      WidgetsBinding.instance.addObserver(this);
      _channel.setMethodCallHandler((call) async {
        final payload = call.arguments;
        final currentRequest =
            payload is Map &&
            payload['requestId'] == _generation &&
            payload['asset'] == _activeAsset;
        if (call.method == 'musicInterrupted' && _attached && currentRequest) {
          _setStatus(_enabled ? MusicStatus.unavailable : MusicStatus.off);
        } else if (call.method == 'musicResumed' &&
            _attached &&
            _enabled &&
            _foreground &&
            currentRequest) {
          _setStatus(MusicStatus.playing);
        }
      });
    }
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    configure(enabled: enabled, trackId: trackId, volume: volume, force: true);
  }

  void configure({
    required bool enabled,
    required String? trackId,
    required double volume,
    bool force = false,
  }) {
    final safeVolume = volume.isFinite
        ? volume.clamp(0.0, maxVolume)
        : defaultVolume;
    final selectionChanged = _enabled != enabled || _trackId != trackId;
    final volumeChanged = _volume != safeVolume;
    _enabled = enabled;
    _trackId = trackId;
    _volume = safeVolume;
    if (!_attached) return;
    if (selectionChanged || force) {
      _generation++;
      unawaited(_sync(_generation));
    } else if (volumeChanged && _supported && _foreground && _enabled) {
      unawaited(_setVolume());
    }
  }

  Future<void> _sync(int generation) async {
    if (!_supported || !_attached || !_foreground || !_enabled) {
      _setStatus(MusicStatus.off);
      await _stop(pause: _enabled && !_foreground);
      return;
    }
    _setStatus(MusicStatus.loading);
    try {
      final tracks = await _tracks();
      if (generation != _generation ||
          !_attached ||
          !_foreground ||
          !_enabled) {
        return;
      }
      final selected =
          tracks.where((track) => track.id == _trackId).firstOrNull ??
          tracks.firstOrNull;
      if (selected == null) {
        _setStatus(MusicStatus.unavailable);
        await _stop();
        return;
      }
      _activeAsset = selected.asset;
      final played = await _channel.invokeMethod<bool>('playMusic', {
        'asset': selected.asset,
        'volume': _volume,
        'requestId': generation,
      });
      if (generation == _generation && _attached && _enabled && _foreground) {
        _setStatus(
          played == true ? MusicStatus.playing : MusicStatus.unavailable,
        );
      }
    } on MissingPluginException {
      if (generation == _generation) _setStatus(MusicStatus.unavailable);
    } on PlatformException {
      if (generation == _generation) _setStatus(MusicStatus.unavailable);
    } on FormatException {
      if (generation == _generation) _setStatus(MusicStatus.unavailable);
    } on FlutterError {
      if (generation == _generation) _setStatus(MusicStatus.unavailable);
    }
  }

  Future<void> _setVolume() async {
    try {
      await _channel.invokeMethod<void>('setMusicVolume', {'volume': _volume});
    } on MissingPluginException {
      /* Optional native audio stays silent. */
    } on PlatformException {
      /* Audio never interrupts an app action. */
    }
  }

  Future<void> _stop({bool pause = false}) async {
    if (!_supported || !_attached) return;
    try {
      await _channel.invokeMethod<void>(pause ? 'pauseMusic' : 'stopMusic');
    } on MissingPluginException {
      /* Unsupported hosts stay silent. */
    } on PlatformException {
      /* Audio never interrupts an app action. */
    }
  }

  void _setStatus(MusicStatus value) {
    if (_status == value) return;
    _status = value;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _generation++;
    unawaited(_sync(_generation));
  }

  void detach() {
    if (!_attached) return;
    unawaited(_stop());
    WidgetsBinding.instance.removeObserver(this);
    _channel.setMethodCallHandler(null);
    _attached = false;
    _generation++;
    _setStatus(MusicStatus.off);
  }
}
