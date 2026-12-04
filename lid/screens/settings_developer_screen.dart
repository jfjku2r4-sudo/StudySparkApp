import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../main.dart';
import '../services/local_db.dart';
import '../services/sync_service.dart';
import 'auth_screen.dart';

class SettingsDeveloperScreen extends StatefulWidget {
  const SettingsDeveloperScreen({super.key});

  @override
  State<SettingsDeveloperScreen> createState() => _SettingsDeveloperScreenState();
}

class _SettingsDeveloperScreenState extends State<SettingsDeveloperScreen> {
  Map<String, dynamic>? _user;
  final _keyCtrl = TextEditingController();
  String _selectedModel = 'gemini-2.5-flash';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final u = await LocalDB.instance.getCurrentUser();
    setState(() {
      _user = u;
      _keyCtrl.text = (u?['api_key'] ?? '').toString();
      _selectedModel = (u?['model'] ?? 'gemini-2.5-flash').toString();
    });
  }

  Future<void> _changeCover() async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (img != null) {
      await LocalDB.instance.updateUserConfig(coverPath: img.path);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cover = (_user?['cover_path'] ?? '').toString();
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(isAr ? 'الإعدادات وحول المطور' : 'Settings & Developer')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // صورة الغلاف الشخصية للمستخدم
          GestureDetector(
            onTap: _changeCover,
            child: Container(
              height: 150,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(colors: [cs.primary, cs.secondary]),
                image: cover.isNotEmpty && File(cover).existsSync()
                    ? DecorationImage(image: FileImage(File(cover)), fit: BoxFit.cover)
                    : null,
              ),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: Colors.black38,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (_user?['name'] ?? '').toString(),
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'رقمي الخاص: ${_user?['unique_code'] ?? ''}  •  اضغط لتغيير الغلاف',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // بيانات التواصل في الإعدادات كما طلبت
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('📌 بيانات الإدارة والدعم', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  Divider(),
                  ListTile(
                    leading: Icon(Icons.person, color: Colors.deepPurple),
                    title: Text('الاسم'),
                    subtitle: Text('محمد عبد الله', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  ListTile(
                    leading: Icon(Icons.chat, color: Colors.green),
                    title: Text('واتساب التواصل'),
                    subtitle: Text('01156595034', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // إعدادات اللغة والمظهر والموديل
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('⚙️ إعدادات التطبيق والمحرك', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            StudySparkApp.of(context)?.setLocale(
                              isAr ? const Locale('en') : const Locale('ar'),
                            );
                          },
                          icon: const Icon(Icons.language),
                          label: Text(isAr ? 'English' : 'العربية'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => StudySparkApp.of(context)?.toggleTheme(),
                          icon: const Icon(Icons.palette),
                          label: const Text('تبديل الثيم'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _keyCtrl,
                    decoration: InputDecoration(
                      labelText: 'مفتاح الاتصال (API Key)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _selectedModel,
                    decoration: InputDecoration(
                      labelText: 'الموديل النشط',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'gemini-2.5-flash', child: Text('gemini-2.5-flash')),
                      DropdownMenuItem(value: 'gemini-2.5-pro', child: Text('gemini-2.5-pro')),
                      DropdownMenuItem(value: 'gemini-2.0-flash', child: Text('gemini-2.0-flash')),
                    ],
                    onChanged: (v) => setState(() => _selectedModel = v ?? 'gemini-2.5-flash'),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () async {
                      await LocalDB.instance.updateUserConfig(
                        apiKey: _keyCtrl.text.trim(),
                        model: _selectedModel,
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('تم حفظ الإعدادات بنجاح')));
                    },
                    child: const Text('حفظ الإعدادات'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // صفحة المطور (باسم محمد عبد الله فقط)
          Card(
            color: cs.primaryContainer,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: const Padding(
              padding: EdgeInsets.all(18),
              child: Column(
                children: [
                  Icon(Icons.verified_rounded, size: 42),
                  SizedBox(height: 8),
                  Text('صفحة المطور', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text(
                    'تصميم وتطوير: محمد عبد الله',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'جميع الحقوق محفوظة © 2026',
                    style: TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async {
              OnlineSyncService.stop();
              await LocalDB.instance.logout();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const AuthScreen()),
                (_) => false,
              );
            },
            icon: const Icon(Icons.logout, color: Colors.red),
            label: const Text('تسجيل الخروج', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
