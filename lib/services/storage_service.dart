import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/saved_file_item.dart';

class StorageService {
  static const String _libraryIndexKey = 'saved_files_index_v1';

  /// تنظيف اسم الملف مع الحفاظ على الحروف العربية
  /// (النسخة القديمة كانت بتمسح الحروف العربية من الاسم)
  static String _cleanFileName(String name, {String fallback = 'ملف'}) {
    var clean = name.replaceAll(RegExp(r'[^\w\s\.\-\u0600-\u06FF]+'), '').trim();
    if (clean.isEmpty) clean = fallback;
    return clean;
  }

  // ----- مخزن "الملفات المحفوظة" الدائم داخل التطبيق -----

  static Future<Directory> _libraryDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/saved_files');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static Future<void> persistLibraryFile(SavedFileItem item) async {
    final dir = await _libraryDir();
    await File('${dir.path}/${item.storedFileName}').writeAsBytes(item.bytes, flush: true);
  }

  static Future<void> deleteLibraryFile(SavedFileItem item) async {
    try {
      final dir = await _libraryDir();
      final file = File('${dir.path}/${item.storedFileName}');
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('Delete library file error: $e');
    }
  }

  static Future<void> saveLibraryIndex(List<SavedFileItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _libraryIndexKey,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('Save library index error: $e');
    }
  }

  static Future<List<SavedFileItem>> loadLibrary() async {
    final result = <SavedFileItem>[];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_libraryIndexKey);
      if (raw == null || raw.isEmpty) return result;
      final list = jsonDecode(raw) as List;
      final dir = await _libraryDir();
      for (final entry in list) {
        try {
          final json = Map<String, dynamic>.from(entry as Map);
          final probe = SavedFileItem.fromJson(json, Uint8List(0));
          final file = File('${dir.path}/${probe.storedFileName}');
          if (await file.exists()) {
            final bytes = await file.readAsBytes();
            result.add(SavedFileItem.fromJson(json, bytes));
          }
        } catch (e) {
          debugPrint('Skip bad library entry: $e');
        }
      }
    } catch (e) {
      debugPrint('Load library error: $e');
    }
    return result;
  }

  // ----- حفظ في معرض الصور -----

  static Future<bool> saveImageBytes(Uint8List bytes, String name) async {
    try {
      final hasAccess = await Gal.hasAccess();
      if (!hasAccess) {
        final granted = await Gal.requestAccess();
        if (!granted) return false;
      }

      // Clean file name and extension
      String cleanName = _cleanFileName(name, fallback: 'image');
      if (!cleanName.toLowerCase().endsWith('.jpg') && !cleanName.toLowerCase().endsWith('.jpeg')) {
        cleanName = '$cleanName.jpg';
      }

      final tempDir = await getTemporaryDirectory();
      final filePath = '${tempDir.path}/$cleanName';
      final file = File(filePath);
      await file.writeAsBytes(bytes);

      await Gal.putImage(file.path);
      return true;
    } catch (e) {
      debugPrint('Gal save error: $e');
      try {
        final appDir = await getApplicationDocumentsDirectory();
        String cleanName = _cleanFileName(name, fallback: 'image');
        if (!cleanName.toLowerCase().endsWith('.jpg') && !cleanName.toLowerCase().endsWith('.jpeg')) {
          cleanName = '$cleanName.jpg';
        }
        final savedFile = File('${appDir.path}/pixel_compact_$cleanName');
        await savedFile.writeAsBytes(bytes);
        return true;
      } catch (innerE) {
        debugPrint('Fallback save error: $innerE');
        return false;
      }
    }
  }

  static Future<bool> saveDocumentBytes(Uint8List bytes, String name) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      String cleanName = name.replaceAll(RegExp(r'[^\w\s\.-]+'), '');
      if (!cleanName.toLowerCase().endsWith('.pdf') && !cleanName.toLowerCase().endsWith('.jpg') && !cleanName.toLowerCase().endsWith('.png')) {
        cleanName = '$cleanName.pdf';
      }
      final savedFile = File('${appDir.path}/pixel_compact_doc_$cleanName');
      await savedFile.writeAsBytes(bytes);
      return true;
    } catch (e) {
      debugPrint('Document save error: $e');
      return false;
    }
  }
}
