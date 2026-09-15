/// Local notifications — timers, eating-window reminders and Ramadan adhan
/// reminders. 100% on-device (flutter_local_notifications + timezone); no
/// remote push (spec §2.7). Every schedule call is defensive: the app must
/// keep working even if the platform channel is unavailable (tests/desktop).
library;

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
          const InitializationSettings(android: android, iOS: ios));
      final a = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await a?.createNotificationChannel(_channel);
      // Android 13+: ask once for the local notification permission.
      await a?.requestNotificationsPermission();
      _ready = true;
    } catch (_) {
      _ready = false; // app remains fully functional without notifications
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
    if (when.isBefore(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        1,
        'روزیار',
        '۳۰ دقیقه تا پایان پنجره غذا خوردن مانده.',
        _tz(when),
        const NotificationDetails(
          android: AndroidNotificationDetails(
              'roozehyar.reminders', 'یادآوری‌ها',
              importance: Importance.high),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
    } catch (_) {}
  }

  Future<void> cancelWindowClose() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(1);
    } catch (_) {}
  }

  /// One-shot: goal reached for the current fast (scheduled at target time).
  Future<void> scheduleFastGoal({required DateTime atLocal}) async {
    await init();
    if (!_ready) return;
    if (atLocal.isBefore(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        2,
        'روزیار',
        'به ساعت هدف فستت رسیدی. اگر راحت نیست، الان پنجره غذا خوردن باز است.',
        _tz(atLocal),
        const NotificationDetails(
          android: AndroidNotificationDetails(
              'roozehyar.reminders', 'یادآوری‌ها',
              importance: Importance.max),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (_) {}
  }

  Future<void> cancelFastGoal() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(2);
    } catch (_) {}
  }

  /// Ramadan: daily recurring adhan reminders for the saved coordinates.
  Future<void> scheduleRamadan({
    required DateTime fajrLocal,
    required DateTime maghribLocal,
  }) async {
    await init();
    if (!_ready) return;
    try {
      await _plugin.zonedSchedule(
        3,
        'روزیار — رمضان',
        'اذان صبح؛ وقت سحری رو ببند.',
        _tz(fajrLocal),
        const NotificationDetails(
          android: AndroidNotificationDetails(
              'roozehyar.reminders', 'یادآوری‌ها',
              importance: Importance.max),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
      await _plugin.zonedSchedule(
        4,
        'روزیار — رمضان',
        'اذان مغرب؛ وقت افطار. با خرما و آب باز کن.',
        _tz(maghribLocal),
        const NotificationDetails(
          android: AndroidNotificationDetails(
              'roozehyar.reminders', 'یادآوری‌ها',
              importance: Importance.max),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {}
  }

  Future<void> cancelRamadan() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(3);
      await _plugin.cancel(4);
    } catch (_) {}
  }

  static tz.TZDateTime _tz(DateTime local) => tz.TZDateTime.from(local, tz.local);
}
