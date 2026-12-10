import 'dart:typed_data';

import 'package:eira_dart/src/codec.dart';
import 'package:test/test.dart';

void main() {
  test('encodes the arguments for double(21)', () {
    expect(EiraCodec.encode([21]), [
      4, 1, 0, 0, 0,                  // List with one item
      1, 0, 0, 0, 0, 0, 0, 0x35, 0x40, // Num 21
    ]);
  });

  test('decodes the result returned by double(21)', () {
    final bytes = Uint8List.fromList([1, 0, 0, 0, 0, 0, 0, 0x45, 0x40]);
    expect(EiraCodec.decode(bytes), 42.0);
  });

  test('keeps the cursor aligned across nested values and UTF-8 text', () {
    final value = {
      'items': [null, true, '', '猫', 21.5],
    };
    expect(EiraCodec.decode(EiraCodec.encode(value)), value);
  });
}