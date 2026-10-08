import 'dart:async';
import 'dart:math';

import '../../data/welcome_tip_store.dart';
import 'welcome_tip.dart';

class WelcomeTipRepository {
  WelcomeTipRepository({
    required this.catalog,
    WelcomeTipStore? store,
    Random? random,
  }) : _store = store ?? WelcomeTipStore(),
       _random = random ?? Random();

  final WelcomeTipCatalog catalog;
  final WelcomeTipStore _store;
  final Random _random;
  List<String>? _motivationSeen;
  List<String>? _scienceSeen;
  Future<void>? _pending;

  Future<void> flush() => _pending ?? Future<void>.value();

  /// Randomly exhaust each category before starting another cycle. Serialized
  /// calls and persisted history prevent repeats across fast or fresh launches.
  Future<WelcomeTipPair> nextPair() {
    final preceding = _pending;
    final result = preceding == null
        ? Future.sync(_next)
        : preceding.then((_) => _next());
    final tail = result.then<void>((_) {}, onError: (_) {});
    _pending = tail;
    tail.then((_) {
      if (identical(_pending, tail)) _pending = null;
    });
    return result;
  }

  Future<WelcomeTipPair> _next() async {
    if (_motivationSeen == null || _scienceSeen == null) {
      final history = await _store.load();
      _motivationSeen = _validHistory(history.motivation, catalog.motivation);
      _scienceSeen = _validHistory(history.science, catalog.science);
    }
    final motivation = _pick(catalog.motivation, _motivationSeen!);
    final science = _pick(catalog.science, _scienceSeen!);
    try {
      await _store.save(
        WelcomeTipHistory(
          motivation: List.of(_motivationSeen!),
          science: List.of(_scienceSeen!),
        ),
      );
    } catch (_) {
      // Rotation remains valid for this process even when storage is unavailable.
      // A reading tip must never block entry to the user's app.
    }
    return WelcomeTipPair(
      motivation: motivation,
      science: science,
      source: catalog.sources[science.sourceId]!,
    );
  }

  List<String> _validHistory(List<String> history, List<WelcomeTip> tips) {
    final valid = tips.map((tip) => tip.id).toSet();
    return history.where(valid.contains).toSet().toList();
  }

  WelcomeTip _pick(List<WelcomeTip> tips, List<String> seen) {
    var available = tips.where((tip) => !seen.contains(tip.id)).toList();
    if (available.isEmpty) {
      final last = seen.lastOrNull;
      seen.clear();
      available = tips.length == 1
          ? tips
          : tips.where((tip) => tip.id != last).toList();
    }
    final selected = available[_random.nextInt(available.length)];
    seen.add(selected.id);
    return selected;
  }
}
