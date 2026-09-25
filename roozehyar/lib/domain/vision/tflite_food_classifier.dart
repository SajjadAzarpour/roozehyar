/// Offline food-label guessing with the bundled Google AIY TFLite model.
///
/// The model predicts a dish label only. Nutrients come from the app's local
/// food catalogue after a user confirms a mapped candidate and portion.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../food/food.dart';
import 'food_classifier.dart';

class TfliteFoodClassifier implements FoodClassifier {
  TfliteFoodClassifier();

  Future<_ModelRuntime>? _runtimeFuture;

  static const _modelAsset = 'assets/ml/1.tflite';
  static const _labelsAsset = 'assets/ml/labels.txt';
  static const _modelError =
      'مدل تشخیص روی این گوشی بارگذاری نشد؛ اسم غذا را دستی جستجو کن.';
  static const _imageError =
      'تصویر قابل‌خواندن نبود؛ یک عکس واضح‌تر بگیر یا غذا را دستی جستجو کن.';

  @override
  bool get isModelBacked => true;

  @override
  Future<ClassificationResult> classify(Uint8List imageBytes) async {
    if (imageBytes.isEmpty) {
      return const ClassificationResult([], messageFa: _imageError);
    }

    late final _ModelRuntime runtime;
    try {
      runtime = await (_runtimeFuture ??= _loadRuntime());
    } catch (_) {
      return const ClassificationResult([], messageFa: _modelError);
    }

    final inputShape = runtime.inputShape;
    late final Uint8List rgb;
    try {
      final prepared = await compute(
        _prepareImage,
        _ImageRequest(imageBytes, inputShape[1], inputShape[2]),
        debugLabel: 'prepare-food-photo',
      );
      if (prepared == null) {
        return const ClassificationResult([], messageFa: _imageError);
      }
      rgb = prepared;
    } catch (_) {
      return const ClassificationResult([], messageFa: _imageError);
    }

    late final Uint8List modelInput;
    try {
      modelInput = _encodeInput(
        rgb,
        runtime.inputType,
        runtime.inputScale,
        runtime.inputZeroPoint,
      );
    } catch (_) {
      return const ClassificationResult([], messageFa: _modelError);
    }

    final output = Uint8List(runtime.outputBytes);
    late final List<double> scores;
    try {
      await runtime.isolate.run(modelInput, output);
      scores = _decodeScores(
        output,
        runtime.outputType,
        runtime.outputScale,
        runtime.outputZeroPoint,
      );
    } catch (_) {
      return const ClassificationResult([], messageFa: _modelError);
    }

    final candidates = FoodLabelMapper.rank(
      runtime.labels,
      scores,
      FoodClassifierDataSource.foods(),
    );
    if (candidates.isEmpty) {
      return const ClassificationResult(
        [],
        messageFa:
            'این مدل برای این عکس غذای مناسبی حدس نزد؛ نام غذا را دستی جستجو کن.',
      );
    }
    return ClassificationResult(candidates);
  }

  Future<_ModelRuntime> _loadRuntime() async {
    Interpreter? interpreter;
    IsolateInterpreter? isolate;
    final options = InterpreterOptions()..threads = 2;
    try {
      final labels = (await rootBundle.loadString(_labelsAsset))
          .split(RegExp(r'\r?\n'))
          .where((line) => line.trim().isNotEmpty)
          .toList(growable: false);
      interpreter = await Interpreter.fromAsset(_modelAsset, options: options);
      final inputs = interpreter.getInputTensors();
      final outputs = interpreter.getOutputTensors();
      if (inputs.length != 1 || outputs.length != 1) {
        throw const FormatException('Expected one input and one output.');
      }
      final input = inputs.single;
      final output = outputs.single;
      final shape = input.shape;
      if (shape.length != 4 ||
          shape[0] != 1 ||
          shape[1] <= 0 ||
          shape[2] <= 0 ||
          shape[1] != shape[2] ||
          shape[3] != 3 ||
          output.numElements() != labels.length) {
        throw const FormatException('Model tensor metadata is unsupported.');
      }
      isolate = await IsolateInterpreter.create(address: interpreter.address);
      return _ModelRuntime(
        interpreter: interpreter,
        isolate: isolate,
        labels: labels,
        inputShape: shape,
        inputType: input.type,
        inputScale: input.params.scale,
        inputZeroPoint: input.params.zeroPoint,
        outputBytes: output.numBytes(),
        outputType: output.type,
        outputScale: output.params.scale,
        outputZeroPoint: output.params.zeroPoint,
      );
    } catch (_) {
      await isolate?.close();
      interpreter?.close();
      rethrow;
    } finally {
      options.delete();
    }
  }

