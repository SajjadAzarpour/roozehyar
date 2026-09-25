/// Local notifications — timers, eating-window reminders and Ramadan adhan
/// reminders. 100% on-device (flutter_local_notifications + timezone); no
/// remote push (spec §2.7). Every schedule call is defensive: the app must
/// keep working even if the platform channel is unavailable (tests/desktop).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class Notifier {
  Notifier._();
  static final Notifier instance = Notifier._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const _channel = AndroidNotificationChannel(
    'roozehyar.reminders',
    'یادآوری‌ها',
    description: 'یادآوری پایان پنجره غذا خوردن، فست و اوقات شرعی',
    importance: Importance.high,
  );

  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        // fall back to UTC location — reminders still schedule
        tz.setLocalLocation(tz.UTC);
      }
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings();
      await _plugin.initialize(
        const InitializationSettings(android: android, iOS: ios),
      );
      final a = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await a?.createNotificationChannel(_channel);
      // Android 13+: ask once for the local notification permission.
      await a?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {
      _ready = false; // app remains fully functional without notifications
      debugPrint('Local notifications could not be initialized.');
    }
  }

  bool get available => _ready;

  /// Reminder fired [lead] before the eating window closes.
  Future<void> scheduleWindowClose({
    required DateTime closeAtLocal,
    Duration lead = const Duration(minutes: 30),
  }) async {
    await init();
    if (!_ready) return;
    final when = closeAtLocal.subtract(lead);
    await _schedule(
      id: 1,
      title: 'روزیار',
      body: '۳۰ دقیقه تا پایان پنجره غذا خوردن مانده.',
      atLocal: when,
      details: const NotificationDetails(
        android: AndroidNotificationDetails(
          'roozehyar.reminders',
          'یادآوری‌ها',
          importance: Importance.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  Future<void> cancelWindowClose() async {
    if (!_ready) return;
    await _cancel(1);
  }

  /// One-shot: goal reached for the current fast. Uses inexact scheduling so
  /// it does not depend on Android's special exact-alarm permission.
  Future<void> scheduleFastGoal({required DateTime atLocal}) async {
    await init();
    if (!_ready) return;
    await _schedule(
      id: 2,
      title: 'روزیار',
      body:
          'به ساعت هدف فستت رسیدی. اگر راحت نیست، الان پنجره غذا خوردن باز است.',
      atLocal: atLocal,
      details: const NotificationDetails(
        android: AndroidNotificationDetails(
          'roozehyar.reminders',
          'یادآوری‌ها',
          importance: Importance.max,
        ),
      ),
    );
  }

  Future<void> cancelFastGoal() async {
    if (!_ready) return;
    await _cancel(2);
  }

  /// Ramadan: daily recurring adhan reminders for the saved coordinates.
  Future<void> scheduleRamadan({
    required List<RamadanNotificationDay> days,
  }) async {
    await init();
    if (!_ready) return;
    await cancelRamadan();
    for (var i = 0; i < days.length && i < _ramadanDays; i++) {
      final day = days[i];
      await _schedule(
        id: _ramadanFajrId + i,
        title: 'روزیار — رمضان',
        body: 'اذان صبح؛ وقت سحری رو ببند.',
        atLocal: day.fajrLocal,
        details: const NotificationDetails(
          android: AndroidNotificationDetails(
            'roozehyar.reminders',
            'یادآوری‌ها',
            importance: Importance.max,
          ),
        ),
      );
      await _schedule(
        id: _ramadanMaghribId + i,
        title: 'روزیار — رمضان',
        body: 'اذان مغرب؛ وقت افطار. با خرما و آب باز کن.',
        atLocal: day.maghribLocal,
        details: const NotificationDetails(
          android: AndroidNotificationDetails(
            'roozehyar.reminders',
            'یادآوری‌ها',
            importance: Importance.max,
          ),
        ),
      );
    }
  }

  Future<void> cancelRamadan() async {
    if (!_ready) return;
    await _cancel(3); // IDs used by older app versions.
    await _cancel(4);
    for (var i = 0; i < _ramadanDays; i++) {
      await _cancel(_ramadanFajrId + i);
      await _cancel(_ramadanMaghribId + i);
    }
  }

  /// Hydration nudges (spec §5.10): pre-materialized one-shots in the 5000+
  /// id range, refreshed on every app launch by the state layer.
  Future<void> scheduleHydration(
    List<({int id, DateTime atLocal, String bodyFa})> slots,
  ) async {
    await init();
    if (!_ready) return;
    await cancelHydration();
    for (final slot in slots) {
      await _schedule(
        id: slot.id,
        title: 'روزیار — آب',
        body: slot.bodyFa,
        atLocal: slot.atLocal,
        details: const NotificationDetails(
          android: AndroidNotificationDetails(
            'roozehyar.reminders',
            'یادآوری‌ها',
            importance: Importance.defaultImportance,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    }
  }

  Future<void> cancelHydration() async {
    if (!_ready) return;
    // Covers the full planner cap; cancelling a never-scheduled id is a
    // harmless no-op on both platforms.
    for (var i = 0; i < 64; i++) {
      await _cancel(5000 + i);
    }
  }

  Future<void> _schedule({
    required int id,
    required String title,
    required String body,
    required DateTime atLocal,
    required NotificationDetails details,
  }) async {
    if (!atLocal.isAfter(DateTime.now())) {
      await _cancel(id);
      return;
    }
    try {
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        _tz(atLocal),
        details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (error, stackTrace) {
      debugPrint('Could not schedule local reminder $id: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> _cancel(int id) async {
    try {
      await _plugin.cancel(id);
    } catch (error, stackTrace) {
      debugPrint('Could not cancel local reminder $id: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  static const _ramadanDays = 45;
  static const _ramadanFajrId = 3000;
  static const _ramadanMaghribId = 4000;

  static tz.TZDateTime _tz(DateTime local) =>
      tz.TZDateTime.from(local, tz.local);
}

class RamadanNotificationDay {
  const RamadanNotificationDay({
    required this.fajrLocal,
    required this.maghribLocal,
  });

  final DateTime fajrLocal;
  final DateTime maghribLocal;
}
