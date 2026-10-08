import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../domain/subscription/subscription_policy.dart';
import 'store.dart';

/// Billing access has its own files: deleting health/profile data must never
/// restart the introductory period or remove a purchased entitlement.
class SubscriptionSnapshot {
  const SubscriptionSnapshot({
    required this.firstLaunchUtc,
    required this.lastSeenUtc,
    this.trialBlocked = false,
    this.receipts = const [],
  });

  final DateTime firstLaunchUtc;
  final DateTime lastSeenUtc;
  final bool trialBlocked;
  final List<Map<String, dynamic>> receipts;

  SubscriptionSnapshot copyWith({
    DateTime? firstLaunchUtc,
    DateTime? lastSeenUtc,
    bool? trialBlocked,
    List<Map<String, dynamic>>? receipts,
  }) => SubscriptionSnapshot(
    firstLaunchUtc: firstLaunchUtc ?? this.firstLaunchUtc,
    lastSeenUtc: lastSeenUtc ?? this.lastSeenUtc,
    trialBlocked: trialBlocked ?? this.trialBlocked,
    receipts: receipts ?? this.receipts,
  );

  Map<String, dynamic> toJson({bool anchorOnly = false}) => {
    'version': 1,
    'firstLaunchUtc': firstLaunchUtc.toUtc().toIso8601String(),
    'lastSeenUtc': lastSeenUtc.toUtc().toIso8601String(),
    'trialBlocked': trialBlocked,
    if (!anchorOnly) 'receipts': receipts,
  };

  static SubscriptionSnapshot? fromJson(Object? value) {
    try {
      if (value is! Map<String, dynamic> || value['version'] != 1) {
        return null;
      }
      final first = DateTime.parse(value['firstLaunchUtc'] as String).toUtc();
      final last = DateTime.parse(value['lastSeenUtc'] as String).toUtc();
      if (first.isBefore(DateTime.utc(2020)) || last.isBefore(first)) {
        return null;
      }
      final rawReceipts = value['receipts'];
      if (rawReceipts != null && rawReceipts is! List) return null;
      return SubscriptionSnapshot(
        firstLaunchUtc: first,
        lastSeenUtc: last,
        trialBlocked: value['trialBlocked'] == true,
        receipts: rawReceipts == null
            ? const []
            : (rawReceipts as List)
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .toList(),
      );
    } catch (_) {
      return null;
    }
  }
}

class SubscriptionStore {
  SubscriptionStore({Directory? directory})
    : _directory = directory ?? Store.dirOverride;

  final Directory? _directory;
  Directory? _resolvedDirectory;
  static Future<void>? _queue;

  static Future<T> _serialized<T>(Future<T> Function() operation) {
    final previous = _queue;
    final result = previous == null
        ? Future<T>.sync(operation)
        : previous.then((_) => operation());
    final tail = result.then<void>((_) {}, onError: (_) {});
    _queue = tail;
    // Keep pending operations ordered, but release the completed tail. Besides
    // avoiding retention, this allows a later caller to start in its own zone
    // instead of inheriting an obsolete zone through an idle Future chain.
    unawaited(
      tail.then((_) {
        if (identical(_queue, tail)) _queue = null;
      }),
    );
    return result;
  }

  Future<Directory> _dir() async =>
      _directory ??
      (_resolvedDirectory ??= await getApplicationDocumentsDirectory());

  Future<List<File>> _files({bool createDirectory = false}) async {
    final directory = await _dir();
    if (createDirectory) await directory.create(recursive: true);
    return [
      File('${directory.path}/roozehyar.subscription.v1.json'),
      File('${directory.path}/roozehyar.subscription.anchor.v1.json'),
    ];
  }

  /// Create the first-launch anchor immediately, including before onboarding.
  /// A second independent anchor recovers an interrupted/corrupt data write.
  /// Existing but wholly unreadable files fail closed instead of buying a new
  /// introductory period by resetting a JSON parser.
  Future<SubscriptionSnapshot> loadOrCreate(DateTime nowUtc) =>
      _serialized(() async {
        final files = await _files(createDirectory: true);
        final candidates = <SubscriptionSnapshot>[];
        var anyExisting = false;
        SubscriptionSnapshot? main;
        for (var index = 0; index < files.length; index++) {
          for (final file in [files[index], File('${files[index].path}.tmp')]) {
            if (!await file.exists()) continue;
            anyExisting = true;
            final parsed = await _read(file);
            if (parsed != null) {
              candidates.add(parsed);
              if (index == 0 && main == null) main = parsed;
            }
          }
        }
        final now = nowUtc.toUtc();
        SubscriptionSnapshot snapshot;
        if (candidates.isEmpty) {
          snapshot = SubscriptionSnapshot(
            firstLaunchUtc: anyExisting
                ? now.subtract(SubscriptionPolicy.freeTrialDuration)
                : now,
            lastSeenUtc: now,
            trialBlocked: anyExisting,
          );
        } else {
          var first = candidates.first.firstLaunchUtc;
          var last = candidates.first.lastSeenUtc;
          var blocked = false;
          for (final candidate in candidates) {
            if (candidate.firstLaunchUtc.isBefore(first)) {
              first = candidate.firstLaunchUtc;
            }
            if (candidate.lastSeenUtc.isAfter(last)) {
              last = candidate.lastSeenUtc;
            }
            blocked = blocked || candidate.trialBlocked;
          }
          if (first.isAfter(now)) blocked = true;
          snapshot = SubscriptionSnapshot(
            firstLaunchUtc: first,
            lastSeenUtc: last.isAfter(now) ? last : now,
            trialBlocked: blocked,
            receipts: main?.receipts ?? const [],
          );
        }
        await _write(files, snapshot);
        return snapshot;
      });

  Future<void> save(SubscriptionSnapshot snapshot) => _serialized(() async {
    final files = await _files();
    var value = snapshot;
    // An older in-memory controller must never move the first launch forward
    // or the clock high-water mark backward.
    final anchor = await _read(files[1]);
    if (anchor != null) {
      value = value.copyWith(
        firstLaunchUtc: anchor.firstLaunchUtc.isBefore(value.firstLaunchUtc)
            ? anchor.firstLaunchUtc
            : value.firstLaunchUtc,
        lastSeenUtc: anchor.lastSeenUtc.isAfter(value.lastSeenUtc)
            ? anchor.lastSeenUtc
            : value.lastSeenUtc,
        trialBlocked: anchor.trialBlocked || value.trialBlocked,
      );
    }
    await _write(files, value);
  });

  Future<SubscriptionSnapshot?> _read(File file) async {
    try {
      if (!await file.exists()) return null;
      return SubscriptionSnapshot.fromJson(
        jsonDecode(await file.readAsString()),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(List<File> files, SubscriptionSnapshot snapshot) async {
    // Anchor first: a crash between these writes cannot reset the free period.
    await _atomicWrite(files[1], snapshot.toJson(anchorOnly: true));
    await _atomicWrite(files[0], snapshot.toJson());
  }

  Future<void> _atomicWrite(File file, Map<String, dynamic> value) async {
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(value), flush: true);
    await temp.rename(file.path);
  }
}
