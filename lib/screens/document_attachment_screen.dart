import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/document_item.dart';
import '../providers/app_provider.dart';

class DocumentAttachmentScreen extends StatefulWidget {
  final Function(DocumentItem)? onAnalyzeWithoutOpening;

  const DocumentAttachmentScreen({super.key, this.onAnalyzeWithoutOpening});

  @override
  State<DocumentAttachmentScreen> createState() => _DocumentAttachmentScreenState();
}

class _DocumentAttachmentScreenState extends State<DocumentAttachmentScreen> {
  final ImagePicker _picker = ImagePicker();
  bool _isPicking = false;

  Future<void> _pickFiles() async {
    if (_isPicking) return;
    setState(() => _isPicking = true);

    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx', 'txt', 'jpg', 'jpeg', 'png'],
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        const uuid = Uuid();
        final List<DocumentItem> newDocs = [];
        for (var file in result.files) {
          if (file.bytes != null) {
            newDocs.add(DocumentItem(
              id: uuid.v4(),
              name: file.name,
              originalBytes: file.bytes!,
              originalSize: file.size,
              layoutMode: DocumentLayoutMode.single,
            ));
          }
        }
        if (!mounted) return;
        await Provider.of<AppProvider>(context, listen: false).addDocuments(newDocs);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم إرفاق المستندات بنجاح ومزامنتها مع الذكاء الاصطناعي')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء إرفاق المستندات')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _captureDocument() async {
    if (_isPicking) return;
    setState(() => _isPicking = true);

    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.camera, imageQuality: 100);
      if (pickedFile != null) {
        const uuid = Uuid();
        final bytes = await pickedFile.readAsBytes();
        final doc = DocumentItem(
          id: uuid.v4(),
          name: pickedFile.name.isNotEmpty ? pickedFile.name : 'scanned_doc.jpg',
          originalBytes: bytes,
          originalSize: bytes.length,
          layoutMode: DocumentLayoutMode.single,
        );
        if (!mounted) return;
        await Provider.of<AppProvider>(context, listen: false).addDocuments([doc]);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم التقاط المستند وإرفاقه بنجاح للذكاء الاصطناعي')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء التقاط المستند')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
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
            'إرفاق وتحليل المستندات بالذكاء الاصطناعي',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'الملفات هنا متصلة مباشرة بالذكاء الاصطناعي. يمكنك تحليل أي مستند بضغطة زر دون الحاجة لفتحه.',
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isPicking ? null : _pickFiles,
                  icon: const Icon(Icons.folder_open),
                  label: Text(_isPicking ? 'جاري الإرفاق...' : 'اختر ملفات'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
                  onPressed: _isPicking ? null : _captureDocument,
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('تصوير مستند'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'المستندات المرفقة (جاهزة للتحليل الفوري):',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: provider.documents.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد مستندات مرفقة حالياً. انقر على "اختر ملفات" أو "تصوير مستند".',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: provider.documents.length,
                    itemBuilder: (context, index) {
                      final item = provider.documents[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: const Icon(Icons.insert_drive_file, color: Color(0xFF3B82F6), size: 36),
                          title: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text('${item.formattedSize} • جاهز للتحليل'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF3B82F6),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  textStyle: const TextStyle(fontSize: 12),
                                ),
                                onPressed: () {
                                  if (widget.onAnalyzeWithoutOpening != null) {
                                    widget.onAnalyzeWithoutOpening!(item);
                                  }
                                },
                                icon: const Icon(Icons.auto_awesome, size: 16),
                                label: const Text('تحليل بالذكاء'),
                              ),
                              const SizedBox(width: 8),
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
        ],
      ),
    );
  }
}
