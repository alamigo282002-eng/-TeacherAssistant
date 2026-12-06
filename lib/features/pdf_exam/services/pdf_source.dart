import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/pdf/reading/pdf_reader.dart';
import 'gemini_pdf_client.dart';

/// محرك قراءة الصفحات الممسوحة (OCR).
///
/// الافتراضي [GeminiVisionEngine]: Gemini نفسه يقرأ صورة الصفحة فلا حاجة لمكتبة OCR.
/// لإضافة محرك أوفلاين (مثل Tesseract بملف ara) نفّذ هذه الواجهة وغيّر [PdfExamConfig.ocrEngine].
/// لو رجع [recognize] نصًا يُرسل مع صورة الصفحة، والصورة هي المرجع عند أي اختلاف،
/// وتُعلَّم أسئلة هذه الصفحة بأنها من OCR.
abstract class OcrEngine {
  String get name;

  /// يرجع نص الصفحة أو null لو المحرك لا يُنتج نصًا (الموديل يقرأ الصورة بنفسه).
  Future<String?> recognize(Uint8List jpegBytes, int pageNumber);
}

class GeminiVisionEngine implements OcrEngine {
  @override
  String get name => 'Gemini Vision';

  @override
  Future<String?> recognize(Uint8List jpegBytes, int pageNumber) async => null;
}

/// إعدادات الميزة القابلة للتغيير من مكان واحد.
class PdfExamConfig {
  PdfExamConfig._();

  /// محرك الـ OCR المستخدم (الافتراضي Gemini Vision).
  static OcrEngine ocrEngine = GeminiVisionEngine();

  /// حجم الدفعة (عدد الصفحات) — بين 3 و 5.
  static const int batchSize = 4;

  /// تداخل صفحة واحدة بين كل دفعتين.
  static const int batchOverlap = 1;

  /// عدد الطلبات المتوازية (حد أقصى 3).
  static const int maxParallelRequests = 3;

  /// عرض صورة الصفحة الممسوحة وجودة الـ JPEG.
  static const int imageWidth = 1600;
  static const int jpegQuality = 80;

  /// أقل عدد حروف ليُعتبر نص الصفحة كافيًا.
  static const int minTextChars = 40;
}

/// محتوى صفحة واحدة بعد "القراءة السريعة".
class PageContent {
  final int pageNumber; // يبدأ من 1
  final String text;

  /// نص الصفحة سليم ومقروء (يُرسل كنص).
  final bool textOk;

  /// الصفحة فيها شكل/جدول/معادلة محتمل فنرسل الصورة مع النص.
  final bool sendImageWithText;

  /// صفحة ممسوحة أو نصها مشوه → تُرسل كصورة فقط.
  bool get isScan => !textOk;

  Uint8List? jpeg;
  String? ocrText;

  PageContent({
    required this.pageNumber,
    required this.text,
    required this.textOk,
    required this.sendImageWithText,
  });

  bool get needsImage => isScan || sendImageWithText;
}

/// قراءة الـ PDF: النص أولًا محليًا، والصورة عند الحاجة فقط.
class PdfSource {
  final PdfDocument _doc;
  final List<PageContent> pages;

  PdfSource._(this._doc, this.pages);

  int get pageCount => pages.length;

  static final RegExp _visualHint = RegExp(
    r'(شكل|الشكل|رسم|الرسم|جدول|الجدول|خريطة|الخريطة|مخطط|المخطط|figure|fig\.|diagram|table|graph|chart|\bmap\b|[√∑∫π∞≤≥≠±°→←⇒]|\\frac|\^)',
    caseSensitive: false,
  );

  /// يفتح الملف ويستخرج نص كل الصفحات محليًا بدون OCR.
  static Future<PdfSource> open(Uint8List bytes) async {
    try {
      await pdfrxFlutterInitialize();
      final doc = await PdfDocument.openData(bytes);
      final pages = <PageContent>[];
      for (var i = 0; i < doc.pages.length; i++) {
        String text = '';
        try {
          final raw = await doc.pages[i].loadText();
          text = _cleanText(raw?.fullText ?? '');
        } catch (_) {
          text = '';
        }
        final ok = isReadable(text);
        pages.add(PageContent(
          pageNumber: i + 1,
          text: text,
          textOk: ok,
          sendImageWithText: ok && _visualHint.hasMatch(text),
        ));
      }
      if (pages.isEmpty) {
        await doc.dispose();
        throw PdfExamException(PdfExamErrorKind.unreadable, 'الملف لا يحتوي على صفحات.');
      }
      return PdfSource._(doc, pages);
    } on PdfExamException {
      rethrow;
    } catch (_) {
      throw PdfExamException(PdfExamErrorKind.unreadable, 'تعذرت قراءة ملف الـ PDF. تأكد أنه سليم وغير محمي بكلمة مرور ثم اختر ملفًا آخر.');
    }
  }

  static String _cleanText(String t) => PdfReader.cleanExtractedText(t);

  /// هل النص المستخرج كافٍ ومقروء (مش فاضي ولا رموز غريبة)؟
  @visibleForTesting
  static bool isReadable(String text) => PdfReader.isTextReadable(text);

  /// يجهّز صورة الصفحة (عرض ~1600px، JPEG جودة 80) عند الحاجة.
  Future<void> ensureImage(PageContent p) async {
    if (p.jpeg != null) return;
    try {
      final page = _doc.pages[p.pageNumber - 1];
      p.jpeg = await PdfReader.renderPageToJpeg(
        page,
        targetWidth: PdfExamConfig.imageWidth,
        quality: PdfExamConfig.jpegQuality,
      );
      final ocr = await PdfExamConfig.ocrEngine.recognize(p.jpeg!, p.pageNumber);
      if (ocr != null && ocr.trim().isNotEmpty) p.ocrText = ocr;
    } catch (_) {
      throw PdfExamException(PdfExamErrorKind.unreadable, 'تعذر تجهيز صورة الصفحة ${p.pageNumber}. جرّب ملفًا آخر.');
    }
  }

  Future<void> dispose() async {
    try {
      await _doc.dispose();
    } catch (_) {}
  }
}
