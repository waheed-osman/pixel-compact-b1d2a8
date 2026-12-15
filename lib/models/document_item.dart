import 'dart:typed_data';

enum DocumentLayoutMode {
  single, // فردي (صورة واحدة في الصفحة)
  dual,   // زوجي (صورتان متجاورتان)
  grid    // متعدد (شبكة مستندات)
}

class DocumentItem {
  final String id;
  String name;
  final Uint8List originalBytes;
  final int originalSize;
  DocumentLayoutMode layoutMode;
  int pageOrder;

  DocumentItem({
    required this.id,
    required this.name,
    required this.originalBytes,
    required this.originalSize,
    this.layoutMode = DocumentLayoutMode.single,
    this.pageOrder = 0,
  });

  String get formattedSize {
    if (originalSize < 1024) return '$originalSize بايت';
    if (originalSize < 1024 * 1024) return '${(originalSize / 1024).toStringAsFixed(1)} كيلوبايت';
    return '${(originalSize / (1024 * 1024)).toStringAsFixed(2)} ميجابايت';
  }
}
