import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/image_item.dart';
import '../providers/app_provider.dart';
import 'ai_assistant_screen.dart';
import 'editor_screen.dart';
import 'pdf_conversion_screen.dart';
import 'saved_files_screen.dart';
import 'scanner_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final ImagePicker _picker = ImagePicker();
  bool _isPickingImages = false;

  Future<void> _pickImages(BuildContext context) async {
    if (_isPickingImages) return;
    setState(() {
      _isPickingImages = true;
    });

    try {
      final pickedFiles = await _picker.pickMultiImage(imageQuality: 100);
      if (pickedFiles.isNotEmpty) {
        const uuid = Uuid();
        final List<ImageItem> items = [];
        for (var file in pickedFiles) {
          final bytes = await file.readAsBytes();
          items.add(ImageItem(
            id: uuid.v4(),
            name: file.name,
            originalBytes: bytes,
            originalSize: bytes.length,
          ));
        }
        if (!context.mounted) return;
        await Provider.of<AppProvider>(context, listen: false).addImages(items);
        if (!context.mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const EditorScreen()),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء اختيار الصور')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPickingImages = false;
        });
      }
    }
  }

  Future<void> _takePhoto(BuildContext context) async {
    if (_isPickingImages) return;
    setState(() {
      _isPickingImages = true;
    });

    try {
      final pickedFile = await _picker.pickImage(source: ImageSource.camera, imageQuality: 100);
      if (pickedFile != null) {
        const uuid = Uuid();
        final bytes = await pickedFile.readAsBytes();
        final item = ImageItem(
          id: uuid.v4(),
          name: pickedFile.name.isNotEmpty ? pickedFile.name : 'camera_image.jpg',
          originalBytes: bytes,
          originalSize: bytes.length,
        );
        if (!context.mounted) return;
        await Provider.of<AppProvider>(context, listen: false).addImages([item]);
        if (!context.mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const EditorScreen()),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حدث خطأ أثناء التقاط الصورة بالكاميرا')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPickingImages = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    final List<Widget> screens = [
      _buildCompressionHome(context, provider),
      const ScannerScreen(),
      const PdfConversionScreen(),
      const SavedFilesScreen(),
    ];

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('بيكسل كُمبكت والمستندات'),
          actions: [
            IconButton(
              icon: const Icon(Icons.auto_awesome),
              tooltip: 'المساعد الذكي',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('المساعد الذكي')),
                      body: const AiAssistantScreen(),
                    ),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.settings),
              tooltip: 'الإعدادات',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
            ),
          ],
        ),
        body: screens[_currentIndex],
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.compress),
              label: 'ضغط الصور',
            ),
            NavigationDestination(
              icon: Icon(Icons.document_scanner),
              label: 'الماسح',
            ),
            NavigationDestination(
              icon: Icon(Icons.picture_as_pdf),
              label: 'المستندات وPDF',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_shared),
              label: 'الملفات المحفوظة',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompressionHome(BuildContext context, AppProvider provider) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF3B82F6).withValues(alpha: 0.3), width: 2),
              ),
              child: const Icon(
                Icons.folder_open,
                size: 64,
                color: Color(0xFF3B82F6),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'اختر صوراً لضغطها وتقليل حجمها',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'دعم كامل لصيغ JPEG و PNG مع الحفاظ على أفضل جودة ممكنة ومقارنة فورية للحجم وحفظها في قسم الملفات المحفوظة.',
              style: TextStyle(color: Colors.grey, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 36),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isPickingImages ? null : () => _pickImages(context),
                    icon: _isPickingImages
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.add_photo_alternate),
                    label: Text(_isPickingImages ? 'جاري التحميل...' : 'الاستوديو'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isPickingImages ? null : () => _takePhoto(context),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('الكاميرا'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            if (provider.images.isNotEmpty) ...[
              const SizedBox(height: 20),
              TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const EditorScreen()),
                  );
                },
                child: Text('العودة للصور الحالية (${provider.images.length})'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
