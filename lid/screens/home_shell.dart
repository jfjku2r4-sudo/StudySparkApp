import 'package:flutter/material.dart';
import '../services/local_db.dart';
import '../services/sync_service.dart';
import 'studio_screen.dart';
import 'pomodoro_schedule_screen.dart';
import 'friends_challenge_screen.dart';
import 'settings_developer_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startSync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _startSync() async {
    final u = await LocalDB.instance.getCurrentUser();
    if (u == null) return;
    OnlineSyncService.start(u['unique_code'].toString(), u['name'].toString());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // عند الرجوع للتطبيق نسحب الرسائل الجديدة فوراً
    if (state == AppLifecycleState.resumed) {
      OnlineSyncService.pollOnce();
    }
  }

  final _pages = const [
    StudioScreen(),
    PomodoroScheduleScreen(),
    FriendsChallengeScreen(),
    SettingsDeveloperScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      body: _pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.auto_stories_outlined),
            selectedIcon: const Icon(Icons.auto_stories),
            label: isAr ? 'المحتوى والاختبارات' : 'Studio',
          ),
          NavigationDestination(
            icon: const Icon(Icons.timer_outlined),
            selectedIcon: const Icon(Icons.timer),
            label: isAr ? 'بومودورو والجدول' : 'Focus & Plan',
          ),
          NavigationDestination(
            icon: const Icon(Icons.groups_outlined),
            selectedIcon: const Icon(Icons.groups),
            label: isAr ? 'الأصدقاء والتحدي' : 'Friends',
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: isAr ? 'الإعدادات' : 'Settings',
          ),
        ],
      ),
    );
  }
}
