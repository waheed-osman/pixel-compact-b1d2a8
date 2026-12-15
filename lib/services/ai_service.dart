import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// رسالة واحدة في المحادثة (role: 'user' أو 'model')
class AiTurn {
  final String role;
  final String text;
  final Uint8List? data;
  final String? mimeType;

  const AiTurn({required this.role, required this.text, this.data, this.mimeType});
}

class AiReply {
  final String text;
  final bool ok;

  const AiReply(this.text, {required this.ok});
}

class AiService {
  static const String _keyApiKey = 'ai_custom_api_key';
  static const String _keyModelName = 'ai_custom_model_name';

  static const List<String> defaultModels = [];

  static Future<String> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyApiKey) ?? '';
  }

  static Future<void> setApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiKey, key.trim());
  }

  static Future<String> getModelName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyModelName) ?? '';
  }

  static Future<void> setModelName(String model) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyModelName, model.trim());
  }

  static Future<bool> testConnection({required String apiKey, required String modelName}) async {
    if (apiKey.isEmpty) return false;
    final model = modelName.trim().isEmpty ? 'gemini-2.5-flash' : modelName.trim();
    try {
      final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey');
      
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': 'Ping'}
              ]
            }
          ]
        }),
      );

      return response.statusCode == 200;
    } catch (e) {
      debugPrint('Test Connection Error: $e');
      return false;
    }
  }

  static Future<String> generateText({required String prompt}) async {
    final apiKey = await getApiKey();
    String modelName = await getModelName();
    if (modelName.isEmpty) {
      modelName = 'gemini-2.5-flash';
    }

    if (apiKey.isEmpty) {
      await Future.delayed(const Duration(milliseconds: 1000));
      return _getFreeSmartResponse(prompt);
    }

    try {
      final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$modelName:generateContent?key=$apiKey');
      
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ]
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final candidates = data['candidates'] as List?;
        if (candidates != null && candidates.isNotEmpty) {
          final content = candidates[0]['content'];
          final parts = content['parts'] as List?;
          if (parts != null && parts.isNotEmpty) {
            return parts[0]['text'] ?? 'لا يوجد رد نصي من النموذج.';
          }
        }
        return 'استجابة فارغة من نموذج جوجل استوديو AI.';
      } else {
        return 'خطأ في الاتصال بنموذج AI (رمز ${response.statusCode}): ${response.reasonPhrase}';
      }
    } catch (e) {
      debugPrint('AI Error: $e');
      return 'حدث خطأ أثناء الاتصال بالذكاء الاصطناعي: $e';
    }
  }

  /// محادثة متعددة الرسائل (الذكاء الاصطناعي بيفتكر الرسائل اللي فاتت)،
  /// ومعاها صور أو ملفات PDF مرفقة لو موجودة.
  static Future<AiReply> generateChat(List<AiTurn> turns) async {
    final apiKey = await getApiKey();
    String modelName = await getModelName();
    if (modelName.isEmpty) {
      modelName = 'gemini-2.5-flash';
    }

    if (apiKey.isEmpty) {
      return AiReply(_getFreeSmartResponse(''), ok: false);
    }

    try {
      final contents = <Map<String, dynamic>>[];
      for (final t in turns) {
        final parts = <Map<String, dynamic>>[
          {'text': t.text},
        ];
        if (t.data != null && t.mimeType != null) {
          parts.add({
            'inlineData': {'mimeType': t.mimeType, 'data': base64Encode(t.data!)},
          });
        }
        contents.add({'role': t.role, 'parts': parts});
      }

      final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$modelName:generateContent?key=$apiKey');
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'contents': contents}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final candidates = data['candidates'] as List?;
        if (candidates != null && candidates.isNotEmpty) {
          final content = candidates[0]['content'];
          final parts = content?['parts'] as List?;
          if (parts != null && parts.isNotEmpty) {
            final buffer = StringBuffer();
            for (final part in parts) {
              final txt = part['text'];
              if (txt is String) buffer.write(txt);
            }
            final out = buffer.toString().trim();
            if (out.isNotEmpty) return AiReply(out, ok: true);
          }
        }
        return const AiReply('الذكاء الاصطناعي رجّع رد فاضي. جرّب تعيد صياغة الطلب.', ok: false);
      }
      if (response.statusCode == 429) {
        return const AiReply('وصلت للحد المجاني المؤقت للاستخدام. استنى شوية وجرّب تاني.', ok: false);
      }
      if (response.statusCode == 400 || response.statusCode == 403) {
        return AiReply('الطلب اترفض (رمز ${response.statusCode}). اتأكد من مفتاح Google AI Studio واسم النموذج.', ok: false);
      }
      return AiReply('خطأ في الاتصال بالذكاء الاصطناعي (رمز ${response.statusCode}).', ok: false);
    } catch (e) {
      debugPrint('AI Chat Error: $e');
      return const AiReply('تعذر الاتصال بالذكاء الاصطناعي. اتأكد من الإنترنت وجرّب تاني.', ok: false);
    }
  }

  static String _getFreeSmartResponse(String prompt) {
    return '💡 [الوضع المجاني]: تم استقبال طلبك بنجاح. يرجى إدخال مفتاح Google AI Studio API واستخدام زر اختبار الاتصال للتحقق من عمل النماذج.';
  }
}

