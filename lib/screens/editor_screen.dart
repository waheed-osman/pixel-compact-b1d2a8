import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/saved_file_item.dart';
import '../providers/app_provider.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    if (provider.images.isEmpty) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('معاينة الضغط')),
          body: const Center(child: Text('لا توجد صور محددة')),
        ),
      );
    }

    final currentImage = provider.images.first;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            provider.images.length > 1
                ? '${currentImage.name} • المتبقي ${provider.images.length}'
                : currentImage.name,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              onPressed: () {
                provider.removeImage(currentImage.id);
                if (provider.images.isEmpty) {
                  Navigator.pop(context);
                }
              },
            ),
          ],
        ),
        body: provider.isLoading
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(provider.statusMessage),
                  ],
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: InteractiveViewer(
                              child: Image.memory(
                                currentImage.compressedBytes ?? currentImage.originalBytes,
                                fit: BoxFit.contain,
                                width: double.infinity,
                              ),
                            ),
                          ),
                          Container(
                            margin: const EdgeInsets.all(12),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('قبل', style: TextStyle(color: Colors.grey, fontSize: 12)),
                                    Text(currentImage.formattedOriginalSize, style: const TextStyle(fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                const Icon(Icons.arrow_forward, color: Color(0xFF3B82F6), size: 18),
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('بعد', style: TextStyle(color: Colors.grey, fontSize: 12)),
                                    Text(currentImage.formattedCompressedSize, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.greenAccent)),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF3B82F6).withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'توفير ${currentImage.savingsPercentage}',
                                    style: const TextStyle(color: Color(0xFF3B82F6), fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    decoration: const BoxDecoration(
                      color: Color(0xFF1E1E1E),
                      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TabBar(
                          controller: _tabController,
                          indicatorColor: const Color(0xFF3B82F6),
                          labelColor: const Color(0xFF3B82F6),
                          unselectedLabelColor: Colors.grey,
                          tabs: const [
                            Tab(text: 'سريع'),
                            Tab(text: 'حجم الملف'),
                            Tab(text: 'يدوي'),
                          ],
                        ),
                        SizedBox(
                          height: 180,
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              _buildQuickMode(context, currentImage.id),
                              _buildFileSizeMode(context, currentImage.id, currentImage.originalSize),
                              _buildManualMode(context, currentImage.id, currentImage.quality),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        bottomNavigationBar: Container(
          padding: const EdgeInsets.all(16),
          color: const Color(0xFF1E1E1E),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    if (currentImage.compressedBytes != null) {
                      Share.shareXFiles(
                        [XFile.fromData(currentImage.compressedBytes!, mimeType: 'image/jpeg', name: currentImage.name)],
                        text: 'صورة مضغوطة بواسطة بيكسل كُمبكت',
                      );
                    }
                  },
                  icon: const Icon(Icons.share),
                  label: const Text('مشاركة'),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final bytesToSave = currentImage.compressedBytes ?? currentImage.originalBytes;
                    // حفظ واحد بس: المعرض + قسم الملفات المحفوظة (كان بيتحفظ مرتين في المعرض)
                    final success = await provider.saveAndRegisterFile(
                      name: currentImage.name,
                      bytes: bytesToSave,
                      type: SavedFileType.image,
                    );

                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(success
                            ? 'تم حفظ الصورة في المعرض وقسم الملفات المحفوظة بنجاح'
                            : 'تم حفظ الصورة في قسم الملفات المحفوظة داخل التطبيق فقط'),
                      ),
                    );
                    // الصورة اتحفظت: نشيلها، ولو فيه صور تانية نكمل بالتالية
                    provider.removeImage(currentImage.id);
                    if (provider.images.isEmpty) {
                      Navigator.pop(context);
                    }
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('حفظ الصورة'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickMode(BuildContext context, String id) {
    final provider = context.read<AppProvider>();
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildPresetButton(context, 'منخفض (جودة عالية)', 90, id, provider),
          _buildPresetButton(context, 'متوسط (متوازن)', 70, id, provider),
          _buildPresetButton(context, 'مرتفع (حجم صغير)', 40, id, provider),
        ],
      ),
    );
  }

  Widget _buildPresetButton(BuildContext context, String title, int q, String id, AppProvider provider) {
    return InkWell(
      onTap: () => provider.updateItemQuality(id, q),
      child: Container(
        width: 100,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF2D2D2D),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.speed, color: Color(0xFF3B82F6)),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildFileSizeMode(BuildContext context, String id, int originalSize) {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('اختر الحجم المستهدف:', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _targetSizeChip(context, id, '100 كيلوبايت', 100 * 1024),
              _targetSizeChip(context, id, '500 كيلوبايت', 500 * 1024),
              _targetSizeChip(context, id, '1 ميجابايت', 1024 * 1024),
            ],
          ),
        ],
      ),
    );
  }

  Widget _targetSizeChip(BuildContext context, String id, String label, int targetBytes) {
    final provider = context.read<AppProvider>();
    return ActionChip(
      backgroundColor: const Color(0xFF2D2D2D),
      label: Text(label),
      onPressed: () {
        provider.updateItemTargetSize(id, targetBytes);
      },
    );
  }

  Widget _buildManualMode(BuildContext context, String id, int currentQuality) {
    final provider = context.read<AppProvider>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('درجة الجودة والدقة:'),
              Text('$currentQuality%', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF3B82F6))),
            ],
          ),
          Slider(
            value: currentQuality.toDouble(),
            min: 10,
            max: 100,
            divisions: 9,
            activeColor: const Color(0xFF3B82F6),
            onChanged: (val) {
              provider.updateItemQuality(id, val.toInt());
            },
          ),
          const SizedBox(height: 8),
          const Text(
            'الضغط بيشيل بيانات الموقع والكاميرا (EXIF) من الصورة، وده أحسن للخصوصية.',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
