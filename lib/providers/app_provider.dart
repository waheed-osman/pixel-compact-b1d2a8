import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/image_item.dart';
import '../models/document_item.dart';
import '../models/saved_file_item.dart';
import '../models/scan_page.dart';
import '../services/compression_service.dart';
import '../services/pdf_service.dart';
import '../services/scanner_service.dart';
import '../services/storage_service.dart';

class AppProvider with ChangeNotifier {
  final List<ImageItem> _images = [];
  final List<DocumentItem> _documents = [];
  final List<SavedFileItem> _savedFiles = [];
  bool _isLoading = false;
  String _statusMessage = '';
  bool _isPro = false;

  // الماسح الضوئي
  final List<ScanPage> _scanPages = [];
  bool _isScanBusy = false;
  String _scanStatus = '';

  AppProvider() {
    _loadSavedFiles();
  }

  List<ScanPage> get scanPages => _scanPages;
  bool get isScanBusy => _isScanBusy;
  String get scanStatus => _scanStatus;

  List<ImageItem> get images => _images;
  List<DocumentItem> get documents => _documents;
  List<SavedFileItem> get savedFiles => _savedFiles;
  bool get isLoading => _isLoading;
  String get statusMessage => _statusMessage;
  bool get isPro => _isPro;

  void setPro(bool val) {
    _isPro = val;
    notifyListeners();
  }

  Future<void> addImages(List<ImageItem> newImages) async {
    // اختيار صور جديدة يستبدل القديمة غير المحفوظة، عشان المحرر ما يفتحش صورة قديمة
    _images
      ..clear()
      ..addAll(newImages);
    notifyListeners();
    for (var item in newImages) {
      _processImageCompression(item.id, item.quality, null);
    }
  }

  void removeImage(String id) {
    _images.removeWhere((img) => img.id == id);
    notifyListeners();
  }

  Future<void> addDocuments(List<DocumentItem> newDocs) async {
    _documents.addAll(newDocs);
    notifyListeners();
  }

  void removeDocument(String id) {
    _documents.removeWhere((doc) => doc.id == id);
    notifyListeners();
  }

  void updateDocumentName(String id, String newName) {
    final index = _documents.indexWhere((doc) => doc.id == id);
    if (index != -1 && newName.trim().isNotEmpty) {
      _documents[index].name = newName.trim();
      notifyListeners();
    }
  }

  void updateDocumentLayout(String id, DocumentLayoutMode mode) {
    final index = _documents.indexWhere((doc) => doc.id == id);
    if (index != -1) {
      _documents[index].layoutMode = mode;
      notifyListeners();
    }
  }

  Future<void> updateItemQuality(String id, int quality) async {
    final index = _images.indexWhere((img) => img.id == id);
    if (index == -1) return;
    _images[index].quality = quality;
    notifyListeners();
    await _processImageCompression(id, quality, null);
  }

  Future<void> updateItemTargetSize(String id, int targetSize) async {
    final index = _images.indexWhere((img) => img.id == id);
    if (index == -1) return;
    notifyListeners();
    await _processImageCompression(id, _images[index].quality, targetSize);
  }

  Future<void> toggleMetadata(String id, bool keep) async {
    final index = _images.indexWhere((img) => img.id == id);
    if (index == -1) return;
    _images[index].keepMetadata = keep;
    notifyListeners();
  }

