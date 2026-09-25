/// On-device approximate food photo recognition.
///
/// Contract with the UI: a classifier proposes *candidates*, never a certain
/// answer, and never infers weight from the photo — portion + oil level are
/// confirmed by the user through the existing portion editor.
///
/// Production uses the bundled general food model; its guessed labels are
/// mapped to local nutrition records, and unsupported labels go to search.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';

import '../food/food.dart';

/// One recognition candidate: a food from the database + model score in 0..1.
class ClassifiedCandidate {
  const ClassifiedCandidate(this.food, this.score, {this.modelLabel});
  final Food food;
  final double score;
  final String? modelLabel;

  /// Coarse confidence bucket for chips, mirroring §5.5 labels. Scores are
  /// model probabilities, so a photo result is never `high` unless the top
  /// candidate dominates the field.
  Confidence get confidence {
    if (score >= 0.75) return Confidence.medium;
    return Confidence.estimated;
  }
}

/// Top-k candidates for a captured photo.
class ClassificationResult {
  const ClassificationResult(this.candidates, {this.messageFa});
  final List<ClassifiedCandidate> candidates;
  final String? messageFa;

  /// Spec §5.8: below this top-score the model must not claim recognition;
  /// the UI falls back to manual search instead.
  static const lowConfidenceThreshold = 0.40;

  bool get isEmpty => candidates.isEmpty;
  bool get lowConfidence =>
      isEmpty || candidates.first.score < lowConfidenceThreshold;

  static const empty = ClassificationResult([]);
}

abstract class FoodClassifier {
  Future<ClassificationResult> classify(Uint8List imageBytes);

  /// Whether this implementation is backed by a trained image model.
  ///
  /// Production photo results come from the bundled model.
  bool get isModelBacked => false;

  /// Safe default; production startup installs the bundled model.
  static FoodClassifier instance = const UnavailableFoodClassifier();
}

/// Fails to manual search instead of fabricating a recognition result.
class UnavailableFoodClassifier implements FoodClassifier {
  const UnavailableFoodClassifier();

  @override
  bool get isModelBacked => false;

  @override
  Future<ClassificationResult> classify(Uint8List imageBytes) async =>
      const ClassificationResult(
        [],
        messageFa: 'تشخیص عکس در دسترس نیست؛ اسم غذا را دستی جستجو کن.',
      );
}

/// Deterministic fake for isolated tests. It is never selected at app startup.
class MockFoodClassifier implements FoodClassifier {
  const MockFoodClassifier();

  @override
  bool get isModelBacked => false;

  @visibleForTesting
  static int seedFor(Uint8List bytes) {
    var h = 0x811c9dc5; // FNV-1a, stable across runs
    for (final b in bytes) {
      h = ((h ^ b) * 0x01000193) & 0x7fffffff;
    }
    return h;
  }

  @override
  Future<ClassificationResult> classify(Uint8List imageBytes) async {
    final pool = FoodClassifierDataSource.foods();
    if (pool.isEmpty) return ClassificationResult.empty;
    final rnd = Random(seedFor(imageBytes));
    // ~15 % of photos land in the low-confidence branch so the manual-search
    // fallback stays exercised; mirrors real-model uncertainty.
    final weak = rnd.nextDouble() < 0.15;
    final shuffled = [...pool]..shuffle(rnd);
    final picks = <Food>[];
    // Prefer visually distinct dishes across groups for plausibility.
    for (final f in shuffled) {
      if (picks.length == 3) break;
      if (picks.any((p) => p.group == f.group)) continue;
      picks.add(f);
    }
    if (picks.isEmpty) return ClassificationResult.empty;
    // Softmax-like decreasing scores; weak runs keep everything < threshold.
    final top = weak
        ? 0.18 + rnd.nextDouble() * 0.18
        : 0.45 + rnd.nextDouble() * 0.40;
    final scored = <ClassifiedCandidate>[];
    var s = top;
    for (final f in picks) {
      scored.add(ClassifiedCandidate(f, s));
      s = max(0.05, s * (0.35 + rnd.nextDouble() * 0.2));
    }
    return ClassificationResult(scored);
  }
}

/// Provides the local food database to classifiers without a BuildContext.
/// Populated once at app boot, right after AppState.boot(); a provider (not a
/// snapshot) keeps user-created foods available to the classifier.
class FoodClassifierDataSource {
  FoodClassifierDataSource._();
  static List<Food> Function() foods = () => const [];
}
