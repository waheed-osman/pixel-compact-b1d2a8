import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/saved_file_item.dart';
import '../providers/app_provider.dart';
import '../services/storage_service.dart';

class SavedFilesScreen extends StatefulWidget {
  const SavedFilesScreen({super.key});

  @override
  State<SavedFilesScreen> createState() => _SavedFilesScreenState();
}

class _SavedFilesScreenState extends State<SavedFilesScreen> {
  void _showRenameDialog(BuildContext context, SavedFileItem item, AppProvider provider) {
    final TextEditingController controller = TextEditingController(text: item.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تسمية الملف المحفوظ'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'الاسم الجديد',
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
              if (controller.text.trim().isNotEmpty) {
                provider.renameSavedFile(item.id, controller.text.trim());
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم إعادة تسمية الملف بنجاح')),
                );
              }
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _showPreviewDialog(BuildContext context, SavedFileItem item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.name),
        content: SizedBox(
          width: 300,
          height: 300,
          child: item.type == SavedFileType.image
              ? InteractiveViewer(
                  child: Image.memory(item.bytes, fit: BoxFit.contain),
                )
              : Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.picture_as_pdf, size: 64, color: Colors.redAccent),
                      const SizedBox(height: 12),
                      Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(item.formattedSize, style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Share.shareXFiles(
                [XFile.fromData(item.bytes, mimeType: item.type == SavedFileType.image ? 'image/jpeg' : 'application/pdf', name: item.name)],
                text: 'مشاركة ملف ${item.name}',
              );
            },
            icon: const Icon(Icons.share, size: 16),
            label: const Text('مشاركة'),
          ),
        ],
      ),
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
            'الملفات المضغوطة والمحولة المحفوظة',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'هنا تجد كافة الصور والملفات التي تم ضغطها أو تحويلها وحفظها على الهاتف. يمكنك إعادة تسميتها أو مشاركتها.',
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: provider.savedFiles.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد ملفات محفوظة حتى الآن.\nقم بضغط الصور أو تصدير ملفات PDF وسيتم حفظها هنا تلقائياً وعلى الهاتف.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: provider.savedFiles.length,
                    itemBuilder: (context, index) {
                      final item = provider.savedFiles[index];
                      IconData iconData = Icons.insert_drive_file;
                      Color iconColor = const Color(0xFF3B82F6);
                      if (item.type == SavedFileType.image) {
                        iconData = Icons.image;
                        iconColor = const Color(0xFF10B981);
                      } else if (item.type == SavedFileType.pdf) {
                        iconData = Icons.picture_as_pdf;
                        iconColor = Colors.redAccent;
                      }

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: Icon(iconData, color: iconColor, size: 36),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              IconButton(
                                icon: const Icon(Icons.edit, size: 18, color: Colors.amber),
                                tooltip: 'إعادة تسمية',
                                onPressed: () => _showRenameDialog(context, item, provider),
                              ),
                            ],
                          ),
                          subtitle: Text('${item.formattedSize} • ${item.typeLabel}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.visibility, color: Color(0xFF3B82F6)),
                                tooltip: 'معاينة',
                                onPressed: () => _showPreviewDialog(context, item),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete, color: Colors.redAccent),
                                tooltip: 'حذف',
                                onPressed: () => provider.removeSavedFile(item.id),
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