  static Uint8List _encodeInput(
    Uint8List rgb,
    TensorType type,
    double scale,
    int zeroPoint,
  ) {
    switch (type) {
      case TensorType.float32:
        final bytes = Uint8List(rgb.length * 4);
        final data = ByteData.sublistView(bytes);
        for (var i = 0; i < rgb.length; i++) {
          data.setFloat32(i * 4, rgb[i] / 255.0, Endian.little);
        }
        return bytes;
      case TensorType.uint8:
        if (scale <= 0) return Uint8List.fromList(rgb);
        return Uint8List.fromList([
          for (final channel in rgb)
            ((channel / 255.0 / scale + zeroPoint).round()).clamp(0, 255),
        ]);
      case TensorType.int8:
        if (scale <= 0) {
          return Int8List.fromList([
            for (final channel in rgb) channel - 128,
          ]).buffer.asUint8List();
        }
        return Int8List.fromList([
          for (final channel in rgb)
            ((channel / 255.0 / scale + zeroPoint).round()).clamp(-128, 127),
        ]).buffer.asUint8List();
      default:
        throw UnsupportedError('Unsupported food model input type: $type');
    }
  }

  static List<double> _decodeScores(
    Uint8List bytes,
    TensorType type,
    double scale,
    int zeroPoint,
  ) {
    final data = ByteData.sublistView(bytes);
    late final List<double> values;
    switch (type) {
      case TensorType.float32:
        values = List<double>.generate(
          bytes.length ~/ 4,
          (i) => data.getFloat32(i * 4, Endian.little),
          growable: false,
        );
        break;
      case TensorType.uint8:
        values = List<double>.generate(
          bytes.length,
          (i) =>
              scale > 0 ? (bytes[i] - zeroPoint) * scale : bytes[i].toDouble(),
          growable: false,
        );
        break;
      case TensorType.int8:
        values = List<double>.generate(
          bytes.length,
          (i) => scale > 0
              ? (data.getInt8(i) - zeroPoint) * scale
              : data.getInt8(i).toDouble(),
          growable: false,
        );
        break;
      default:
        throw UnsupportedError('Unsupported food model output type: $type');
    }
    if (values.any((value) => !value.isFinite)) {
      throw const FormatException('Food model returned a non-finite score.');
    }
    final maxScore = values.isEmpty
        ? 0.0
        : values.reduce((a, b) => a > b ? a : b);
    if (values.any((value) => value < 0) || maxScore > 1.0001) {
      final maxValue = maxScore;
      final exponents = values.map((v) => math.exp(v - maxValue)).toList();
      final sum = exponents.fold<double>(0, (a, b) => a + b);
      return [for (final value in exponents) value / sum];
    }
    return values;
  }
}

/// Maps recognized labels to locally stored nutrition facts. Exact class
/// mappings are preferred; unsupported model classes are sent to manual search.
class FoodLabelMapper {
  FoodLabelMapper._();

  static const Map<String, String> _knownLabels = {
    'ash reshteh': 'ash-reshteh',
    'baghali ghatogh': 'baghali-gatuk',
    'fesenjan': 'fesenan',
    'jujeh kabab': 'joojeh-kabab',
    'joojeh kabab': 'joojeh-kabab',
    'kebab': 'koobideh',
    'koobideh kebab': 'koobideh',
    'chicken kebab': 'joojeh-kabab',
    'white rice': 'chelo',
    'plain rice': 'chelo',
    'cooked rice': 'chelo',
    'basmati rice': 'chelo',
    'fried rice': 'chelo',
    'rice pudding': 'shole-zard',
    'chicken': 'morgh',
    'roast chicken': 'morgh',
    'fried chicken': 'morgh',
    'chicken breast': 'morghe-bartar',
    'grilled chicken': 'morgh-zaferani',
    'steak': 'goosht-gav',
    'beef steak': 'goosht-gav',
    'grilled beef': 'goosht-gav',
    'lamb': 'goosht-galeh',
    'lamb kebab': 'kabab-barreh',
    'fish': 'mah-sorkh-karde',
    'fried fish': 'mah-sorkh-karde',
    'salmon': 'mah-salmon',
    'grilled salmon': 'mah-salmon',
    'tuna': 'ton-mahi',
    'tuna fish': 'ton-mahi',
    'egg': 'tokhm-morgh',
    'boiled egg': 'tokhm-morgh',
    'fried egg': 'nimroo',
    'omelet': 'omelet-sabzi',
    'omelette': 'omelet-sabzi',
    'yogurt': 'mast',
    'greek yogurt': 'mast-chekideh',
    'salad': 'salad-fasl',
    'garden salad': 'salad-fasl',
    'green salad': 'salad-fasl',
    'greek salad': 'salad-fasl',
    'cobb salad': 'salad-fasl',
    'cucumber salad': 'salad-shirazi',
    'banana': 'moz',
    'apple': 'seeb',
    'orange': 'porteghal',
    'date': 'khorma',
    'dates': 'khorma',
    'almond': 'badam',
    'walnut': 'gardu',
    'pistachio': 'pesteh',
    'cashew': 'badam-hindi',
    'white bread': 'nan-fantari',
    'bread': 'nan-fantari',
    'baguette': 'nan-fantari',
    'flatbread': 'nan-lavash',
    'pita': 'nan-lavash',
    'naan': 'nan-sangak',
    'french fries': 'chips',
    'potato chips': 'chips',
    'chips': 'chips',
    'ice cream': 'bastani',
    'cake': 'cake',
    'chocolate cake': 'cake',
    'cookie': 'biskit',
    'biscuit': 'biskit',
    'halva': 'halva',
    'soup': 'sup-jow',
    'vegetable soup': 'sup-sabzij',
    'lentil': 'adas',
    'lentils': 'adas',
    'chickpea': 'nakhod',
    'chickpeas': 'nakhod',
    'beans': 'loobia',
    'bean': 'loobia',
    'tomato': 'gojeh-sabze',
    'cucumber': 'khiar',
    'lettuce': 'kahoo',
    'spinach': 'esfenaj',
    'ghormeh sabzi': 'ghormeh-sabzi',
    'gheimeh': 'gheimeh',
    'halim': 'halim-gandom',
    'ash reshteh soup': 'ash-reshteh',
  };

