import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';
import '../models/document_item.dart';
import '../models/saved_file_item.dart';
import '../providers/app_provider.dart';
import '../services/pdf_service.dart';

class PdfConversionScreen extends StatefulWidget {
  const PdfConversionScreen({super.key});

  @override
  State<PdfConversionScreen> createState() => _PdfConversionScreenState();
}

class _PdfConversionScreenState extends State<PdfConversionScreen> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickDocuments(DocumentLayoutMode mode) async {
    try {
      final pickedFiles = await _picker.pickMultiImage(imageQuality: 100);
      if (pickedFiles.isNotEmpty) {
        const uuid = Uuid();
        final List<DocumentItem> newDocs = [];
        for (var file in pickedFiles) {
          final bytes = await file.readAsBytes();
          newDocs.add(DocumentItem(
            id: uuid.v4(),
            name: file.name,
            originalBytes: bytes,
            originalSize: bytes.length,
            layoutMode: mode,
          ));
        }
        if (!mounted) return;
        await Provider.of<AppProvider>(context, listen: false).addDocuments(newDocs);
      }
    } catch (_) {
      // ignore
    }
  }

  Future<void> _takePhotoDocument(DocumentLayoutMode mode) async {
    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.camera, imageQuality: 100);
      if (pickedFile != null) {
        const uuid = Uuid();
        final bytes = await pickedFile.readAsBytes();
        final doc = DocumentItem(
          id: uuid.v4(),
          name: pickedFile.name.isNotEmpty ? pickedFile.name : 'doc_camera.jpg',
          originalBytes: bytes,
          originalSize: bytes.length,
          layoutMode: mode,
        );
        if (!mounted) return;
        await Provider.of<AppProvider>(context, listen: false).addDocuments([doc]);
      }
    } catch (_) {
      // ignore
    }
  }

  void _showRenameDialog(BuildContext context, DocumentItem item, AppProvider provider) {
    final TextEditingController nameController = TextEditingController(text: item.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسمية الملف'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'اسم الملف الجديد',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          ElevatedButton(
            onPressed: () {
              if (nameController.text.trim().isNotEmpty) {
                provider.updateDocumentName(item.id, nameController.text);
              }
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _showCaptureOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Color(0xFF1E1E1E),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('اختر نمط المستندات أثناء التصوير:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.looks_one, color: Color(0xFF3B82F6)),
                title: const Text('مستند فردي (Single)'),
                subtitle: const Text('صورة واحدة بكل صفحة PDF'),
                onTap: () {
                  Navigator.pop(ctx);
                  _takePhotoDocument(DocumentLayoutMode.single);
                },
              ),
              ListTile(
                leading: const Icon(Icons.looks_two, color: Color(0xFF10B981)),
                title: const Text('مستند زوجي (Dual)'),
                subtitle: const Text('صورتان متجاورتان في كل صفحة'),
                onTap: () {
                  Navigator.pop(ctx);
                  _takePhotoDocument(DocumentLayoutMode.dual);
                },
              ),
              ListTile(
                leading: const Icon(Icons.grid_view, color: Colors.amber),
                title: const Text('أكثر من مستند (شبكة Grid)'),
                subtitle: const Text('4 مستندات في صفحة واحدة'),
                onTap: () {
                  Navigator.pop(ctx);
                  _takePhotoDocument(DocumentLayoutMode.grid);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showGalleryOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: Color(0xFF1E1E1E),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('اختر نمط مستندات الاستوديو:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.looks_one, color: Color(0xFF3B82F6)),
                title: const Text('مستند فردي (Single)'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickDocuments(DocumentLayoutMode.single);
                },
              ),
              ListTile(
                leading: const Icon(Icons.looks_two, color: Color(0xFF10B981)),
                title: const Text('مستند زوجي (Dual)'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickDocuments(DocumentLayoutMode.dual);
                },
              ),
              ListTile(
                leading: const Icon(Icons.grid_view, color: Colors.amber),
                title: const Text('أكثر من مستند (Grid)'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickDocuments(DocumentLayoutMode.grid);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'تحويل الصور إلى PDF وتسمية الملفات',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'قم بتحويل الصور إلى ملفات PDF احترافية مع إمكانية تسمية وتخصيص كل ملف وحفظه.',
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _showGalleryOptions(context),
                  icon: const Icon(Icons.add_photo_alternate),
                  label: const Text('صور إلى PDF'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                  onPressed: () => _showCaptureOptions(context),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('كاميرا'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: provider.documents.isEmpty
                ? const Center(child: Text('لم يتم اختيار مستندات بعد. ابدأ بالاختيار'))
                : ListView.builder(
                    itemCount: provider.documents.length,
                    itemBuilder: (context, index) {
                      final item = provider.documents[index];
                      String layoutLabel = 'فردي';
                      if (item.layoutMode == DocumentLayoutMode.dual) layoutLabel = 'زوجي';
                      if (item.layoutMode == DocumentLayoutMode.grid) layoutLabel = 'متعدد';

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: const Icon(Icons.insert_drive_file, color: Color(0xFF3B82F6), size: 36),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit, size: 18, color: Colors.amber),
                                tooltip: 'تسمية الملف',
                                onPressed: () => _showRenameDialog(context, item, provider),
                              ),
                            ],
                          ),
                          subtitle: Text('${item.formattedSize} • النمط: $layoutLabel'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              DropdownButton<DocumentLayoutMode>(
                                value: item.layoutMode,
                                underline: const SizedBox(),
                                items: const [
                                  DropdownMenuItem(value: DocumentLayoutMode.single, child: Text('فردي', style: TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: DocumentLayoutMode.dual, child: Text('زوجي', style: TextStyle(fontSize: 12))),
                                  DropdownMenuItem(value: DocumentLayoutMode.grid, child: Text('متعدد', style: TextStyle(fontSize: 12))),
                                ],
                                onChanged: (mode) {
                                  if (mode != null) {
                                    provider.updateDocumentLayout(item.id, mode);
                                  }
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.redAccent),
                                onPressed: () {
                                  provider.removeDocument(item.id);
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (provider.documents.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: provider.isLoading
                    ? null
                    : () async {
                        try {
                          final pdfBytes = await PdfService.generateAdvancedPdf(provider.documents);
                          if (pdfBytes.isNotEmpty && context.mounted) {
                            await Printing.sharePdf(bytes: pdfBytes, filename: 'smart_documents.pdf');

                            // Save and register PDF in saved files section
                            await provider.saveAndRegisterFile(
                              name: 'مستند_مجمع_${DateTime.now().millisecondsSinceEpoch}.pdf',
                              bytes: pdfBytes,
                              type: SavedFileType.pdf,
                            );

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('تم تصدير ملف PDF وحفظه في قسم الملفات المحفوظة')),
                              );
                            }
                          }
                        } catch (e) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('حدث خطأ أثناء تصدير ملف PDF')),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.picture_as_pdf),
                label: const Text('تصدير وحفظ PDF المتقدم'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
