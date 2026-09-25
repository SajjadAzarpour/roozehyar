// Food image recognition classifier contract + mock determinism (§5.8).
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/data/food_db.dart';
import 'package:roozehyar/domain/food/food.dart';
import 'package:roozehyar/domain/vision/food_classifier.dart';

void main() {
  setUpAll(() => FoodClassifierDataSource.foods = () => bundledFoods);

  group('MockFoodClassifier', () {
    final classifier = const MockFoodClassifier();

    test('same bytes → same candidates (deterministic)', () async {
      final bytes = Uint8List.fromList(List.generate(64, (i) => i * 7 % 251));
      final a = await classifier.classify(bytes);
      final b = await classifier.classify(bytes);
      expect(a.candidates.map((c) => c.food.id),
          b.candidates.map((c) => c.food.id));
      expect(a.lowConfidence, b.lowConfidence);
    });

    test('returns up to 3 valid foods with decreasing scores', () async {
      for (var s = 0; s < 20; s++) {
        final bytes =
            Uint8List.fromList(List.generate(32, (i) => (i * 31 + s) % 256));
        final r = await classifier.classify(bytes);
        expect(r.candidates.length, inInclusiveRange(1, 3));
        for (var i = 0; i < r.candidates.length; i++) {
          final c = r.candidates[i];
          expect(
              bundledFoods.any((f) => f.id == c.food.id), isTrue,
              reason: 'candidates must be real database foods');
          expect(c.score, inInclusiveRange(0.0, 1.0));
          if (i > 0) expect(c.score, lessThan(r.candidates[i - 1].score));
        }
      }
    });

    test('empty pool → empty result flagged low confidence', () async {
      FoodClassifierDataSource.foods = () => const [];
      final r = await classifier.classify(Uint8List.fromList([1, 2, 3]));
      expect(r.isEmpty, isTrue);
      expect(r.lowConfidence, isTrue);
    });

    test('photo candidates are never labelled high confidence', () async {
      for (var s = 0; s < 30; s++) {
        final bytes =
            Uint8List.fromList(List.generate(24, (i) => (i * 97 + s * 13) % 256));
        final r = await classifier.classify(bytes);
        for (final c in r.candidates) {
          expect(c.confidence == Confidence.high, isFalse);
        }
      }
    });
  });

  group('ClassificationResult', () {
    final f = bundledFoods.first;
    test('low-confidence threshold matches spec §5.8', () {
      final hot = ClassificationResult([ClassifiedCandidate(f, 0.40)]);
      final cold = ClassificationResult([ClassifiedCandidate(f, 0.39)]);
      expect(hot.lowConfidence, isFalse);
      expect(cold.lowConfidence, isTrue);
    });
  });
}
