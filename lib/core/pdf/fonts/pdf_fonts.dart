import 'dart:io';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// حزمة الخطوط المحملة للـ PDF.
class PdfFontBundle {
  final pw.Font font;
  final pw.Font fontBold;
  final List<pw.Font> fontFallback;

  const PdfFontBundle({
    required this.font,
    required this.fontBold,
    this.fontFallback = const [],
  });
}

/// بيانات الخطوط الخام القابلة للنقل عبر Isolate (تُحمَّل على الـ Isolate الرئيسي فقط).
class PdfRawFonts {
  final Uint8List? regularBytes;
  final Uint8List? boldBytes;

  const PdfRawFonts({
    this.regularBytes,
    this.boldBytes,
  });

  /// إعادة بناء [PdfFontBundle] داخل Isolate عامل بدون أي استدعاء لـ rootBundle.
  PdfFontBundle toBundle() {
    pw.Font? regular;
    pw.Font? bold;

    if (regularBytes != null && regularBytes!.isNotEmpty) {
      regular = pw.Font.ttf(
        ByteData.view(
          regularBytes!.buffer,
          regularBytes!.offsetInBytes,
          regularBytes!.lengthInBytes,
        ),
      );
    }
    if (boldBytes != null && boldBytes!.isNotEmpty) {
      bold = pw.Font.ttf(
        ByteData.view(
          boldBytes!.buffer,
          boldBytes!.offsetInBytes,
          boldBytes!.lengthInBytes,
        ),
      );
    }

    regular ??= pw.Font.helvetica();
    bold ??= regular;

    final fallbacks = <pw.Font>[
      pw.Font.helvetica(),
      pw.Font.helveticaBold(),
    ];

    return PdfFontBundle(
      font: regular,
      fontBold: bold,
      fontFallback: fallbacks,
    );
  }
}

/// إدارة مركزية لتحميل وتخزين الخطوط العربية لمستندات PDF.
class PdfFonts {
  static PdfFontBundle? _cached;
  static PdfRawFonts? _cachedRaw;

  /// تحميل البايتات الخام للخطوط على الـ Isolate الرئيسي لتمريرها بأمان إلى `Isolate.run()`.
  static Future<PdfRawFonts> loadRawBytes() async {
    if (_cachedRaw != null) return _cachedRaw!;

    Uint8List? regularBytes;
    Uint8List? boldBytes;

    // 1. التحميل من الأصول المحلية المدمجة عبر rootBundle (على الـ UI Isolate فقط)
    try {
      final regData = await rootBundle.load('assets/fonts/Amiri-Regular.ttf');
      regularBytes = Uint8List.fromList(
        regData.buffer.asUint8List(regData.offsetInBytes, regData.lengthInBytes),
      );

      final boldData = await rootBundle.load('assets/fonts/Amiri-Bold.ttf');
      boldBytes = Uint8List.fromList(
        boldData.buffer.asUint8List(boldData.offsetInBytes, boldData.lengthInBytes),
      );
    } catch (_) {
      // متابعة للبدائل
    }

    // 2. بديل خطوط نظام ويندوز عند عدم توفر الأصول
    if ((regularBytes == null || boldBytes == null) && Platform.isWindows) {
      try {
        final arialReg = File(r'C:\Windows\Fonts\arial.ttf');
        final arialBd = File(r'C:\Windows\Fonts\arialbd.ttf');
        if (arialReg.existsSync()) {
          regularBytes ??= await arialReg.readAsBytes();
          if (arialBd.existsSync()) {
            boldBytes ??= await arialBd.readAsBytes();
          }
        }
      } catch (_) {}
    }

    _cachedRaw = PdfRawFonts(
      regularBytes: regularBytes,
      boldBytes: boldBytes ?? regularBytes,
    );
    return _cachedRaw!;
  }

  /// تحميل الخطوط مرة واحدة وتخزينها في الذاكرة.
  /// يبدأ بخطوط Amiri (Regular + Bold) المدمجة في assets،
  /// مع توفير خطوط احتياطية للأرقام والإنجليزية والنظام.
  static Future<PdfFontBundle> load() async {
    if (_cached != null) return _cached!;

    final raw = await loadRawBytes();
    if (raw.regularBytes != null) {
      _cached = raw.toBundle();
      return _cached!;
    }

    pw.Font? regular;
    pw.Font? bold;
    final fallbacks = <pw.Font>[];

    // 3. محاولة تنزيل خطوط Google Fonts (Cairo / Amiri)
    try {
      regular ??= await PdfGoogleFonts.cairoRegular();
      bold ??= await PdfGoogleFonts.cairoBold();
    } catch (_) {}

    // 4. خطوط قياسية كحد أدنى (Fallback)
    regular ??= pw.Font.helvetica();
    bold ??= regular;

    // إضافة خطوط احتياطية لدعم الأرقام الإنجليزية والرموز اللاتينية
    try {
      fallbacks.add(pw.Font.helvetica());
      fallbacks.add(pw.Font.helveticaBold());
    } catch (_) {}

    _cached = PdfFontBundle(
      font: regular,
      fontBold: bold,
      fontFallback: fallbacks,
    );

    return _cached!;
  }

  /// مسح الذاكرة المؤقتة للخطوط (للإعادة إذا لزم).
  static void clearCache() {
    _cached = null;
    _cachedRaw = null;
  }
}
