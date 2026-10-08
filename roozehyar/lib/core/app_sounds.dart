/// Brief bundled, device-local interaction cues. Never music or launch audio.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

enum UiSound {
  selection(Duration(milliseconds: 210), 0, 'selection'),
  water(Duration(milliseconds: 400), 1, 'water'),
  success(Duration(milliseconds: 620), 2, 'success'),
  navigation(Duration(milliseconds: 240), 1, 'navigation'),
  reveal(Duration(milliseconds: 320), 1, 'reveal'),
  dismiss(Duration(milliseconds: 300), 1, 'dismiss'),
  toggleOn(Duration(milliseconds: 240), 1, 'toggle_on'),
  toggleOff(Duration(milliseconds: 240), 1, 'toggle_off'),
  favorite(Duration(milliseconds: 460), 2, 'favorite'),
  undo(Duration(milliseconds: 320), 1, 'undo'),
  fastingStart(Duration(milliseconds: 620), 2, 'fasting_start'),
  fastingComplete(Duration(milliseconds: 800), 3, 'fasting_complete'),
  capture(Duration(milliseconds: 260), 1, 'capture');

  const UiSound(this.cooldown, this.priority, this.fileStem);
  final Duration cooldown;
  final int priority;
  final String fileStem;
  String get asset => 'assets/audio/ui_$fileStem.wav';
}

class AppSounds with WidgetsBindingObserver {
  AppSounds({MethodChannel? channel, DateTime Function()? clock})
    : _channel = channel ?? const MethodChannel('ir.roozehyar/sounds'),
      _clock = clock ?? DateTime.now;

  static final instance = AppSounds();
  static const volume = 0.18;
  final MethodChannel _channel;
  final DateTime Function() _clock;
  bool _enabled = true;
  bool _attached = false;
  bool _foreground = true;
  bool _ready = false;
  int _generation = 0;
  DateTime? _busyUntil;
  UiSound? _lastSound;
  final Map<UiSound, DateTime> _lastStarts = {};

  bool get enabled => _enabled;
  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Warm the tiny sound bank without playing anything.
  void attach({required bool enabled}) {
    configure(enabled: enabled);
    if (!_attached) {
      _attached = true;
      WidgetsBinding.instance.addObserver(this);
    }
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (_supported && _enabled && _foreground) unawaited(_prepare());
  }

  void configure({required bool enabled}) {
    if (_enabled == enabled) return;
    _enabled = enabled;
    _generation++;
    _busyUntil = null;
    _lastStarts.clear();
    if (!enabled) {
      unawaited(_stop());
    } else if (_attached && _foreground && _supported) {
      unawaited(_prepare());
    }
  }

  Future<void> _prepare() async {
    final generation = _generation;
    try {
      final prepared = await _channel.invokeMethod<bool>('prepare');
      if (_attached && generation == _generation) _ready = prepared == true;
    } on MissingPluginException {
      if (generation == _generation) _ready = false;
    } on PlatformException {
      if (generation == _generation) _ready = false;
    }
  }

  /// Higher-priority confirmations may replace a quiet tap; sounds never
  /// stack. Rapid repeats, background calls, and muted calls are discarded.
  Future<bool> play(UiSound sound) async {
    if (!_supported || !_attached || !_enabled || !_foreground || !_ready) {
      return false;
    }
    final now = _clock();
    final lastStart = _lastStarts[sound];
    if (lastStart != null && now.difference(lastStart) < sound.cooldown) {
      return false;
    }
    if (_busyUntil != null &&
        now.isBefore(_busyUntil!) &&
        sound.priority <= (_lastSound?.priority ?? 0)) {
      return false;
    }
    _lastStarts[sound] = now;
    _lastSound = sound;
    _busyUntil = now.add(sound.cooldown);
    try {
      return await _channel.invokeMethod<bool>('play', {
            'cue': sound.name,
            'volume': volume,
          }) ==
          true;
    } on MissingPluginException {
      _ready = false;
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> _stop() async {
    if (!_supported || !_attached) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // Unsupported hosts and missing plugins stay silent.
    } on PlatformException {
      // Audio must never interrupt an app action or a preference save.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _busyUntil = null;
    _lastStarts.clear();
    if (!_foreground) {
      unawaited(_stop());
    } else if (_attached && _enabled && !_ready && _supported) {
      unawaited(_prepare());
    }
  }

  void detach() {
    if (!_attached) return;
    unawaited(_stop());
    WidgetsBinding.instance.removeObserver(this);
    _attached = false;
    _ready = false;
    _generation++;
    _busyUntil = null;
    _lastStarts.clear();
  }
}
