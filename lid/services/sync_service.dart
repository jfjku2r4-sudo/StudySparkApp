import 'dart:convert';
import 'package:http/http.dart' as http;

/// خدمة المزامنة السحابية عبر الإنترنت للتواصل والتحديات بين الأصدقاء
/// يمكنك ربطها بـ Firebase Realtime Database أو Supabase REST API بوضع الرابط هنا
class OnlineSyncService {
  static const String cloudBaseUrl = 'https://YOUR-FIREBASE-OR-SUPABASE-URL.firebaseio.com';

  static bool get isConfigured => !cloudBaseUrl.contains('YOUR-FIREBASE');

  static Future<void> registerOnlineProfile({
    required String uniqueCode,
    required String name,
  }) async {
    if (!isConfigured) return;
    await http.put(
      Uri.parse('$cloudBaseUrl/users/$uniqueCode.json'),
      body: jsonEncode({'code': uniqueCode, 'name': name, 'online': true}),
    );
  }

  static Future<Map<String, dynamic>?> lookupUserByCode(String code) async {
    if (!isConfigured) return null;
    final res = await http.get(Uri.parse('$cloudBaseUrl/users/${code.toUpperCase()}.json'));
    if (res.statusCode == 200 && res.body != 'null') {
      return jsonDecode(res.body);
    }
    return null;
  }

  static Future<void> pushMessage({
    required String toCode,
    required String fromCode,
    required String body,
    String type = 'text',
    String? payload,
  }) async {
    if (!isConfigured) return;
    await http.post(
      Uri.parse('$cloudBaseUrl/inbox/$toCode.json'),
      body: jsonEncode({
        'from': fromCode,
        'body': body,
        'type': type,
        'payload': payload ?? '',
        'ts': DateTime.now().toIso8601String(),
      }),
    );
  }
}
