import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/local_db.dart';
import '../services/sync_service.dart';
import 'studio_screen.dart';

class FriendsChallengeScreen extends StatefulWidget {
  const FriendsChallengeScreen({super.key});

  @override
  State<FriendsChallengeScreen> createState() => _FriendsChallengeScreenState();
}

class _FriendsChallengeScreenState extends State<FriendsChallengeScreen> {
  Map<String, dynamic>? _me;
  List<Map<String, dynamic>> _friends = [];
  List<Map<String, dynamic>> _challenges = [];
  final _codeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _refresh();
    OnlineSyncService.changes.addListener(_refresh);
  }

  @override
  void dispose() {
    OnlineSyncService.changes.removeListener(_refresh);
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _refresh() async {
    final u = await LocalDB.instance.getCurrentUser();
    final f = await LocalDB.instance.getFriends();
    final c = await LocalDB.instance.getChallenges();
    if (!mounted) return;
    setState(() {
      _me = u;
      _friends = f;
      _challenges = c;
    });
  }

  Future<void> _addFriend() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    var name = _nameCtrl.text.trim();

    if (!OnlineSyncService.codePattern.hasMatch(code)) {
      _toast('الرقم غير صحيح. الصيغة: حرفان ثم شرطة ثم 6 أرقام (مثال: AB-492011)');
      return;
    }
    if (code == (_me?['unique_code'] ?? '').toString()) {
      _toast('ده رقمك أنت 😄');
      return;
    }

    if (OnlineSyncService.isConfigured) {
      try {
        final profile = await OnlineSyncService.lookupUserByCode(code);
        if (profile == null) {
          _toast('هذا الرقم غير مسجل. تأكد منه مع صديقك.');
          return;
        }
        if (name.isEmpty) name = (profile['name'] ?? code).toString();
      } catch (_) {
        _toast('تعذر الاتصال بالإنترنت، حاول مرة أخرى.');
        return;
      }
    } else if (name.isEmpty) {
      _toast('اكتب اسم الصديق');
      return;
    }

    await LocalDB.instance.addFriend(code, name);
    _codeCtrl.clear();
    _nameCtrl.clear();
    await _refresh();
  }

  Future<void> _createChallenge(String friendCode) async {
    final sampleQuiz = [
      {
        'question': 'سؤال تحدي سريع: ما وحدة قياس شدة التيار الكهربائي؟',
        'options': ['الأمبير', 'الفولت', 'الأوم', 'الواط'],
        'answer': 0,
        'hints': ['تُقاس بجهاز الأميتر', 'نسبة للعالم أمبير', 'رمزها A'],
        'explanation': 'الأمبير هو وحدة قياس شدة التيار الكهربائي في النظام الدولي.'
      }
    ];
    final challengeCode = 'CH-${1000 + Random().nextInt(9000)}';
    final payload = jsonEncode(sampleQuiz);

    const challengeTitle = 'تحدي مراجعة سريع';
    final myCode = (_me?['unique_code'] ?? '').toString();
    final body = '⚔️ أرسلت لك تحدياً في الاختبارات! كود التحدي: $challengeCode';

    // نرسل أونلاين أولاً؛ لو فشل ما نحفظش حاجة محلياً
    try {
      await OnlineSyncService.pushMessage(
        toCode: friendCode,
        fromCode: myCode,
        body: body,
        type: 'challenge',
        payload: payload,
        challengeCode: challengeCode,
        title: challengeTitle,
      );
    } catch (_) {
      _toast('تعذر إرسال التحدي. تأكد من الإنترنت وحاول مرة أخرى.');
      return;
    }

    await LocalDB.instance.saveChallenge(challengeCode, challengeTitle, payload, 0, friendCode);
    await LocalDB.instance.sendMessage(
      friendCode: friendCode,
      senderCode: myCode,
      body: body,
      msgType: 'challenge',
      challengePayload: payload,
    );
    await _refresh();
    _toast('تم إرسال التحدي ($challengeCode) إلى الصديق!');
  }

  @override
  Widget build(BuildContext context) {
    final myCode = (_me?['unique_code'] ?? '---').toString();
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('الأصدقاء والتحديات المباشرة')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!OnlineSyncService.isConfigured) const _OfflineBanner(),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [cs.secondary, cs.primary]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                const Icon(Icons.qr_code_2, color: Colors.white, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('رقمك الفريد للتواصل مع الأصدقاء:', style: TextStyle(color: Colors.white70)),
                      Text(
                        myCode,
                        style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: myCode));
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ رقمك الخاص')));
                  },
                  icon: const Icon(Icons.copy, color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('➕ إضافة صديق عبر رقمه الخاص', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeCtrl,
                          decoration: const InputDecoration(hintText: 'رقم الصديق (مثال: AB-492011)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(hintText: 'الاسم (اختياري)'),
                        ),
                      ),
                      IconButton.filled(onPressed: _addFriend, icon: const Icon(Icons.person_add)),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text('💬 قائمة الأصدقاء', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ..._friends.map(
            (f) => Card(
              child: ListTile(
                leading: CircleAvatar(child: Text(f['friend_name'].toString().substring(0, 1))),
                title: Text(f['friend_name']),
                subtitle: Text('الرقم: ${f['friend_code']} • ${f['status']}'),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: 'محادثة',
                      icon: const Icon(Icons.chat, color: Colors.teal),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FriendChatScreen(
                            friendCode: f['friend_code'],
                            friendName: f['friend_name'],
                            myCode: myCode,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'تحدي اختبار',
                      icon: const Icon(Icons.sports_esports, color: Colors.deepOrange),
                      onPressed: () => _createChallenge(f['friend_code']),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('🏆 سجل التحديات', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ..._challenges.map(
            (ch) => Card(
              child: ListTile(
                leading: const Icon(Icons.emoji_events, color: Colors.amber),
                title: Text('${ch['title']} (${ch['challenge_code']})'),
                subtitle: Text('ضد: ${ch['opponent_code']} | نتيجتك: ${ch['my_score']}'),
                trailing: FilledButton(
                  onPressed: () {
                    final List decoded = jsonDecode(ch['quiz_json']);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => QuizPlayerScreen(
                          questions: decoded.cast<Map<String, dynamic>>(),
                          title: ch['title'],
                        ),
                      ),
                    );
                  },
                  child: const Text('ابدأ التحدي'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.withOpacity(0.25),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Text(
        '⚠️ الاتصال الأونلاين غير مفعّل في هذه النسخة، فالرسائل لن تصل للأصدقاء. '
        'راجع ملف README_AR.md لإعداد السيرفر.',
      ),
    );
  }
}

class FriendChatScreen extends StatefulWidget {
  final String friendCode;
  final String friendName;
  final String myCode;
  const FriendChatScreen({
    super.key,
    required this.friendCode,
    required this.friendName,
    required this.myCode,
  });

  @override
  State<FriendChatScreen> createState() => _FriendChatScreenState();
}

class _FriendChatScreenState extends State<FriendChatScreen> {
  final _msgCtrl = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _msgs = [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
    OnlineSyncService.changes.addListener(_load);
  }

  @override
  void dispose() {
    OnlineSyncService.changes.removeListener(_load);
    _msgCtrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final m = await LocalDB.instance.getMessages(widget.friendCode);
    if (!mounted) return;
    setState(() => _msgs = m);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send() async {
    final txt = _msgCtrl.text.trim();
    if (txt.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      // نرسل أونلاين أولاً؛ لو فشل نترك النص في الخانة ليعيد المحاولة
      await OnlineSyncService.pushMessage(
        toCode: widget.friendCode,
        fromCode: widget.myCode,
        body: txt,
      );
      _msgCtrl.clear();
      await LocalDB.instance.sendMessage(
        friendCode: widget.friendCode,
        senderCode: widget.myCode,
        body: txt,
      );
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر إرسال الرسالة. تأكد من الإنترنت وحاول مرة أخرى.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.friendName} (${widget.friendCode})')),
      body: Column(
        children: [
          if (!OnlineSyncService.isConfigured)
            const Padding(padding: EdgeInsets.all(12), child: _OfflineBanner()),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(12),
              itemCount: _msgs.length,
              itemBuilder: (_, i) {
                final m = _msgs[i];
                final isMine = m['sender_code'] == widget.myCode;
                return Align(
                  alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isMine ? Theme.of(context).colorScheme.primaryContainer : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(m['body'].toString()),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    decoration: InputDecoration(
                      hintText: 'اكتب رسالتك...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}
