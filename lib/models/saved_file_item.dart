import 'dart:typed_data';

enum SavedFileType {
  image,
  pdf,
  document
}

class SavedFileItem {
  final String id;
  String name;
  final SavedFileType type;
  final Uint8List bytes;
  final int size;
  final DateTime createdAt;

  SavedFileItem({
    required this.id,
    required this.name,
    required this.type,
    required this.bytes,
    required this.size,
    required this.createdAt,
  });

  /// اسم الملف داخل مخزن التطبيق (بالـ id عشان الأسماء العربية ما تبوظش)
  String get storedFileName => '$id.${type == SavedFileType.image ? 'jpg' : 'pdf'}';

  factory SavedFileItem.fromJson(Map<String, dynamic> json, Uint8List bytes) {
    final typeIndex = json['type'] as int;
    final safeIndex = (typeIndex >= 0 && typeIndex < SavedFileType.values.length) ? typeIndex : 1;
    return SavedFileItem(
      id: json['id'] as String,
      name: json['name'] as String,
      type: SavedFileType.values[safeIndex],
      bytes: bytes,
      size: bytes.length,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }

  String get formattedSize {
    if (size < 1024) return '$size بايت';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} كيلوبايت';
    return '${(size / (1024 * 1024)).toStringAsFixed(2)} ميجابايت';
  }

  String get typeLabel {
    switch (type) {
      case SavedFileType.image:
        return 'صورة مضغوطة';
      case SavedFileType.pdf:
        return 'ملف PDF';
      case SavedFileType.document:
        return 'مستند';
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.index,
        'size': size,
        'createdAt': createdAt.toIso8601String(),
      };
}
