import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';

class ProBottomSheet extends StatelessWidget {
  const ProBottomSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.workspace_premium, color: Colors.amber, size: 28),
                  SizedBox(width: 8),
                  Text(
                    'مميزات النسخة الاحترافية PRO',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'احصل على قدرات غير محدودة، الاحتفاظ بالبيانات الوصفية (Metadata)، وإزالة كافة القيود.',
            style: TextStyle(color: Colors.grey, fontSize: 14),
          ),
          const SizedBox(height: 24),
          SwitchListTile(
            title: const Text('تفعيل وضع PRO (تجريبي مجاني)'),
            subtitle: const Text('السماح بالاحتفاظ بالبيانات الوصفية للصور'),
            value: provider.isPro,
            activeColor: const Color(0xFF3B82F6),
            onChanged: (val) {
              provider.setPro(val);
            },
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('حفظ التفضيلات'),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
