import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/pdf/reading/pdf_reader.dart';
import '../../../core/utils/app_logger.dart';
import '../../pdf_exam/services/gemini_pdf_client.dart';
import '../models/quiz_models.dart';

/// خدمة استخراج أسئلة الاختيار من متعدد (MCQ Only) من ملفات الـ PDF
/// تدعم الاستخراج الفوري عبر الذكاء الاصطناعي (Gemini) أو محلياً (Offline Regex).
class PdfMcqExtractorService {
  final Uuid _uuid = const Uuid();

  /// فتح منتقي الملفات واختيار ملف PDF واستخراج أسئلة الاختيار من متعدد
  Future<List<QuizQuestion>> pickAndExtractMcqQuestions({
    String? geminiApiKey,
  }) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );

    if (result == null || result.files.isEmpty) {
      return [];
    }

    final file = result.files.first;
    Uint8List? bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }

    if (bytes == null || bytes.isEmpty) {
      throw Exception('تعذر قراءة محتوى ملف الـ PDF');
    }

    return extractFromBytes(bytes, geminiApiKey: geminiApiKey);
  }

  /// استخراج الأسئلة من بايتس ملف الـ PDF
  Future<List<QuizQuestion>> extractFromBytes(
    Uint8List bytes, {
    String? geminiApiKey,
  }) async {
    // 1. استخراج نصوص صفحات الـ PDF محلياً
    String fullText = '';
    try {
      final pages = await PdfReader.extractPages(bytes);
      fullText = pages.map((p) => p.text).join('\n\n').trim();
    } catch (e) {
      AppLogger.w('Failed to extract text using PdfReader: $e', tag: 'PdfMcqExtractor');
    }

    // 2. محاولة الاستخراج عبر الذكاء الاصطناعي (Gemini)
    final activeKey = (geminiApiKey != null && geminiApiKey.isNotEmpty)
        ? geminiApiKey
        : (AppConstants.defaultGeminiApiKeys.isNotEmpty
            ? AppConstants.defaultGeminiApiKeys.first
            : null);

    if (activeKey != null && activeKey.isNotEmpty) {
      try {
        final aiQuestions = await _extractWithGemini(fullText, bytes, activeKey);
        if (aiQuestions.isNotEmpty) {
          AppLogger.i('Extracted ${aiQuestions.length} MCQ questions via Gemini', tag: 'PdfMcqExtractor');
          return aiQuestions;
        }
      } catch (e) {
        AppLogger.w('Gemini PDF MCQ extraction failed: $e, falling back to local regex', tag: 'PdfMcqExtractor');
      }
    }

    // 3. المحلل المحلي الاحتياطي (Offline Heuristic Parser)
    if (fullText.isNotEmpty) {
      final localQuestions = _extractWithRegex(fullText);
      if (localQuestions.isNotEmpty) {
        AppLogger.i('Extracted ${localQuestions.length} MCQ questions via local regex', tag: 'PdfMcqExtractor');
        return localQuestions;
      }
    }

    return [];
  }

  /// استخراج عبر Gemini
  Future<List<QuizQuestion>> _extractWithGemini(
    String fullText,
    Uint8List pdfBytes,
    String apiKey,
  ) async {
    final client = GeminiPdfClient(apiKey: apiKey);
    const prompt = '''
أنت أداة استخراج أسئلة من ملف PDF لامتحان (عربي أو إنجليزي). مهمتك قراءة الملف واستخراج أسئلة الاختيار من متعدد (Multiple Choice Questions - MCQ) فقط وتنظيمها. ترد بـ JSON حسب الـ schema بدقة.

## قواعد صارمة جداً (أولوية قصوى):
1. مصدرك الوحيد هو الـ PDF المرفق: ممنوع منعاً باتاً استخدام أي معلومة من خارج الملف أو الإنترنت أو من معلوماتك العامة.
2. انقل الأسئلة حرفياً دون أي تعديل:
   - ممنوع تعديل أو إعادة صياغة أو تكميل أو اختصار أو تصحيح أي سؤال أو اختيار. انقل النص حرفياً حتى لو به خطأ إملائي أو لغوي.
   - ما تضيفش أسئلة ولا اختيارات مش موجودة في الملف.
   - انقل الخيارات كما هي في الملف تماماً (بنفس ترتيبها وصياغتها الأصلية).
3. استخراج أسئلة الاختيار من متعدد (MCQ) الصريحة والمستقلة فقط:
   - استخرج فقط الأسئلة التي تحتوي بالفعل على اختيارات متعددة محددة مسبقاً (مثل: أ، ب، ج، د أو a, b, c, d أو 1، 2، 3، 4).
   - تجاهل واستبعد تماماً: الأسئلة المقالية (Essay)، صح أو خطأ (True/False)، أكمل بدون اختيارات، علل، اذكر السبب، التوصيل، أو موضوعات التعبير/البراجراف.
4. ممنوع استخراج أي أسئلة تابعة لقطعة قراءة أو فهم (ممنوع أسئلة القطع نهائياً):
   - ممنوع منعاً باتاً استخراج أي أسئلة تابعة لقطعة فهم أو قراءة أو نصوص أو محادثات (Reading Comprehension / Passage / Reading Text / Dialogue).
   - أي سؤال يعتمد على قطعة قراءة سابقة (مثل: "The main idea of the passage is...", "The underlined pronoun refers to...", "According to the text...", "استخرج من الفقرة...", "معنى الكلمة في السطر كذا...") يُستبعد تماماً، لأن القطعة لن تُعرض للطالب في الكويز الأونلاين.
   - استخرج فقط الأسئلة المستقلة بذاتها (Standalone Questions) المفهومة تماماً بمفردها، مثل: أسئلة القواعد النحوية واللغوية (Grammar & Structure)، المفردات والكلمات (Vocabulary / Lexis)، والأسئلة الاختيارية المباشرة في المنهج (علوم، دراسات، رياضيات، إلخ).
5. ممنوع اختراع أو تأليف أو استنباط أسئلة من النص:
   - ممنوع تأليف أي أسئلة من فقرات الشرح أو المذكرات أو العناوين.
   - لا تستخرج إلا ما هو مكتوب ومصاغ بالفعل في الملف كسؤال امتحان اختياري صريح وواضح. إذا كانت الصفحة تحتوي على شرح أو مقال فقط ولا تحتوي على أسئلة اختيار من متعدد مكتوبة بالفعل، لا تخترع أي سؤال وأرجع مصفوفة أسئلة فارغة.
6. دعم كامل للامتحانات الإنجليزية والعربية (English & Arabic Exams):
   - الملف قد يكون امتحان لغة إنجليزية (English Exam) أو لغة عربية أو أي مادة أخرى.
   - إذا كان الامتحان باللغة الإنجليزية: استخرج الأسئلة والاختيارات باللغة الإنجليزية تماماً وبشكل حرفي وممنوع ترجمتها إلى العربية.
   - تعرف على صيغ الأسئلة الإنجليزية مثل: "Choose the correct answer from a, b, c or d", "Select the correct option", والخيارات (a, b, c, d) أو (A, B, C, D).
   - وكذلك الامتحانات العربية: "اختر الإجابة الصحيحة", والخيارات (أ، ب، ج، د).
7. تفاصيل حقول كل سؤال في الـ JSON:
   - "text": نص السؤال كاملاً كما هو في الملف، مع إزالة رقم السؤال الخارجي فقط (مثل إزالة "1." أو "س1:").
   - "options": مصفوفة تحتوي على نصوص الاختيارات الفعلية الموجودة في السؤال فقط بدون الحروف الخارجية (أ/ب/ج/د أو a/b/c/d). لا تخترع اختيارات رابعة إذا كان السؤال يحتوي على 3 خيارات فقط، انقل الخيارات الموجودة في السؤال فقط.
   - "correctOption": رقم إندكس الخيار الصحيح (0 للخيار الأول، 1 للثاني، إلخ). حدد الإجابة الصحيحة علمياً للسؤال.
   - "points": درجة السؤال (الافتراضي 1.0).
''';

    final parts = <Map<String, dynamic>>[];
    if (fullText.length > 50) {
      parts.add(GeminiPdfClient.textPart('=== نص مستخرج من الامتحان ===\n$fullText'));
    } else {
      parts.add(GeminiPdfClient.inlinePart('application/pdf', pdfBytes));
    }
    parts.add(GeminiPdfClient.textPart(prompt));

    final rawJson = await client.generateJson(
      systemInstruction:
          'أنت أداة استخراج أسئلة من ملفات PDF للامتحانات (باللغة العربية أو الإنجليزية). مهمتك حصرية في استخراج أسئلة الاختيار من متعدد (MCQ) الصريحة والمستقلة فقط بدون أسئلة القطع ودون أي تعديل أو تأليف، وترد بـ JSON طبقاً للـ schema بدقة تامة.',
      parts: parts,
      maxOutputTokens: 4096,
      responseSchema: {
        'type': 'OBJECT',
        'properties': {
          'questions': {
            'type': 'ARRAY',
            'items': {
              'type': 'OBJECT',
              'properties': {
                'text': {'type': 'STRING'},
                'options': {
                  'type': 'ARRAY',
                  'items': {'type': 'STRING'}
                },
                'correctOption': {'type': 'INTEGER'},
                'points': {'type': 'NUMBER'}
              },
              'required': ['text', 'options', 'correctOption']
            }
          }
        },
        'required': ['questions']
      },
    );

    final questionsRaw = (rawJson['questions'] as List<dynamic>?) ?? [];
    final List<QuizQuestion> results = [];

    for (final item in questionsRaw) {
      final map = item as Map<String, dynamic>;
      final text = (map['text'] ?? '').toString().trim();
      if (text.isEmpty) continue;

      final rawOptions = (map['options'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          [];

      // يجب أن يتضمن السؤال خيارين على الأقل
      if (rawOptions.length < 2) continue;

      // لتوافق واجهة المحرر التي تدعم حتى 4 خانات دون توليد نصوص وهمية
      while (rawOptions.length < 4) {
        rawOptions.add('');
      }

      final correctOpt = ((map['correctOption'] as num?)?.toInt() ?? 0).clamp(0, 3);
      final points = ((map['points'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 10.0);

      results.add(QuizQuestion(
        id: _uuid.v4(),
        text: text,
        options: rawOptions.take(4).toList(),
        correctOption: correctOpt,
        points: points,
      ));
    }

    return results;
  }

  /// محلل محلي ذكي (Offline Regex Parser) يدعم العربية والإنجليزية
  List<QuizQuestion> extractWithRegex(String text) => _extractWithRegex(text);

  List<QuizQuestion> _extractWithRegex(String text) {
    final List<QuizQuestion> questions = [];
    final lines = text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();

    String currentQText = '';
    List<String> currentOptions = [];
    bool inReadingPassage = false;

    // أنماط تخطي القطع الإنشائية والقراءة
    final passageHeaderPattern = RegExp(
      r'^(?:Read the following (?:passage|text)|Reading Comprehension|اقرأ القطعة|اقرأ النص التالية|القطعة الخارجية)',
      caseSensitive: false,
    );

    // أنماط أرقام الأسئلة بالعربية والإنجليزية
    final qPattern = RegExp(
      r'^(?:(?:Q|Question|\d{1,3})\s*[\.\-\)]|\d{1,3}\s*[\.\-\)]|س\s*[0-9]{1,3}[:\-]|سؤال\s*[0-9]{1,3}[:\-])\s*(.+)$',
      caseSensitive: false,
    );

    // أنماط الاختيارات (a, b, c, d) أو (A, B, C, D) أو (أ، ب، ج، د) أو (1, 2, 3, 4)
    final optionPattern = RegExp(
      r'(?:[\(\[]?[أ-دa-dA-D1-4][\)\]\.\-]?\s*)([^\n\r\(\)]+)',
    );

    void commitCurrent() {
      if (currentQText.isNotEmpty && currentOptions.length >= 2 && !inReadingPassage) {
        final opts = List<String>.from(currentOptions);
        while (opts.length < 4) {
          opts.add('');
        }
        questions.add(QuizQuestion(
          id: _uuid.v4(),
          text: currentQText,
          options: opts.take(4).toList(),
          correctOption: 0,
          points: 1.0,
        ));
      }
      currentQText = '';
      currentOptions = [];
    }

    for (final line in lines) {
      if (passageHeaderPattern.hasMatch(line)) {
        commitCurrent();
        inReadingPassage = true;
        continue;
      }

      // الخروج من القطعة إذا بدأ قسم جديد مثل Grammar أو اختر
      if (inReadingPassage &&
          (line.toLowerCase().contains('choose the correct') ||
              line.toLowerCase().contains('grammar') ||
              line.contains('اختر الإجابة'))) {
        inReadingPassage = false;
      }

      if (inReadingPassage) continue;

      final qMatch = qPattern.firstMatch(line);
      if (qMatch != null) {
        commitCurrent();
        currentQText = qMatch.group(1)?.trim() ?? '';
        continue;
      }

      final optMatches = optionPattern.allMatches(line);
      if (optMatches.isNotEmpty) {
        for (final m in optMatches) {
          final optText = m.group(1)?.trim() ?? '';
          if (optText.isNotEmpty) {
            currentOptions.add(optText);
          }
        }
      } else if (currentQText.isNotEmpty && currentOptions.isEmpty) {
        // امتداد لنص السؤال
        currentQText += ' $line';
      }
    }

    commitCurrent();
    return questions;
  }
}
