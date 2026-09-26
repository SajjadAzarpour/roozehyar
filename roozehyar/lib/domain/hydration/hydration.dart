/// Pure hydration-reminder planner (spec §5.10): in Ramadan mode nudges fire
/// only between maghrib and fajr — drinking while fasting is never reminded —
/// otherwise they fill the waking hours. Water during a wellness fast is fine
/// and encouraged. Fully deterministic and offline; the app re-materializes
/// the one-shot notifications on every launch (same pattern as the Ramadan
/// adhan batch).
library;

/// Rotation of Persian reminder bodies so the nudges stay gentle, not naggy.
const List<String> hydrationBodiesFa = [
  'یک لیوان آب بخور.',
  'چند جرعه آب؛ به بدنت کمک کن.',
  'یادآوری آب: یک لیوان آب کوچک.',
  'هدف آب امروزت رو با یک لیوان جلو ببر.',
];

/// Notification id range for hydration slots (1, 2, 3/4, 3000s and 4000s
/// are taken by fast/Ramadan reminders).
const int hydrationBaseId = 5000;

/// Hard cap on pending one-shots so a tiny interval can never flood the
/// platform's pending-notification queue.
const int maxHydrationSlots = 32;

class HydrationSlot {
  const HydrationSlot(this.id, this.atLocal, this.bodyFa);
  final int id;
  final DateTime atLocal;
  final String bodyFa;
}

/// Compute upcoming fire times. [windows] holds allowed (start, end) pairs —
/// empty means "waking hours" mode where [wakeMinuteOfDay]/[sleepMinuteOfDay]
/// are used for today and tomorrow (overnight schedules are supported).
List<HydrationSlot> planHydrationReminders({
  required DateTime now,
  required int intervalMin,
  bool ramadanActive = false,
  List<({DateTime start, DateTime end})> windows = const [],
  int wakeMinuteOfDay = 8 * 60,
  int sleepMinuteOfDay = 22 * 60,
}) {
  final fires = <DateTime>[];
  void fill(DateTime start, DateTime end) {
    var t = start.add(Duration(minutes: intervalMin));
    while (t.isBefore(end) && fires.length < maxHydrationSlots) {
      fires.add(t);
      t = t.add(Duration(minutes: intervalMin));
    }
  }

  if (ramadanActive) {
    for (final w in windows) {
      if (w.end.isAfter(w.start)) fill(w.start, w.end);
    }
  } else {
    // Six days of waking-hour slots (bounded by [maxHydrationSlots]) so
    // reminders survive a few days without opening the app; every launch
    // re-materializes them.
    for (var dayOffset = 0; dayOffset <= 6; dayOffset++) {
      final midnight = DateTime(now.year, now.month, now.day + dayOffset);
      final start = midnight.add(Duration(minutes: wakeMinuteOfDay));
      var end = midnight.add(Duration(minutes: sleepMinuteOfDay));
      if (sleepMinuteOfDay <= wakeMinuteOfDay) {
        end = end.add(const Duration(days: 1)); // overnight shift schedule
      }
      fill(start, end);
    }
  }

  fires.removeWhere((t) => !t.isAfter(now));
  return [
    for (var i = 0; i < fires.length; i++)
      HydrationSlot(
        hydrationBaseId + i,
        fires[i],
        hydrationBodiesFa[i % hydrationBodiesFa.length],
      ),
  ];
}

/// Dry-fast opt-out: drop every slot that fires before [untilLocal] (the
/// running fast's goal time). Slots after it — the eating window — stay.
List<HydrationSlot> skipSlotsBefore(
  List<HydrationSlot> slots,
  DateTime untilLocal,
) =>
    [
      for (final s in slots)
        if (s.atLocal.isAfter(untilLocal)) s,
    ];
