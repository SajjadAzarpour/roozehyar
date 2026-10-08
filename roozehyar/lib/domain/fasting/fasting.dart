/// Fasting engine: schedules, session state machine, eating windows.
/// All timestamps are stored as UTC; rendering to local/Jalali happens in the
/// presentation layer. Survives device restart & clock changes because a
/// running session only depends on its persisted UTC start instant.
library;

class FastingSchedule {
  const FastingSchedule({
    required this.id,
    required this.labelFa,
    required this.fastHours,
    required this.eatingHours,
    this.isCustom = false,
  });

  final String id;
  final String labelFa;
  final double fastHours;
  final double eatingHours;
  final bool isCustom;

  /// Built-in presets (spec §5.2).
  static const presets = <FastingSchedule>[
    FastingSchedule(
      id: '12x12',
      labelFa: '۱۲:۱۲',
      fastHours: 12,
      eatingHours: 12,
    ),
    FastingSchedule(
      id: '14x10',
      labelFa: '۱۴:۱۰',
      fastHours: 14,
      eatingHours: 10,
    ),
    FastingSchedule(id: '16x8', labelFa: '۱۶:۸', fastHours: 16, eatingHours: 8),
    FastingSchedule(id: '18x6', labelFa: '۱۸:۶', fastHours: 18, eatingHours: 6),
    FastingSchedule(id: '20x4', labelFa: '۲۰:۴', fastHours: 20, eatingHours: 4),
  ];

  static FastingSchedule? byId(String id) {
    for (final p in presets) {
      if (p.id == id) return p;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'labelFa': labelFa,
    'fastHours': fastHours,
    'eatingHours': eatingHours,
    'isCustom': isCustom,
  };

  factory FastingSchedule.fromJson(Map<String, dynamic> j) => FastingSchedule(
    id: j['id'] as String,
    labelFa: j['labelFa'] as String,
    fastHours: (j['fastHours'] as num).toDouble(),
    eatingHours: (j['eatingHours'] as num).toDouble(),
    isCustom: j['isCustom'] as bool? ?? false,
  );
}

/// Gentle beginner progression: step the fast length up only when the user
/// completes a session without early-stop, maxing at the chosen goal.
class FastingProgression {
  const FastingProgression();

  static double nextLength({
    required double current,
    required double goal,
    required bool completed,
    required bool hadSymptoms,
  }) {
    if (hadSymptoms) return current < 12 ? 12 : current; // de-escalate gently
    if (!completed) return current; // hold; never punish
    if (completed && current + 1 <= goal) {
      return current + 1.0;
    }
    return current;
  }
}

enum SessionStatus { running, paused, stopped }

/// A single fasting session. [startedAtUtc] and accumulators are UTC/absolute,
/// so a device restart only re-derives elapsed time from wall clock; if the
/// clock moved backwards we clamp to the last-known good elapsed value.
class FastingSession {
  FastingSession({
    required this.id,
    required this.scheduleId,
    required this.targetHours,
    required this.startedAtUtc,
    this.status = SessionStatus.running,
    this.pausedTotal = Duration.zero,
    this.pausedAtUtc,
    this.stoppedAtUtc,
    this.endedEarly = false,
    this.endReasonFa,
    this.lastElapsed = Duration.zero,
    this.checkIn,
  });

  final String id;
  final String scheduleId;
  final double targetHours;
  DateTime startedAtUtc;
  SessionStatus status;
  Duration pausedTotal;
  DateTime? pausedAtUtc;
  DateTime? stoppedAtUtc;
  bool endedEarly;
  String? endReasonFa;

  /// Largest elapsed we have ever computed — guards against the user setting
  /// the clock backwards to "gain" time; the timer never shrinks below it.
  Duration lastElapsed;

  CheckIn? checkIn;

  Duration elapsedAt(DateTime nowUtc) {
    // A stopped session is evaluated at its stop instant. If it was stopped
    // while paused, the current pause must also be excluded; otherwise the
    // whole time between pause and stop is incorrectly counted as fasting.
    final end = status == SessionStatus.stopped && stoppedAtUtc != null
        ? stoppedAtUtc!
        : nowUtc;
    var d = end.difference(startedAtUtc) - pausedTotal;
    if ((status == SessionStatus.paused || status == SessionStatus.stopped) &&
        pausedAtUtc != null) {
      final currentPause = end.difference(pausedAtUtc!);
      if (currentPause > Duration.zero) d -= currentPause;
    }
    if (d.isNegative) d = Duration.zero;
    if (d > lastElapsed) lastElapsed = d;
    return lastElapsed;
  }

  Duration remainingAt(DateTime nowUtc) {
    final target = Duration(minutes: (targetHours * 60).round());
    final r = target - elapsedAt(nowUtc);
    return r.isNegative ? Duration.zero : r;
  }

  bool reachedGoalAt(DateTime nowUtc) =>
      elapsedAt(nowUtc) >= Duration(minutes: (targetHours * 60).round());

  /// Spec: do NOT reward longer-than-planned fasting. UI uses this to stop
  /// showing progress credit past the goal.
  bool overExtendedAt(DateTime nowUtc) {
    if (!reachedGoalAt(nowUtc)) return false;
    final target = Duration(minutes: (targetHours * 60).round());
    return elapsedAt(nowUtc) - target > const Duration(minutes: 60);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'scheduleId': scheduleId,
    'targetHours': targetHours,
    'startedAtUtc': startedAtUtc.toIso8601String(),
    'status': status.name,
    'pausedTotal': pausedTotal.inSeconds,
    'pausedAtUtc': pausedAtUtc?.toIso8601String(),
    'stoppedAtUtc': stoppedAtUtc?.toIso8601String(),
    'endedEarly': endedEarly,
    'endReasonFa': endReasonFa,
    'lastElapsed': lastElapsed.inSeconds,
    'checkIn': checkIn?.toJson(),
  };

