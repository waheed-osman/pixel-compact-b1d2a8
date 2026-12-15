import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../models/saved_file_item.dart';
import '../models/scan_page.dart';
import '../providers/app_provider.dart';
import 'scan_crop_screen.dart';
import 'scan_edit_screen.dart';

/// قسم الماسح الضوئي: تصوير/اختيار صفحات، قص تلقائي، فلاتر، وتصدير PDF
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _picking = false;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _stamp() {
    final n = DateTime.now();
    String t(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${t(n.month)}${t(n.day)}_${t(n.hour)}${t(n.minute)}';
  }

  Future<void> _addRaw(List<Uint8List> raws) async {
    if (!mounted) return;
    final provider = context.read<AppProvider>();
    final res = await provider.addScanImages(raws);
    if (res.failed > 0) {
      _snack('تعذر تجهيز ${res.failed} صورة');
    }
    // شاشة القص بتظهر لكل صورة جديدة على طول: عدّل الحواف وأكّد ✓،
    // أو إلغاء ✗ عشان تكمل بالحواف المكتشفة تلقائياً
    for (final id in res.ids) {
      bool? applied;
      if (mounted) {
        applied = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => ScanCropScreen(pageId: id)),
        );
      }
      if (applied != true) {
        await provider.updateScanPage(id);
      }
    }
  }

  Future<void> _capture() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final file = await _picker.pickImage(source: ImageSource.camera, imageQuality: 100);
      if (file != null) {
        final bytes = await file.readAsBytes();
        await _addRaw([bytes]);
      }
    } catch (_) {
      _snack('حدث خطأ أثناء التقاط الصورة بالكاميرا');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final files = await _picker.pickMultiImage(imageQuality: 100);
      if (files.isNotEmpty) {
        final list = <Uint8List>[];
        for (final f in files) {
          list.add(await f.readAsBytes());
        }
        await _addRaw(list);
      }
    } catch (_) {
      _snack('حدث خطأ أثناء اختيار الصور');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<String?> _askName(String defaultName) {
    final controller = TextEditingController(text: defaultName);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('اسم الملف'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'اكتب اسم الملف',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              final clean = controller.text.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
              Navigator.pop(ctx, clean.isEmpty ? defaultName : clean);
            },
            child: const Text('متابعة'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportPdf(AppProvider provider) async {
    final name = await _askName('مسح_${_stamp()}');
    if (name == null) return;
    final pdfBytes = await provider.exportScanPdf();
    if (!mounted) return;
    if (pdfBytes == null) {
      _snack('حدث خطأ أثناء إنشاء ملف PDF');
      return;
    }
    final fileName = '$name.pdf';
    final ok = await provider.saveAndRegisterFile(
      name: fileName,
      bytes: pdfBytes,
      type: SavedFileType.pdf,
    );
    _snack(ok ? 'تم حفظ ملف PDF في قسم الملفات المحفوظة' : 'تعذر حفظ الملف على الهاتف');
    try {
      await Printing.sharePdf(bytes: pdfBytes, filename: fileName);
    } catch (_) {
      _snack('تعذرت المشاركة، الملف محفوظ في قسم الملفات المحفوظة');
    }
  }

  Future<void> _saveImages(AppProvider provider) async {
    final pages = List<ScanPage>.of(provider.scanPages);
    final stamp = _stamp();
    int saved = 0;
    for (int i = 0; i < pages.length; i++) {
      final bytes = pages[i].resultBytes;
      if (bytes == null) continue;
      final ok = await provider.saveAndRegisterFile(
        name: 'مسح_${stamp}_${i + 1}.jpg',
        bytes: bytes,
        type: SavedFileType.image,
      );
      if (ok) saved++;
    }
    _snack(saved == pages.length
        ? 'تم حفظ $saved صورة في المعرض وقسم الملفات المحفوظة'
        : 'تم حفظ $saved من ${pages.length} صورة في المعرض، والباقي في قسم الملفات المحفوظة داخل التطبيق');
  }

  Future<void> _confirmClear(AppProvider provider) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح كل الصفحات؟'),
        content: const Text('هتتشال كل الصفحات الحالية من الماسح ومش هتقدر ترجعها.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('مسح'),
          ),
        ],
      ),
    );
    if (yes == true) provider.clearScanPages();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final pages = provider.scanPages;

    return Column(
      children: [
        if (provider.isScanBusy) ...[
          const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(provider.scanStatus, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: (_picking || provider.isScanBusy) ? null : _capture,
                  icon: const Icon(Icons.document_scanner),
                  label: const Text('تصوير صفحة'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                  onPressed: (_picking || provider.isScanBusy) ? null : _pickFromGallery,
                  icon: const Icon(Icons.add_photo_alternate),
                  label: const Text('من المعرض'),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: pages.isEmpty ? _buildEmpty() : _buildGrid(provider, pages),
        ),
        if (pages.isNotEmpty) _buildExportBar(provider),
      ],
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4), width: 2),
              ),
              child: const Icon(Icons.document_scanner, size: 56, color: Color(0xFF10B981)),
            ),
            const SizedBox(height: 20),
            const Text(
              'امسح مستنداتك ضوئياً',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'صوّر الورقة أو اختارها من المعرض، والتطبيق بيقص حوافها ويعدل الإضاءة ويظبط المنظور تلقائياً، وتقدر تجمع كذا صفحة في ملف PDF واحد.',
              style: TextStyle(color: Colors.grey, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            const Text(
              'نصيحة: ضع الورقة على سطح غامق وفي إضاءة كويسة عشان الحواف تتحدد بدقة.',
              style: TextStyle(color: Colors.amber, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid(AppProvider provider, List<ScanPage> pages) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.68,
      ),
      itemCount: pages.length,
      itemBuilder: (context, index) {
        final page = pages[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Expanded(
                child: InkWell(
                  onTap: provider.isScanBusy
                      ? null
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => ScanEditScreen(pageId: page.id)),
                          );
                        },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        color: Colors.white10,
                        padding: const EdgeInsets.all(6),
                        child: page.resultBytes != null
                            ? Image.memory(page.resultBytes!, fit: BoxFit.contain)
                            : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B82F6),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text('${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      Positioned(
                        bottom: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.tune, size: 12),
                              SizedBox(width: 4),
                              Text('تعديل', style: TextStyle(fontSize: 11)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'تقديم الصفحة',
                    icon: const Icon(Icons.east, size: 20),
                    onPressed: index == 0 ? null : () => provider.moveScanPage(page.id, -1),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'حذف الصفحة',
                    icon: const Icon(Icons.delete, size: 20, color: Colors.redAccent),
                    onPressed: () => provider.removeScanPage(page.id),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'تأخير الصفحة',
                    icon: const Icon(Icons.west, size: 20),
                    onPressed: index == pages.length - 1 ? null : () => provider.moveScanPage(page.id, 1),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildExportBar(AppProvider provider) {
    final busy = provider.isScanBusy;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      color: const Color(0xFF1E1E1E),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              onPressed: busy ? null : () => _exportPdf(provider),
              icon: const Icon(Icons.picture_as_pdf),
              label: Text('PDF (${provider.scanPages.length})'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: OutlinedButton.icon(
              onPressed: busy ? null : () => _saveImages(provider),
              icon: const Icon(Icons.photo_library),
              label: const Text('كصور'),
            ),
          ),
          IconButton(
            tooltip: 'مسح كل الصفحات',
            icon: const Icon(Icons.delete_sweep, color: Colors.redAccent),
            onPressed: busy ? null : () => _confirmClear(provider),
          ),
        ],
      ),
    );
  }
}
