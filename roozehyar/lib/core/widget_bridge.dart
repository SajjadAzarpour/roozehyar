/// Small Android-only bridge for the optional home-screen widget.
///
/// The widget is updated with already-local app state. It has no network path
/// and silently stays unavailable on non-Android platforms.
library;

import 'dart:io';

import 'package:flutter/services.dart';

class WidgetBridge {
  static const _channel = MethodChannel('ir.roozehyar/platform');

  static Future<void> update({
    required String status,
    required String details,
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('updateWidget', {
        'title': 'فستینو',
        'status': status,
        'details': details,
      });
    } catch (_) {
      // A missing or older widget provider must never interrupt a save.
    }
  }
}
