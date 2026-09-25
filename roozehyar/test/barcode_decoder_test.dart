import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roozehyar/domain/barcode/barcode_decoder.dart';

void main() {
  test('malformed camera bytes return no barcode instead of throwing', () {
    expect(decodeFoodBarcode(Uint8List.fromList([0, 1, 2, 3, 4, 5])), isNull);
    expect(
      decodeFoodBarcodeFromLuma(
        Uint8List.fromList([0, 1, 2]),
        width: 2,
        height: 2,
      ),
      isNull,
    );
  });
}
