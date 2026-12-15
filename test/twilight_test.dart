import 'package:flutter_test/flutter_test.dart';
import 'package:pixel_compact/models/image_item.dart';
import 'dart:typed_data';

void main() {
  test('ImageItem formatting tests', () {
    final item = ImageItem(
      id: '1',
      name: 'test.jpg',
      originalBytes: Uint8List.fromList([1, 2, 3]),
      originalSize: 2048,
      compressedSize: 1024,
    );

    expect(item.formattedOriginalSize, '2.0 كيلوبايت');
    expect(item.formattedCompressedSize, '1.0 كيلوبايت');
    expect(item.savingsPercentage, '50%');
  });
}
