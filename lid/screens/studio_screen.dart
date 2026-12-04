import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/ai_service.dart';
import '../services/local_db.dart';

class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  Map<String, dynamic>? _user;
  String _extractedText = '';
  String _outputResult = '';
  bool _busy = false;
  final _ytCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  final _chatCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final u = await LocalDB.instance.getCurrentUser();
    setState(() => _user = u);
  }

  String get _apiKey => (_user?['api_key'] ?? '').toString();
  String get _model => (_user?['model'] ?? 'gemini-2.5-flash').toString();

  bool _checkKey() {
    if (_apiKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى إدخال مفتاح API من صفحة الإعدادات أولاً')),
      );
      return false;
    }
    return true;
  }

  Future<void> _pickAndExtractFile() async {
    if (!_checkKey()) return;
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'mp4', 'mov', 'mkv'],
    );
    if (res == null || res.files.single.path == null) return;
    final file = File(res.files.single.path!);
    final ext = (res.files.single.extension ?? '').toLowerCase();

    setState(() => _busy = true);
    try {
      String text;
      if (['mp4', 'mov', 'mkv'].contains(ext)) {
        text = await ContentEngine.extractFromUploadedVideo(
          apiKey: _apiKey,
          model: _model,
          videoFile: file,
          mimeType: 'video/$ext',
        );
      } else {
        final mime = ext == 'pdf' ? 'application/pdf' : 'image/$ext';
        text = await ContentEngine.extractFromFile(
          apiKey: _apiKey,
          model: _model,
          file: file,
          mimeType: mime,
        );
      }
      await LocalDB.instance.saveContent(res.files.single.name, ext, text);
      setState(() {
        _extractedText = text;
        _outputResult = text;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _extractYoutube() async {
    if (!_checkKey() || _ytCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final text = await ContentEngine.extractFromYoutube(
        apiKey: _apiKey,
        model: _model,
        url: _ytCtrl.text.trim(),
      );
      await LocalDB.instance.saveContent('فيديو يوتيوب', 'youtube', text);
      setState(() {
        _extractedText = text;
        _outputResult = text;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _runAction(String type) async {
    if (!_checkKey() || _extractedText.isEmpty) return;
    setState(() => _busy = true);
    try {
      String res = '';
      if (type == 'summary') {
        res = await ContentEngine.summarize(apiKey: _apiKey, model: _model, content: _extractedText);
      } else if (type == 'video_prompt') {
        res = await ContentEngine.generateVideoExplanationPrompt(
            apiKey: _apiKey, model: _model, content: _extractedText);
      } else if (type == 'infographic') {
        res = await ContentEngine.generateVisualPrompt(
          apiKey: _apiKey,
          model: _model,
          content: _extractedText,
          styleDescription: 'a vibrant educational INFOGRAPHIC with clear icons and structured blocks',
        );
      } else if (type == 'mindmap') {
        res = await ContentEngine.generateVisualPrompt(
          apiKey: _apiKey,
          model: _model,
          content: _extractedText,
          styleDescription: 'a colorful MIND MAP with central topic and branches',
        );
      }
      setState(() => _outputResult = res);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      setState(() => _busy = false);
    }
  }

  void _searchInContent() {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty || _extractedText.isEmpty) return;
    final matches = RegExp(RegExp.escape(q), caseSensitive: false).allMatches(_extractedText).toList();
    setState(() {
      _outputResult = matches.isEmpty
          ? '❌ لم يتم العثور على "$q" في المحتوى.'
          : '🔎 تم العثور على "$q" عدد (${matches.length}) مرة في النص المستخرج.';
    });
  }

  Future<void> _askQuestion() async {
    if (!_checkKey() || _extractedText.isEmpty || _chatCtrl.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final ans = await ContentEngine.askAboutContent(
        apiKey: _apiKey,
        model: _model,
        content: _extractedText,
        question: _chatCtrl.text.trim(),
      );
      setState(() => _outputResult = '💬 الإجابة:\n\n$ans');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      setState(() => _busy = false);
    }
  }

  Future<void> _launchQuiz(String level) async {
    if (!_checkKey() || _extractedText.isEmpty) return;
    setState(() => _busy = true);
    try {
      final qs = await ContentEngine.generateQuiz(
        apiKey: _apiKey,
        model: _model,
        content: _extractedText,
        level: level,
        count: 5,
      );
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => QuizPlayerScreen(questions: qs, title: 'اختبار ($level)')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('استوديو الدراسة الذكي', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [cs.primary, cs.secondary]),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'استخراج النص من الملفات والفيديو المرفوع',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'ارفع صورة، PDF، فيديو من هاتفك، أو ضع رابط يوتيوب',
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : _pickAndExtractFile,
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: cs.primary,
                        ),
                        icon: const Icon(Icons.upload_file),
                        label: const Text('رفع ملف / فيديو'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ytCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'رابط يوتيوب...',
                          hintStyle: const TextStyle(color: Colors.white60),
                          filled: true,
                          fillColor: Colors.white24,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _busy ? null : _extractYoutube,
                      style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: cs.primary),
                      icon: const Icon(Icons.play_arrow_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (_busy) ...[
            const SizedBox(height: 16),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.summarize, size: 18),
                label: const Text('تلخيص المحتوى'),
                onPressed: () => _runAction('summary'),
              ),
              ActionChip(
                avatar: const Icon(Icons.video_library, size: 18),
                label: const Text('برومبت شرح المحتوى في فيديو'),
                onPressed: () => _runAction('video_prompt'),
              ),
              ActionChip(
                avatar: const Icon(Icons.bar_chart, size: 18),
                label: const Text('برومبت إنفوجرافيك'),
                onPressed: () => _runAction('infographic'),
              ),
              ActionChip(
                avatar: const Icon(Icons.account_tree, size: 18),
                label: const Text('برومبت مخطط ذهني'),
                onPressed: () => _runAction('mindmap'),
              ),
              ActionChip(
                avatar: const Icon(Icons.quiz, size: 18),
                label: const Text('اختبار شامل'),
                onPressed: () => _launchQuiz('full'),
              ),
              ActionChip(
                avatar: const Icon(Icons.bolt, size: 18),
                label: const Text('اختبار صعب'),
                onPressed: () => _launchQuiz('hard'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'ابحث عن كلمة أو قانون في المحتوى...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _searchInContent, child: const Text('بحث')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatCtrl,
                  decoration: InputDecoration(
                    hintText: 'اسأل سؤالاً حول الملف...',
                    prefixIcon: const Icon(Icons.chat_bubble_outline),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: _askQuestion, child: const Text('اسأل')),
            ],
          ),
          const SizedBox(height: 16),
          if (_outputResult.isNotEmpty)
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('المخرجات والنص المستخرج', style: TextStyle(fontWeight: FontWeight.bold)),
                        IconButton(
                          icon: const Icon(Icons.copy),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _outputResult));
                            ScaffoldMessenger.of(context)
                                .showSnackBar(const SnackBar(content: Text('تم النسخ إلى الحافظة')));
                          },
                        ),
                      ],
                    ),
                    const Divider(),
                    SelectableText(_outputResult, style: const TextStyle(height: 1.6)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class QuizPlayerScreen extends StatefulWidget {
  final List<Map<String, dynamic>> questions;
  final String title;
  const QuizPlayerScreen({super.key, required this.questions, required this.title});

  @override
  State<QuizPlayerScreen> createState() => _QuizPlayerScreenState();
}

class _QuizPlayerScreenState extends State<QuizPlayerScreen> {
  int _idx = 0;
  int _score = 0;
  int _hintsUsed = 0;
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final q = widget.questions[_idx];
    final List opts = q['options'] ?? [];
    final List hints = q['hints'] ?? [];
    final int ans = q['answer'] ?? 0;

    return Scaffold(
      appBar: AppBar(title: Text('${widget.title} (${_idx + 1}/${widget.questions.length})')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(value: (_idx + 1) / widget.questions.length),
            const SizedBox(height: 16),
            Text(q['question'], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ...List.generate(opts.length, (i) {
              Color? tileColor;
              if (_selected != null) {
                if (i == ans) tileColor = Colors.green.withOpacity(0.2);
                if (i == _selected && i != ans) tileColor = Colors.red.withOpacity(0.2);
              }
              return Card(
                color: tileColor,
                child: ListTile(
                  title: Text(opts[i].toString()),
                  onTap: _selected != null
                      ? null
                      : () {
                          setState(() {
                            _selected = i;
                            if (i == ans) _score++;
                          });
                        },
                ),
              );
            }),
            if (_hintsUsed > 0)
              ...List.generate(
                _hintsUsed,
                (h) => Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('💡 تلميح ${h + 1}: ${hints[h]}', style: const TextStyle(color: Colors.amber)),
                ),
              ),
            if (_selected != null) ...[
              const SizedBox(height: 10),
              Text('📖 الشرح: ${q['explanation'] ?? ''}'),
            ],
            const Spacer(),
            Row(
              children: [
                if (_hintsUsed < hints.length && _selected == null)
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _hintsUsed++),
                    icon: const Icon(Icons.lightbulb_outline),
                    label: Text('تلميح (${hints.length - _hintsUsed})'),
                  ),
                const Spacer(),
                if (_selected != null)
                  FilledButton(
                    onPressed: () {
                      if (_idx + 1 < widget.questions.length) {
                        setState(() {
                          _idx++;
                          _selected = null;
                          _hintsUsed = 0;
                        });
                      } else {
                        Navigator.pop(context, _score);
                      }
                    },
                    child: Text(_idx + 1 < widget.questions.length ? 'التالي' : 'إنهاء ($_score/${widget.questions.length})'),
                  ),
              ],
            )
          ],
        ),
      ),
    );
  }
}
