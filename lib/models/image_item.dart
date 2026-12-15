import 'dart:typed_data';

class ImageItem {
  final String id;
  final String name;
  final Uint8List originalBytes;
  int originalSize;
  Uint8List? compressedBytes;
  int? compressedSize;
  int quality; // 1 - 100
  bool keepMetadata;

  ImageItem({
    required this.id,
    required this.name,
    required this.originalBytes,
    required this.originalSize,
    this.compressedBytes,
    this.compressedSize,
    this.quality = 80,
    this.keepMetadata = false,
  });

  String get formattedOriginalSize => _formatSize(originalSize);
  String get formattedCompressedSize => compressedSize != null ? _formatSize(compressedSize!) : '--';

  String get savingsPercentage {
    if (compressedSize == null || originalSize == 0) return '0%';
    final diff = originalSize - compressedSize!;
    if (diff <= 0) return '0%';
    final pct = (diff / originalSize) * 100;
    return '${pct.toStringAsFixed(0)}%';
  }

  static String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes بايت';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} كيلوبايت';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} ميجابايت';
  }
}
