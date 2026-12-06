import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

/// معلومات صفحة مستخرجة من ملف PDF.
class PdfPageData {
  final int pageNumber; // ترقيم يبدأ من 1
  final String text;
  final bool isReadable;
  final bool hasVisualContent;
  Uint8List? jpegBytes;
  String? ocrText;

  PdfPageData({
    required this.pageNumber,
    required this.text,
    required this.isReadable,
    this.hasVisualContent = false,
    this.jpegBytes,
    this.ocrText,
  });

  bool get isScanned => !isReadable;
  bool get needsImage => isScanned || hasVisualContent;
}

/// تمثيل دفعة من صفحات الـ PDF مع التداخل.
class PdfPageBatch {
  final int batchIndex;
  final int startPageIndex; // 0-based
  final int endPageIndex; // 0-based exclusive

  const PdfPageBatch({
    required this.batchIndex,
    required this.startPageIndex,
    required this.endPageIndex,
  });

  int get firstPageNumber => startPageIndex + 1;
  int get lastPageNumber => endPageIndex;
  int get pageCount => endPageIndex - startPageIndex;
}

/// قارئ ومحلل ملفات الـ PDF محلياً مع دعم استخراج النصوص وتحويل الصور.
class PdfReader {
  /// العرض القياسي وجودة الـ JPEG للصفحات الممسوحة.
  static const int defaultImageWidth = 1600;
  static const int defaultJpegQuality = 80;
  static const int minReadableChars = 40;

  static final RegExp _visualHintPattern = RegExp(
    r'(شكل|الشكل|رسم|الرسم|جدول|الجدول|خريطة|الخريطة|مخطط|المخطط|figure|fig\.|diagram|table|graph|chart|\bmap\b|[√∑∫π∞≤≥≠±°→←⇒]|\\frac|\^)',
    caseSensitive: false,
  );

  /// قراءة المستند واستخراج نصوص جميع الصفحات محلياً.
  static Future<List<PdfPageData>> extractPages(Uint8List bytes) async {
    await pdfrxFlutterInitialize();
    final doc = await PdfDocument.openData(bytes);
    try {
      final pages = <PdfPageData>[];
      for (var i = 0; i < doc.pages.length; i++) {
        String text = '';
        try {
          final raw = await doc.pages[i].loadText();
          text = cleanExtractedText(raw?.fullText ?? '');
        } catch (_) {
          text = '';
        }

        final readable = isTextReadable(text);
        final visual = readable && _visualHintPattern.hasMatch(text);

        pages.add(PdfPageData(
          pageNumber: i + 1,
          text: text,
          isReadable: readable,
          hasVisualContent: visual,
        ));
      }
      return pages;
    } finally {
      await doc.dispose();
    }
  }

  /// تنظيف النصوص المستخرجة من الفراغات والأسطر الزائدة.
  static String cleanExtractedText(String text) {
    return text
        .replaceAll('\r', '')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  /// التحقق من أن النص المستخرج مفهوم ومقروء وليس رموزاً معطوبة أو صفحة ممسوحة.
  static bool isTextReadable(String text) {
    final s = text.replaceAll(RegExp(r'\s+'), '');
    if (s.length < minReadableChars) return false;

    final good = RegExp(
      r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFFa-zA-Z0-9.,;:?!()\[\]{}/+=\-_*%\u060C\u061B\u061F"' "'" r'×÷]',
    ).allMatches(s).length;

    final bad = RegExp(r'[\uFFFD\uE000-\uF8FF\u0000-\u0008]').allMatches(s).length;
    final garbled = RegExp(r'[\u00C0-\u00FF]').allMatches(s).length;

    return good / s.length >= 0.75 && bad / s.length < 0.03 && garbled / s.length < 0.1;
  }

  /// تحويل صفحة ممسوحة إلى صورة JPEG (عرض 1600px وجودة 80).
  static Future<Uint8List> renderPageToJpeg(
    PdfPage page, {
    int targetWidth = defaultImageWidth,
    int quality = defaultJpegQuality,
  }) async {
    final scale = targetWidth / page.width;
    final rendered = await page.render(
      fullWidth: targetWidth.toDouble(),
      fullHeight: page.height * scale,
    );

    if (rendered == null) {
      throw StateError('تعذر تصيير صفحة الـ PDF كصورة');
    }

    try {
      final args = _JpegCompressArgs(
        pixels: Uint8List.fromList(rendered.pixels),
        width: rendered.width,
        height: rendered.height,
        quality: quality,
      );
      return await compute(_compressToJpegIsolate, args);
    } finally {
      rendered.dispose();
    }
  }

  /// تقسيم عدد الصفحات إلى دفعات (3 إلى 5 صفحات) مع تداخل صفحة واحدة بين كل دفعتين لمنع انقطاع الأسئلة.
  static List<PdfPageBatch> createBatches({
    required int totalPages,
    int batchSize = 4,
    int overlap = 1,
  }) {
    final clampedBatchSize = batchSize.clamp(3, 5);
    final clampedOverlap = overlap.clamp(0, clampedBatchSize - 1);
    final batches = <PdfPageBatch>[];

    var start = 0;
    while (start < totalPages) {
      final end = (start + clampedBatchSize).clamp(0, totalPages).toInt();
      batches.add(PdfPageBatch(
        batchIndex: batches.length,
        startPageIndex: start,
        endPageIndex: end,
      ));
      if (end >= totalPages) break;
      start = end - clampedOverlap;
    }

    return batches;
  }
}

class _JpegCompressArgs {
  final Uint8List pixels;
  final int width;
  final int height;
  final int quality;

  _JpegCompressArgs({
    required this.pixels,
    required this.width,
    required this.height,
    required this.quality,
  });
}

Uint8List _compressToJpegIsolate(_JpegCompressArgs args) {
  final image = img.Image.fromBytes(
    width: args.width,
    height: args.height,
    bytes: args.pixels.buffer,
    numChannels: 4,
    order: img.ChannelOrder.bgra,
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: args.quality));
}