  static String normalize(String value) {
    var normalized = value.toLowerCase();
    const accents = {
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'ā': 'a',
      'ç': 'c',
      'ď': 'd',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'ē': 'e',
      'í': 'i',
      'ì': 'i',
      'î': 'i',
      'ï': 'i',
      'ı': 'i',
      'ñ': 'n',
      'ó': 'o',
      'ò': 'o',
      'ô': 'o',
      'ö': 'o',
      'ō': 'o',
      'ř': 'r',
      'ş': 's',
      'š': 's',
      'ú': 'u',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ū': 'u',
      'ý': 'y',
      'ž': 'z',
    };
    for (final entry in accents.entries) {
      normalized = normalized.replaceAll(entry.key, entry.value);
    }
    return normalized.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }

  static Food? match(String label, Iterable<Food> foods) {
    final key = normalize(label);
    if (key.isEmpty || key == 'background') return null;
    final id = _knownLabels[key] ?? key.replaceAll(' ', '-');
    for (final food in foods) {
      if (food.id == id) return food;
      if (normalize(food.nameFa) == key ||
          food.aliases.any((alias) => normalize(alias) == key)) {
        return food;
      }
    }
    return null;
  }

  static List<ClassifiedCandidate> rank(
    List<String> labels,
    List<double> scores,
    Iterable<Food> foods, {
    int limit = 3,
  }) {
    if (labels.length != scores.length || limit <= 0) return const [];
    final knownFoods = foods.toList(growable: false);
    final candidates = <String, ClassifiedCandidate>{};
    for (var index = 0; index < labels.length; index++) {
      final score = scores[index];
      if (!score.isFinite || score < 0 || score > 1) continue;
      final food = match(labels[index], knownFoods);
      if (food == null) continue;
      final previous = candidates[food.id];
      if (previous == null || score > previous.score) {
        candidates[food.id] = ClassifiedCandidate(
          food,
          score,
          modelLabel: labels[index],
        );
      }
    }
    final ranked = candidates.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    return ranked.take(limit).toList(growable: false);
  }
}

class _ImageRequest {
  const _ImageRequest(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width;
  final int height;
}

Uint8List? _prepareImage(_ImageRequest request) {
  return FoodPhotoPreprocessor.resizeToRgb(
    request.bytes,
    width: request.width,
    height: request.height,
  );
}

class FoodPhotoPreprocessor {
  FoodPhotoPreprocessor._();

  @visibleForTesting
  static Uint8List? resizeToRgb(
    Uint8List bytes, {
    required int width,
    required int height,
  }) {
    if (width <= 0 || width != height) {
      throw const FormatException('The model image input must be square.');
    }
    late final img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      return null;
    }
    if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
      return null;
    }
    final oriented = img.bakeOrientation(decoded);
    final resized = img.copyResizeCropSquare(
      oriented,
      size: width,
      interpolation: img.Interpolation.linear,
    );
    final rgb = Uint8List(width * height * 3);
    var offset = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final pixel = resized.getPixel(x, y);
        rgb[offset++] = pixel.r.round().clamp(0, 255);
        rgb[offset++] = pixel.g.round().clamp(0, 255);
        rgb[offset++] = pixel.b.round().clamp(0, 255);
      }
    }
    return rgb;
  }
}

class _ModelRuntime {
  const _ModelRuntime({
    required this.interpreter,
    required this.isolate,
    required this.labels,
    required this.inputShape,
    required this.inputType,
    required this.inputScale,
    required this.inputZeroPoint,
    required this.outputBytes,
    required this.outputType,
    required this.outputScale,
    required this.outputZeroPoint,
  });

  // Keep the interpreter alive for the isolate's lifetime.
  final Interpreter interpreter;
  final IsolateInterpreter isolate;
  final List<String> labels;
  final List<int> inputShape;
  final TensorType inputType;
  final double inputScale;
  final int inputZeroPoint;
  final int outputBytes;
  final TensorType outputType;
  final double outputScale;
  final int outputZeroPoint;
}
