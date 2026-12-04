import 'dart:async';
import 'package:flutter/material.dart';
import '../services/ai_service.dart';
import '../services/local_db.dart';

class PomodoroScheduleScreen extends StatefulWidget {
  const PomodoroScheduleScreen({super.key});

  @override
  State<PomodoroScheduleScreen> createState() => _PomodoroScheduleScreenState();
}

class _PomodoroScheduleScreenState extends State<PomodoroScheduleScreen> {
  int _workMins = 25;
  int _breakMins = 5;
  int _secondsLeft = 25 * 60;
  bool _isRunning = false;
  bool _isBreak = false;
  Timer? _timer;

  final _subjectsCtrl = TextEditingController();
  List<Map<String, dynamic>> _schedule = [];
  bool _organizing = false;

  @override
  void initState() {
    super.initState();
    _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    final items = await LocalDB.instance.getSchedule();
    setState(() => _schedule = items);
  }

  void _toggleTimer() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_secondsLeft > 0) {
          setState(() => _secondsLeft--);
        } else {
          t.cancel();
          setState(() {
            _isRunning = false;
            _isBreak = !_isBreak;
            _secondsLeft = (_isBreak ? _breakMins : _workMins) * 60;
          });
        }
      });
    }
  }

  void _resetTimer() {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _isBreak = false;
      _secondsLeft = _workMins * 60;
    });
  }

  Future<void> _generateSmartSchedule() async {
    final user = await LocalDB.instance.getCurrentUser();
    final apiKey = (user?['api_key'] ?? '').toString();
    final model = (user?['model'] ?? 'gemini-2.5-flash').toString();
    if (apiKey.isEmpty || _subjectsCtrl.text.trim().isEmpty) return;

    setState(() => _organizing = true);
    try {
      final list = await ContentEngine.organizeSchedule(
        apiKey: apiKey,
        model: model,
        subjectsInput: _subjectsCtrl.text.trim(),
      );
      for (final item in list) {
        await LocalDB.instance.addScheduleItem(
          item['subject'].toString(),
          item['day'].toString(),
          item['time'].toString(),
          int.tryParse(item['duration_mins'].toString()) ?? 60,
          item['priority'].toString(),
        );
      }
      _subjectsCtrl.clear();
      await _loadSchedule();
    } finally {
      setState(() => _organizing = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mins = (_secondsLeft ~/ 60).toString().padLeft(2, '0');
    final secs = (_secondsLeft % 60).toString().padLeft(2, '0');
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('وضع البومودورو وتنظيم الجدول')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _isBreak ? [Colors.teal, Colors.green] : [cs.primary, cs.tertiary],
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              children: [
                Text(
                  _isBreak ? '☕ وقت الاستراحة' : '🔥 جلسة تركيز بومودورو',
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  '$mins:$secs',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 56,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: _toggleTimer,
                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: cs.primary),
                      icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow),
                      label: Text(_isRunning ? 'إيقاف مؤقت' : 'ابدأ الجلسة'),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: _resetTimer,
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white)),
                      icon: const Icon(Icons.refresh),
                      label: const Text('إعادة'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text('📅 تنظيم جدول الطالب الدراسي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          TextField(
            controller: _subjectsCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'اكتب موادك الدراسية وأوقات فراغك (مثال: فيزياء، كيمياء، رياضيات، إنجليزي - متاح يومياً من 4 إلى 9 مساءً)...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _organizing ? null : _generateSmartSchedule,
            icon: const Icon(Icons.auto_fix_high),
            label: Text(_organizing ? 'جارٍ تنظيم الجدول...' : 'تنظيم الجدول تلقائياً'),
          ),
          const SizedBox(height: 16),
          ..._schedule.map(
            (item) => Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: CircleAvatar(child: Text(item['subject'].toString().substring(0, 1))),
                title: Text('${item['subject']} — ${item['day_name']}'),
                subtitle: Text('⏰ ${item['start_time']} | المدة: ${item['duration_mins']} دقيقة | الأولوية: ${item['priority']}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () async {
                    await LocalDB.instance.deleteScheduleItem(item['id']);
                    await _loadSchedule();
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
