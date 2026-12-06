import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'pdf_exam_prompts.dart';

enum PdfExamErrorKind {
  noInternet,
  rateLimit,
  badResponse,
  unreadable,
  apiKey,
  timeout,
  server,
  cancelled,
  modelUnavailable,
  other,
}

/// خطأ بميزة تجهيز الامتحان مع رسالة عربية واضحة للمعلم.
class PdfExamException implements Exception {
  final PdfExamErrorKind kind;
  final String message;
  PdfExamException(this.kind, this.message);

  bool get retryable => kind != PdfExamErrorKind.cancelled;

  @override
  String toString() => message;
}

/// رمز إلغاء بسيط للعمليات الطويلة.
class CancelToken {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
  void throwIfCancelled() {
    if (_cancelled) throw PdfExamException(PdfExamErrorKind.cancelled, 'تم إلغاء العملية');
  }
}

/// عميل Gemini المشترك لطلبي الاستخراج والإجابات.
///
/// مفتاح الـ API يُمرَّر من الإعدادات (SettingsProvider) ولا يُكتب في الكود.
class GeminiPdfClient {
  /// الموديل الافتراضي الأساسي
  static const String defaultModel = 'gemini-3.8-flash';

  /// قائمة الموديلات الخفيفة السريعة الداعمة للـ PDF بالترتيب للتنقل الاحتياطي التلقائي عند 404
  static const List<String> fallbackModels = [
    'gemini-3.8-flash',
    'gemini-3.5-flash',
    'gemini-3.5-flash-lite',
    'gemini-flash-latest',
    'gemini-3.7-flash',
  ];

  /// الموديل النشط الحالي — يُحدَّث فور نجاح أي طلب لتبدأ به كافة الطلبات التالية
  static String activeModel = defaultModel;

  static String get extractionModel => activeModel;
  static String get answersModel => activeModel;

  static const int extractionMaxOutputTokens = 32768;
  static const int answersMaxOutputTokens = 16384;
  static const Duration requestTimeout = Duration(seconds: 180);
  static const int maxAttempts = 3;

  final String apiKey;
  GeminiPdfClient({required this.apiKey});

  static Map<String, dynamic> textPart(String t) => {'text': t};
  static Map<String, dynamic> inlinePart(String mime, List<int> bytes) => {
        'inlineData': {'mimeType': mime, 'data': base64Encode(bytes)},
      };

