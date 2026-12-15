import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

class CompressionParams {
  final Uint8List inputBytes;
  final int quality;
  final int? targetSizeBytes;

  const CompressionParams({
    required this.inputBytes,
    required this.quality,
    this.targetSizeBytes,
  });
}

img.Image _flattenOnWhite(img.Image src) {
  if (src.numChannels != 4) return src;
  final out = img.Image(width: src.width, height: src.height);
  for (int y = 0; y < src.height; y++) {
    for (int x = 0; x < src.width; x++) {
      final p = src.getPixel(x, y);
      final a = p.a.toDouble() / 255.0;
      out.setPixelRgb(
        x,
        y,
        (p.r * a + 255 * (1 - a)).round(),
        (p.g * a + 255 * (1 - a)).round(),
        (p.b * a + 255 * (1 - a)).round(),
      );
    }
  }
  return out;
}

Uint8List _computeCompression(CompressionParams params) {
  final decodedImage = img.decodeImage(params.inputBytes);
  if (decodedImage == null) {
    throw Exception('فشل فك تشفير الصورة');
  }

  // Ensure proper orientation / fix rotation issues or color artifacts if needed,
  // bake orientation or normalize image channels
  // الصور الشفافة (PNG) بنحطها على خلفية بيضاء، وإلا JPEG بيخلي الشفاف أسود
  final orientedImage = _flattenOnWhite(img.bakeOrientation(decodedImage));

  int currentQuality = params.quality;
  Uint8List encoded = Uint8List(0);

  if (params.targetSizeBytes != null && params.targetSizeBytes! > 0) {
    currentQuality = 90;
    for (int q = 90; q >= 10; q -= 10) {
      encoded = Uint8List.fromList(img.encodeJpg(orientedImage, quality: q));
      if (encoded.length <= params.targetSizeBytes!) {
        return encoded;
      }
    }
    var resized = orientedImage;
    for (double scale = 0.8; scale >= 0.3; scale -= 0.1) {
      final newWidth = (orientedImage.width * scale).toInt();
      resized = img.copyResize(orientedImage, width: newWidth);
      encoded = Uint8List.fromList(img.encodeJpg(resized, quality: 50));
      if (encoded.length <= params.targetSizeBytes!) {
        return encoded;
      }
    }
    return encoded;
  } else {
    encoded = Uint8List.fromList(img.encodeJpg(orientedImage, quality: currentQuality));
    return encoded;
  }
}

class CompressionService {
  static Future<Uint8List> compressImage({
    required Uint8List inputBytes,
    required int quality,
    int? targetSizeBytes,
  }) async {
    final params = CompressionParams(
      inputBytes: inputBytes,
      quality: quality,
      targetSizeBytes: targetSizeBytes,
    );
    return await compute(_computeCompression, params);
  }
}
