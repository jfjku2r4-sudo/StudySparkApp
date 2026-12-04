import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class ContentEngine {
  static const String langRule =
      "Detect the language of the source content (Arabic or English) and write your ENTIRE output in that same language. "
      "Keep numbers in the same digit script as the source and keep every law/formula exactly as written.";

  static const String verbatimRule =
      "Act as a perfect OCR / copy-paste transcriber. Copy the text EXACTLY as it appears in the file, character by character: "
      "do NOT skip, translate, rephrase or summarize anything. Keep math in plain Unicode text (never LaTeX).";

  static Future<String> _generate({
    required String apiKey,
    required String model,
    required List<Map<String, dynamic>> parts,
    double temperature = 0.4,
    bool jsonMode = false,
  }) async {
    final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey');
    final body = {
      'contents': [
        {'parts': parts}
      ],
      'generationConfig': {
        'temperature': temperature,
        if (jsonMode) 'responseMimeType': 'application/json',
      }
    };

    final res = await http.post(
      uri,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );

    if (res.statusCode != 200) {
      throw Exception('خطأ في الاتصال بالخادم (${res.statusCode}): ${res.body}');
    }
    final data = jsonDecode(res.body);
    final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
    return (text ?? '').toString();
  }

  /// استخراج النص من صورة أو ملف PDF
  static Future<String> extractFromFile({
    required String apiKey,
    required String model,
    required File file,
    required String mimeType,
  }) async {
    final bytes = await file.readAsBytes();
    final b64 = base64Encode(bytes);
    return _generate(
      apiKey: apiKey,
      model: model,
      temperature: 0.0,
      parts: [
        {
          'inline_data': {'mime_type': mimeType, 'data': b64}
        },
        {
          'text':
              'Transcribe ALL the text and content of this file in the original order. $verbatimRule '
              'Start each page with === PAGE N ===.'
        }
      ],
    );
  }

  /// استخراج النص والوقت من فيديو مرفوع أو رابط يوتيوب
  static Future<String> extractFromUploadedVideo({
    required String apiKey,
    required String model,
    required File videoFile,
    required String mimeType,
  }) async {
    final bytes = await videoFile.readAsBytes();
    final b64 = base64Encode(bytes);
    return _generate(
      apiKey: apiKey,
      model: model,
      temperature: 0.1,
      parts: [
        {
          'inline_data': {'mime_type': mimeType, 'data': b64}
        },
        {
          'text':
              'Transcribe everything SAID and shown on screen in this uploaded video with timestamps [MM:SS] '
              'for each segment in the original language. Do not summarize or skip anything.'
        }
      ],
    );
  }

  static Future<String> extractFromYoutube({
    required String apiKey,
    required String model,
    required String url,
  }) async {
    return _generate(
      apiKey: apiKey,
      model: model,
      temperature: 0.1,
      parts: [
        {
          'file_data': {'file_uri': url}
        },
        {
          'text':
              'Transcribe everything SAID in this video word for word with timestamps [MM:SS] in the original language.'
        }
      ],
    );
  }

  /// التلخيص الذكي
  static Future<String> summarize({
    required String apiKey,
    required String model,
    required String content,
  }) async {
    return _generate(
      apiKey: apiKey,
      model: model,
      temperature: 0.3,
      parts: [
        {
          'text':
              'Write a well-organized summary (headings + bullet points) of this content, keeping all important laws and formulas. '
              '$langRule\n\nCONTENT:\n$content'
        }
      ],
    );
  }

  /// إنشاء برومبت يشرح المحتوى في فيديو
  static Future<String> generateVideoExplanationPrompt({
    required String apiKey,
    required String model,
    required String content,
  }) async {
    return _generate(
      apiKey: apiKey,
      model: model,
      temperature: 0.6,
      parts: [
        {
          'text':
              'Create a detailed, ready-to-use VIDEO GENERATION PROMPT that explains the educational content below as an engaging animated explainer video. '
              'Include: 1) Visual style & color palette, 2) Scene-by-scene breakdown with camera motion and on-screen graphics/formulas, '
              '3) Voiceover narration script synchronized with scenes, 4) Pacing and transitions. '
              '$langRule\n\nCONTENT:\n$content'
        }
      ],
    );
  }

  /// إنشاء برومبت صورة / إنفوجرافيك / مخطط ذهني / موشن
  static Future<String> generateVisualPrompt({
    required String apiKey,
    required String model,
    required String content,
    required String styleDescription,
  }) async {
    return _generate(
      apiKey: apiKey,
      model: model,
      temperature: 0.5,
      parts: [
        {
          'text':
              'Write a ready-to-paste visual generation prompt for $styleDescription based on the content below. '
              'Include layout instructions and exact text/formulas to appear. $langRule\n\nCONTENT:\n$content'
        }
      ],
    );
  }

  /// إنشاء اختبار متعدد المستويات
  static Future<List<Map<String, dynamic>>> generateQuiz({
    required String apiKey,
    required String model,
    required String content,
    required String level,
    required int count,
  }) async {
    final desc = {
          'full': 'a COMPREHENSIVE exam covering all parts with mixed difficulty',
          'easy': 'EASY level (direct recall)',
          'medium': 'MEDIUM level (application and understanding)',
          'hard': 'HARD level (analysis and multi-step reasoning)',
        }[level] ??
        'COMPREHENSIVE exam';

    final raw = await _generate(
      apiKey: apiKey,
      model: model,
      temperature: 0.8,
      jsonMode: true,
      parts: [
        {
          'text':
              'Based ONLY on the content below, create $count multiple-choice questions ($desc). $langRule '
              'Return ONLY a JSON array where each item is: '
              '{"question": str, "options": [4 strings], "answer": int 0-3, "hints": [3 progressive hints], "explanation": str}.\n\nCONTENT:\n$content'
        }
      ],
    );

    final cleaned = raw.replaceAll(RegExp(r'^```json|```$', multiLine: true), '').trim();
    final List decoded = jsonDecode(cleaned);
    return decoded.cast<Map<String, dynamic>>();
  }

  /// تنظيم جدول دراسي من مواد الطالب
  static Future<List<Map<String, dynamic>>> organizeSchedule({
    required String apiKey,
    required String model,
    required String subjectsInput,
  }) async {
    final raw = await _generate(
      apiKey: apiKey,
      model: model,
      temperature: 0.4,
      jsonMode: true,
      parts: [
        {
          'text':
              'Organize the student subjects below into a smart balanced weekly study timetable. '
              '$langRule Return ONLY a JSON array of objects with keys: '
              '{"subject": str, "day": str, "time": str, "duration_mins": int, "priority": str}.\n\nSUBJECTS:\n$subjectsInput'
        }
      ],
    );
    final cleaned = raw.replaceAll(RegExp(r'^```json|```$', multiLine: true), '').trim();
    final List decoded = jsonDecode(cleaned);
    return decoded.cast<Map<String, dynamic>>();
  }

  /// المحادثة التفاعلية حول الملف
  static Future<String> askAboutContent({
    required String apiKey,
    required String model,
    required String content,
    required String question,
  }) async {
    return _generate(
      apiKey: apiKey,
      model: model,
      temperature: 0.5,
      parts: [
        {
          'text':
              'Answer the student question clearly based on the content below. Use plain Unicode math.\n\nCONTENT:\n$content\n\nQUESTION:\n$question'
        }
      ],
    );
  }
}