  Future<void> _processImageCompression(String id, int quality, int? targetSize) async {
    final index = _images.indexWhere((img) => img.id == id);
    if (index == -1) return;

    _isLoading = true;
    _statusMessage = 'جاري ضغط الصورة...';
    notifyListeners();

    try {
      final item = _images[index];
      final compressed = await CompressionService.compressImage(
        inputBytes: item.originalBytes,
        quality: quality,
        targetSizeBytes: targetSize,
      );

      _images[index].compressedBytes = compressed;
      _images[index].compressedSize = compressed.length;
    } catch (e) {
      debugPrint('Compression error: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Uint8List?> exportAsPdf() async {
    if (_images.isEmpty) return null;
    _isLoading = true;
    _statusMessage = 'جاري إنشاء ملف PDF...';
    notifyListeners();

    try {
      final bytesList = _images.map((img) => img.compressedBytes ?? img.originalBytes).toList();
      final pdfBytes = await PdfService.generatePdfFromImages(bytesList);
      return pdfBytes;
    } catch (e) {
      debugPrint('PDF Generation error: $e');
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------
  // الملفات المحفوظة (بتتخزن على الهاتف وترجع تاني لما التطبيق يفتح)
  // ---------------------------------------------------------------------
  Future<void> _loadSavedFiles() async {
    try {
      final items = await StorageService.loadLibrary();
      if (items.isEmpty) return;
      final existingIds = _savedFiles.map((f) => f.id).toSet();
      for (final item in items) {
        if (!existingIds.contains(item.id)) {
          _savedFiles.add(item);
        }
      }
      _savedFiles.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      notifyListeners();
    } catch (e) {
      debugPrint('Load saved files error: $e');
    }
  }

  /// بيسجّل الملف في قسم "الملفات المحفوظة" (ويتخزن على الهاتف).
  /// للصور بيحفظ كمان في معرض الصور.
  /// الناتج: true لو الحفظ الأساسي نجح (المعرض للصور، أو تخزين التطبيق للـ PDF).
  Future<bool> saveAndRegisterFile({
    required String name,
    required Uint8List bytes,
    required SavedFileType type,
  }) async {
    try {
      bool galleryOk = true;
      if (type == SavedFileType.image) {
        galleryOk = await StorageService.saveImageBytes(bytes, name);
      }

      const uuid = Uuid();
      final savedItem = SavedFileItem(
        id: uuid.v4(),
        name: name,
        type: type,
        bytes: bytes,
        size: bytes.length,
        createdAt: DateTime.now(),
      );

      bool persisted = true;
      try {
        await StorageService.persistLibraryFile(savedItem);
      } catch (e) {
        persisted = false;
        debugPrint('Persist file error: $e');
      }

      _savedFiles.insert(0, savedItem);
      if (persisted) {
        await StorageService.saveLibraryIndex(_savedFiles);
      }
      notifyListeners();
      return type == SavedFileType.image ? galleryOk : persisted;
    } catch (e) {
      debugPrint('Error saving and registering file: $e');
      return false;
    }
  }

  void renameSavedFile(String id, String newName) {
    final index = _savedFiles.indexWhere((f) => f.id == id);
    if (index != -1 && newName.trim().isNotEmpty) {
      _savedFiles[index].name = newName.trim();
      StorageService.saveLibraryIndex(_savedFiles);
      notifyListeners();
    }
  }

  void removeSavedFile(String id) {
    final index = _savedFiles.indexWhere((f) => f.id == id);
    if (index == -1) return;
    final item = _savedFiles.removeAt(index);
    StorageService.deleteLibraryFile(item);
    StorageService.saveLibraryIndex(_savedFiles);
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // الماسح الضوئي
  // ---------------------------------------------------------------------

  /// بيضيف صفحات جديدة (تجهيز + اكتشاف الحواف). المعالجة بتتم بعد شاشة القص.
  /// الناتج: أرقام الصفحات الجديدة وعدد الصور اللي فشلت.
  Future<({List<String> ids, int failed})> addScanImages(List<Uint8List> rawImages) async {
    int failed = 0;
    final ids = <String>[];
    _isScanBusy = true;
    _scanStatus = 'جاري تجهيز الصفحات...';
    notifyListeners();

    const uuid = Uuid();
    for (final raw in rawImages) {
      try {
        final prepared = await ScannerService.prepare(raw);
        final page = ScanPage(
          id: uuid.v4(),
          sourceBytes: prepared.bytes,
          sourceWidth: prepared.width,
          sourceHeight: prepared.height,
          corners: prepared.corners,
        );
        _scanPages.add(page);
        ids.add(page.id);
        notifyListeners();
      } catch (e) {
        failed++;
        debugPrint('Scan prepare error: $e');
      }
    }

    _isScanBusy = false;
    notifyListeners();
    return (ids: ids, failed: failed);
  }

  Future<void> updateScanPage(
    String id, {
    List<double>? corners,
    ScanFilter? filter,
    int? turns,
  }) async {
    final index = _scanPages.indexWhere((p) => p.id == id);
    if (index == -1) return;
    final page = _scanPages[index];
    if (corners != null) page.corners = List<double>.from(corners);
    if (filter != null) page.filter = filter;
    if (turns != null) page.rotationTurns = ((turns % 4) + 4) % 4;

    final ver = ++page.version;
    _isScanBusy = true;
    _scanStatus = 'جاري تطبيق التعديلات...';
    notifyListeners();

    try {
      final result = await ScannerService.process(
        sourceBytes: page.sourceBytes,
        corners: page.corners,
        filter: page.filter,
        turns: page.rotationTurns,
      );
      if (ver == page.version) {
        page.resultBytes = result.bytes;
        page.resultWidth = result.width;
        page.resultHeight = result.height;
      }
    } catch (e) {
      debugPrint('Scan update error: $e');
    } finally {
      if (ver == page.version) {
        _isScanBusy = false;
        notifyListeners();
      }
    }
  }

  void removeScanPage(String id) {
    _scanPages.removeWhere((p) => p.id == id);
    notifyListeners();
  }

  void moveScanPage(String id, int delta) {
    final index = _scanPages.indexWhere((p) => p.id == id);
    if (index == -1) return;
    final newIndex = index + delta;
    if (newIndex < 0 || newIndex >= _scanPages.length) return;
    final page = _scanPages.removeAt(index);
    _scanPages.insert(newIndex, page);
    notifyListeners();
  }

  void clearScanPages() {
    _scanPages.clear();
    notifyListeners();
  }

  Future<Uint8List?> exportScanPdf() async {
    final ready = _scanPages.where((p) => p.resultBytes != null).toList();
    if (ready.isEmpty) return null;
    _isScanBusy = true;
    _scanStatus = 'جاري إنشاء ملف PDF...';
    notifyListeners();
    try {
      final results = ready
          .map((p) => ScanResult(
                bytes: p.resultBytes!,
                width: p.resultWidth,
                height: p.resultHeight,
              ))
          .toList();
      return await ScannerService.buildPdf(results);
    } catch (e) {
      debugPrint('Scan PDF error: $e');
      return null;
    } finally {
      _isScanBusy = false;
      notifyListeners();
    }
  }
}
