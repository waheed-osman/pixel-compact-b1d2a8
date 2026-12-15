import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/scan_page.dart';
import '../providers/app_provider.dart';
import 'scan_crop_screen.dart';

/// تعديل صفحة واحدة: ضبط الحواف بإيدك، الفلاتر، واللف
class ScanEditScreen extends StatefulWidget {
  final String pageId;

  const ScanEditScreen({super.key, required this.pageId});

  @override
  State<ScanEditScreen> createState() => _ScanEditScreenState();
}

class _ScanEditScreenState extends State<ScanEditScreen> {
  ScanPage? _find(AppProvider provider) {
    for (final page in provider.scanPages) {
      if (page.id == widget.pageId) return page;
    }
    return null;
  }

  void _openCrop(ScanPage page) {
    Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ScanCropScreen(pageId: page.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final page = _find(provider);

    if (page == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('تعديل الصفحة')),
        body: const Center(child: Text('الصفحة دي مش موجودة')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('تعديل الصفحة'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('تم', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Stack(
        children: [
          _buildPreview(page, provider),
          if (provider.isScanBusy)
            Positioned.fill(
              child: AbsorbPointer(
                child: Container(
                  color: Colors.black54,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(provider.scanStatus),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ---------------- المعاينة والفلاتر ----------------
  Widget _buildPreview(ScanPage page, AppProvider provider) {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                color: Colors.white10,
                width: double.infinity,
                child: InteractiveViewer(
                  child: page.resultBytes != null
                      ? Image.memory(page.resultBytes!, fit: BoxFit.contain)
                      : const Center(child: Icon(Icons.broken_image, size: 48, color: Colors.grey)),
                ),
              ),
            ),
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          decoration: const BoxDecoration(
            color: Color(0xFF1E1E1E),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('الفلتر', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in ScanFilter.values)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: Text(f.label),
                          selected: page.filter == f,
                          onSelected: provider.isScanBusy
                              ? null
                              : (_) => provider.updateScanPage(page.id, filter: f),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: provider.isScanBusy
                          ? null
                          : () => provider.updateScanPage(page.id, turns: page.rotationTurns - 1),
                      icon: const Icon(Icons.rotate_left),
                      label: const Text('لف يسار'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: provider.isScanBusy
                          ? null
                          : () => provider.updateScanPage(page.id, turns: page.rotationTurns + 1),
                      icon: const Icon(Icons.rotate_right),
                      label: const Text('لف يمين'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: provider.isScanBusy ? null : () => _openCrop(page),
                  icon: const Icon(Icons.crop),
                  label: const Text('ضبط الحواف'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
