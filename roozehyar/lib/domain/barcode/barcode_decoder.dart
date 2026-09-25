/// Offline barcode decoding for still images captured by the device camera.
///
/// This deliberately uses the pure-Dart ZXing port so the release build does
/// not pull a network-backed product database or a native scanner SDK.
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing_lib/common.dart';
import 'package:zxing_lib/zxing.dart';

/// Decode the first product/QR barcode found in [bytes].
///
/// Camera images are normalised for EXIF orientation and capped before the
/// CPU-heavy decoder runs. A null result is expected when the barcode is out
/// of focus, too small, or uses an unsupported symbology.
String? decodeFoodBarcode(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final oriented = img.bakeOrientation(decoded);
  final image = oriented.width > 1600 || oriented.height > 1600
      ? img.copyResize(
          oriented,
          width: oriented.width >= oriented.height ? 1600 : null,
          height: oriented.height > oriented.width ? 1600 : null,
        )
      : oriented;
  final rgba = image
      .convert(numChannels: 4)
      .getBytes(order: img.ChannelOrder.rgba);
  final pixels = <int>[];
  for (var i = 0; i < rgba.length; i += 4) {
    // RGBLuminanceSource accepts packed 0x00RRGGBB pixels.
    pixels.add((rgba[i] << 16) | (rgba[i + 1] << 8) | rgba[i + 2]);
  }
  return _decodeSource(RGBLuminanceSource(image.width, image.height, pixels));
}

/// Decode a camera Y/luminance plane without converting the whole frame to
/// RGB. The live scanner uses this path to keep each throttled frame cheap.
String? decodeFoodBarcodeFromLuma(
  Uint8List yuvData, {
  required int width,
  required int height,
}) {
  if (width <= 0 || height <= 0 || yuvData.length < width * height) {
    return null;
  }
  try {
    return _decodeSource(PlanarYUVLuminanceSource(yuvData, width, height));
  } on Exception {
    return null;
  }
}

String? _decodeSource(LuminanceSource source) {
  final bitmap = BinaryBitmap(HybridBinarizer(source));
  final hints = DecodeHint(
    tryHarder: true,
    alsoInverted: true,
    possibleFormats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.qrCode,
    ],
  );
  try {
    return MultiFormatReader().decode(bitmap, hints).text.trim();
  } on Exception {
    return null;
  }
}