  factory FastingSession.fromJson(Map<String, dynamic> j) => FastingSession(
    id: j['id'] as String,
    scheduleId: j['scheduleId'] as String,
    targetHours: (j['targetHours'] as num).toDouble(),
    startedAtUtc: DateTime.parse(j['startedAtUtc'] as String),
    status: SessionStatus.values.firstWhere(
      (s) => s.name == j['status'],
      orElse: () => SessionStatus.running,
    ),
    pausedTotal: Duration(seconds: j['pausedTotal'] as int? ?? 0),
    pausedAtUtc: j['pausedAtUtc'] != null
        ? DateTime.parse(j['pausedAtUtc'] as String)
        : null,
    stoppedAtUtc: j['stoppedAtUtc'] != null
        ? DateTime.parse(j['stoppedAtUtc'] as String)
        : null,
    endedEarly: j['endedEarly'] as bool? ?? false,
    endReasonFa: j['endReasonFa'] as String?,
    lastElapsed: Duration(seconds: j['lastElapsed'] as int? ?? 0),
    checkIn: j['checkIn'] != null
        ? CheckIn.fromJson(j['checkIn'] as Map<String, dynamic>)
        : null,
  );
}

/// Check-in after (or during) a fast (spec §5.2 fields).
class CheckIn {
  const CheckIn({
    required this.hunger,
    required this.energy,
    required this.mood,
    required this.sleepQuality,
    required this.headache,
    required this.dizziness,
    required this.weakness,
  });

  final int hunger; // 1..5
  final int energy; // 1..5
  final int mood; // 1..5
  final int sleepQuality; // 1..5
  final bool headache;
  final bool dizziness;
  final bool weakness;

  /// Concerning symptoms → recommend ending the fast and professional advice.
  bool get concerning => dizziness || weakness || (headache && energy <= 2);

  static const safetyMessageFa =
      'در صورت سرگیجه، ضعف شدید، گیجی یا علائم نگران‌کننده، فست را متوقف کنید.';

  Map<String, dynamic> toJson() => {
    'hunger': hunger,
    'energy': energy,
    'mood': mood,
    'sleepQuality': sleepQuality,
    'headache': headache,
    'dizziness': dizziness,
    'weakness': weakness,
  };

  factory CheckIn.fromJson(Map<String, dynamic> j) => CheckIn(
    hunger: j['hunger'] as int,
    energy: j['energy'] as int,
    mood: j['mood'] as int,
    sleepQuality: j['sleepQuality'] as int,
    headache: j['headache'] as bool,
    dizziness: j['dizziness'] as bool,
    weakness: j['weakness'] as bool,
  );
}

/// Completed session history entry (derived from stopped sessions).
class FastHistory {
  const FastHistory({
    required this.sessionId,
    required this.dateKey,
    required this.targetHours,
    required this.actualHours,
    required this.completed,
    this.hadSymptoms = false,
    this.startedAtUtc,
    this.stoppedAtUtc,
    this.pausedSeconds,
    this.scheduleId,
    this.endedEarly,
    this.endReasonFa,
  });
  final String sessionId;
  final String dateKey; // Jalali key of start date
  final double targetHours;
  final double actualHours;
  final bool completed;
  final bool hadSymptoms;

  /// Legacy history keeps these null because only its day was recorded.
  final DateTime? startedAtUtc;
  final DateTime? stoppedAtUtc;
  final int? pausedSeconds;
  final String? scheduleId;
  final bool? endedEarly;
  final String? endReasonFa;

  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'dateKey': dateKey,
    'targetHours': targetHours,
    'actualHours': actualHours,
    'completed': completed,
    'hadSymptoms': hadSymptoms,
    'startedAtUtc': startedAtUtc?.toUtc().toIso8601String(),
    'stoppedAtUtc': stoppedAtUtc?.toUtc().toIso8601String(),
    'pausedSeconds': pausedSeconds,
    'scheduleId': scheduleId,
    'endedEarly': endedEarly,
    'endReasonFa': endReasonFa,
  };

  factory FastHistory.fromJson(Map<String, dynamic> j) => FastHistory(
    sessionId: j['sessionId'] as String,
    dateKey: j['dateKey'] as String,
    targetHours: (j['targetHours'] as num).toDouble(),
    actualHours: (j['actualHours'] as num).toDouble(),
    completed: j['completed'] as bool,
    hadSymptoms: j['hadSymptoms'] as bool? ?? false,
    startedAtUtc: j['startedAtUtc'] is String
        ? DateTime.tryParse(j['startedAtUtc'] as String)?.toUtc()
        : null,
    stoppedAtUtc: j['stoppedAtUtc'] is String
        ? DateTime.tryParse(j['stoppedAtUtc'] as String)?.toUtc()
        : null,
    pausedSeconds: j['pausedSeconds'] is int
        ? (j['pausedSeconds'] as int).clamp(0, 1 << 31)
        : null,
    scheduleId: j['scheduleId'] is String ? j['scheduleId'] as String : null,
    endedEarly: j['endedEarly'] is bool ? j['endedEarly'] as bool : null,
    endReasonFa: j['endReasonFa'] is String ? j['endReasonFa'] as String : null,
  );
}