  /// يرسل الطلب ويرجع الـ JSON المفكوك. يعيد المحاولة تلقائيًا للأخطاء المؤقتة،
  /// وينتقل فورًا للموديل التالي في القائمة الاحتياطية إذا كان الموديل الحالي متوقفًا (404).
  Future<Map<String, dynamic>> generateJson({
    String? model,
    required String systemInstruction,
    required List<Map<String, dynamic>> parts,
    required Map<String, dynamic> responseSchema,
    required int maxOutputTokens,
    CancelToken? cancel,
  }) async {
    if (apiKey.trim().isEmpty) {
      throw PdfExamException(PdfExamErrorKind.apiKey, 'لم يتم ضبط مفتاح Gemini API. أضفه من الإعدادات ثم أعد المحاولة.');
    }

    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': systemInstruction}
        ],
      },
      'contents': [
        {'role': 'user', 'parts': parts},
      ],
      'generationConfig': {
        'temperature': 0,
        'responseMimeType': 'application/json',
        'responseSchema': responseSchema,
        'maxOutputTokens': maxOutputTokens,
      },
    });

    final initial = model ?? activeModel;
    final candidateModels = [
      initial,
      ...fallbackModels.where((m) => m != initial),
    ];

    PdfExamException? last;

    for (int mIdx = 0; mIdx < candidateModels.length; mIdx++) {
      final currentModel = candidateModels[mIdx];
      final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$currentModel:generateContent');
      bool is404 = false;

      for (var attempt = 1; attempt <= maxAttempts; attempt++) {
        cancel?.throwIfCancelled();
        try {
          final res = await http
              .post(uri, headers: {'Content-Type': 'application/json', 'x-goog-api-key': apiKey}, body: body)
              .timeout(requestTimeout);
          cancel?.throwIfCancelled();

          if (res.statusCode == 200) {
            activeModel = currentModel;
            return _parseSuccess(res.body);
          }

          if (res.statusCode == 404) {
            last = mapHttpError(res.statusCode, res.body);
            is404 = true;
            break; // انتقال فوري للموديل التالي بدون انتظار وبدون احتساب محاولة
          }

          last = mapHttpError(res.statusCode, res.body);
          if (!(res.statusCode == 429 || res.statusCode >= 500)) throw last;
        } on PdfExamException catch (e) {
          if (e.kind == PdfExamErrorKind.cancelled ||
              e.kind == PdfExamErrorKind.apiKey ||
              e.kind == PdfExamErrorKind.badResponse ||
              e.kind == PdfExamErrorKind.modelUnavailable) {
            rethrow;
          }
          last = e;
          if (e.kind != PdfExamErrorKind.rateLimit && e.kind != PdfExamErrorKind.server) rethrow;
        } on SocketException {
          last = PdfExamException(PdfExamErrorKind.noInternet, 'لا يوجد اتصال بالإنترنت. تأكد من الشبكة ثم أعد المحاولة.');
        } on http.ClientException {
          last = PdfExamException(PdfExamErrorKind.noInternet, 'تعذر الاتصال بالخادم. تأكد من الإنترنت ثم أعد المحاولة.');
        } on TimeoutException {
          last = PdfExamException(PdfExamErrorKind.timeout, 'استغرق الرد وقتًا أطول من المتوقع. أعد المحاولة.');
        }

        if (attempt < maxAttempts) {
          final wait = Duration(seconds: attempt * 3);
          final end = DateTime.now().add(wait);
          while (DateTime.now().isBefore(end)) {
            cancel?.throwIfCancelled();
            await Future<void>.delayed(const Duration(milliseconds: 250));
          }
        }
      }

      if (is404) {
        continue; // جرّب الموديل التالي مباشرة
      }

      if (last != null && last.kind != PdfExamErrorKind.rateLimit && last.kind != PdfExamErrorKind.server) {
        throw last;
      }
    }

    throw last ?? PdfExamException(PdfExamErrorKind.other, 'حدث خطأ غير متوقع. أعد المحاولة.');
  }

  Map<String, dynamic> _parseSuccess(String body) {
    dynamic root;
    try {
      root = jsonDecode(body);
    } catch (_) {
      throw PdfExamException(PdfExamErrorKind.badResponse, 'الرد القادم من الخادم غير مكتمل. أعد المحاولة.');
    }
    final block = (root is Map && root['promptFeedback'] is Map)
        ? root['promptFeedback']['blockReason']
        : null;
    if (block != null) {
      throw PdfExamException(PdfExamErrorKind.badResponse, 'تم رفض الطلب من الخادم ($block). جرّب ملفًا آخر.');
    }
    final cand = (root is Map && root['candidates'] is List && (root['candidates'] as List).isNotEmpty)
        ? (root['candidates'] as List).first
        : null;
    if (cand == null) {
      throw PdfExamException(PdfExamErrorKind.badResponse, 'لم يرجع الخادم أي نتيجة. أعد المحاولة.');
    }
    final parts = cand['content']?['parts'];
    final text = parts is List ? parts.map((p) => (p is Map ? p['text'] : null) ?? '').join() : '';
    if (text.trim().isEmpty) {
      throw PdfExamException(PdfExamErrorKind.badResponse, 'رد الذكاء الاصطناعي فارغ. أعد المحاولة.');
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    final finish = cand['finishReason'];
    throw PdfExamException(
      PdfExamErrorKind.badResponse,
      finish == 'MAX_TOKENS'
          ? 'الرد طويل وتم قطعه قبل اكتماله. أعد المحاولة (سيتم تقسيم العمل لأجزاء أصغر).'
          : 'رد JSON ناقص أو غير صالح. أعد المحاولة.',
    );
  }

  static PdfExamException mapHttpError(int status, String body) {
    String? msg;
    try {
      msg = jsonDecode(body)['error']?['message']?.toString();
    } catch (_) {}
    final lowerMsg = (msg ?? '').toLowerCase();

    if (status == 404 || lowerMsg.contains('not found') || lowerMsg.contains('no longer available')) {
      return PdfExamException(
        PdfExamErrorKind.modelUnavailable,
        'موديل الذكاء الاصطناعي غير متاح حاليًا. حدّث التطبيق أو أعد المحاولة لاحقًا.',
      );
    }
    if (status == 429) {
      return PdfExamException(PdfExamErrorKind.rateLimit, 'تم الوصول للحد الأقصى لاستخدام الذكاء الاصطناعي حاليًا. انتظر قليلًا ثم أعد المحاولة.');
    }
    if (status == 400 && lowerMsg.contains('api key')) {
      return PdfExamException(PdfExamErrorKind.apiKey, 'مفتاح Gemini API غير صالح. راجعه من الإعدادات.');
    }
    if (status == 401 || status == 403) {
      return PdfExamException(PdfExamErrorKind.apiKey, 'مفتاح Gemini API غير مصرّح له. راجعه من الإعدادات.');
    }
    if (status >= 500) {
      return PdfExamException(PdfExamErrorKind.server, 'الخادم مشغول مؤقتًا. أعد المحاولة بعد لحظات.');
    }
    return PdfExamException(PdfExamErrorKind.other, 'تعذر تنفيذ الطلب ($status).');
  }

  // ---- مختصرات للطلبات ----

  Future<Map<String, dynamic>> extract(
    List<Map<String, dynamic>> parts, {
    bool includeDifficulty = false,
    CancelToken? cancel,
  }) =>
      generateJson(
        model: activeModel,
        systemInstruction: PdfExamPrompts.buildExtractionSystemInstruction(includeDifficulty: includeDifficulty),
        parts: parts,
        responseSchema: PdfExamPrompts.buildExtractionResponseSchema(includeDifficulty: includeDifficulty),
        maxOutputTokens: extractionMaxOutputTokens,
        cancel: cancel,
      );

  Future<Map<String, dynamic>> solve(
    List<Map<String, dynamic>> parts, {
    bool includeExplanation = false,
    CancelToken? cancel,
  }) =>
      generateJson(
        model: activeModel,
        systemInstruction: PdfExamPrompts.buildAnswersSystemInstruction(includeExplanation: includeExplanation),
        parts: parts,
        responseSchema: PdfExamPrompts.buildAnswersResponseSchema(includeExplanation: includeExplanation),
        maxOutputTokens: answersMaxOutputTokens,
        cancel: cancel,
      );

  /// تصنيف الصعوبة للأسئلة فقط (id + difficulty) لتوفير التوكن عند تغيير المعلم للصعوبة بعد الاستخراج.
  Future<Map<String, String>> classifyDifficulty({
    required List<({String id, String text})> questions,
    CancelToken? cancel,
  }) async {
    if (questions.isEmpty) return {};
    final parts = [
      textPart(jsonEncode({
        'questions': questions.map((q) => {'id': q.id, 'text': q.text}).toList(),
      })),
    ];
    final res = await generateJson(
      model: activeModel,
      systemInstruction: PdfExamPrompts.difficultyClassificationSystemInstruction,
      parts: parts,
      responseSchema: PdfExamPrompts.difficultyClassificationSchema,
      maxOutputTokens: 8192,
      cancel: cancel,
    );
    final out = <String, String>{};
    if (res['items'] is List) {
      for (final item in res['items']) {
        if (item is Map && item['id'] != null && item['difficulty'] != null) {
          out[item['id'].toString()] = item['difficulty'].toString();
        }
      }
    }
    return out;
  }
}
