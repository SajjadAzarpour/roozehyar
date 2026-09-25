import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:roozehyar/data/food_db.dart';
import 'package:roozehyar/domain/vision/tflite_food_classifier.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled model and ordered labels are present and aligned', () async {
    final model = await rootBundle.load('assets/ml/1.tflite');
    expect(model.lengthInBytes, greaterThan(1000000));
    expect(
      String.fromCharCodes(List.generate(4, (i) => model.getUint8(4 + i))),
      'TFL3',
    );

    final labels = (await rootBundle.loadString(
      'assets/ml/labels.txt',
    )).split(RegExp(r'\r?\n')).where((line) => line.trim().isNotEmpty).toList();
    expect(labels, hasLength(2024));
    expect(labels.first, '__background__');
  });

  test('model labels map to the nearest local nutrition entries', () {
    expect(FoodLabelMapper.match('White rice', bundledFoods)?.id, 'chelo');
    expect(FoodLabelMapper.match('Fesenjān', bundledFoods)?.id, 'fesenan');
    expect(
      FoodLabelMapper.match('Ash reshteh', bundledFoods)?.id,
      'ash-reshteh',
    );
    expect(FoodLabelMapper.match('unlisted dish', bundledFoods), isNull);
  });

  test(
    'ranking skips unknown labels, deduplicates matches, and keeps top 3',
    () {
      final candidates = FoodLabelMapper.rank(
        const [
          '__background__',
          'unmapped dish',
          'White rice',
          'Cooked rice',
          'Ghormeh sabzi',
          'Fesenjan',
          'Chicken breast',
        ],
        const [0.98, 0.8, 0.72, 0.69, 0.61, 0.52, 0.40],
        bundledFoods,
      );

      expect(candidates, hasLength(3));
      expect(candidates.map((candidate) => candidate.food.id), [
        'chelo',
        'ghormeh-sabzi',
        'fesenan',
      ]);
      expect(candidates.first.modelLabel, 'White rice');
      expect(candidates[0].score, greaterThan(candidates[1].score));
    },
  );

  test('invalid image bytes produce a safe decode failure', () {
    expect(
      FoodPhotoPreprocessor.resizeToRgb(
        Uint8List.fromList([0, 1, 2, 3]),
        width: 8,
        height: 8,
      ),
      isNull,
    );
  });

  test('image preprocessing returns center-cropped RGB model input', () {
    final source = img.Image(width: 20, height: 10);
    source.setPixelRgb(0, 0, 255, 0, 0);
    source.setPixelRgb(19, 9, 0, 0, 255);
    final png = Uint8List.fromList(img.encodePng(source));

    final prepared = FoodPhotoPreprocessor.resizeToRgb(
      png,
      width: 8,
      height: 8,
    );

    expect(prepared, isNotNull);
    expect(prepared, hasLength(8 * 8 * 3));
  });
}
