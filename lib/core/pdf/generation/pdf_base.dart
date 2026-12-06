import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../fonts/pdf_fonts.dart';

/// الأساس الموحد لإنشاء مستندات PDF بحجم A4 واتجاه RTL مع خطوط عربية ورسم الرموز.
class PdfBase {
  /// إنشاء مستند PDF مهيأ بالكامل بالخطوط العربية واتجاه RTL.
  static Future<pw.Document> createDocument({PdfFontBundle? fontBundle}) async {
    final fonts = fontBundle ?? await PdfFonts.load();
    final theme = pw.ThemeData.withFont(
      base: fonts.font,
      bold: fonts.fontBold,
      fontFallback: fonts.fontFallback,
    );

    return pw.Document(theme: theme);
  }

  /// إعداد سمة الصفحة A4 RTL الموحدة.
  static pw.PageTheme createPageTheme({
    required pw.ThemeData theme,
    pw.EdgeInsets margin = const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    pw.PageOrientation orientation = pw.PageOrientation.portrait,
    pw.Widget Function(pw.Context context)? buildBackground,
  }) {
    return pw.PageTheme(
      pageFormat: orientation == pw.PageOrientation.portrait ? PdfPageFormat.a4 : PdfPageFormat.a4.landscape,
      theme: theme,
      margin: margin,
      orientation: orientation,
      textDirection: pw.TextDirection.rtl,
      buildBackground: buildBackground,
    );
  }

  // ---------------------------------------------------------------------------
  // نصوص ومحاذاة RTL
  // ---------------------------------------------------------------------------

  /// نص عربي مع مراعاة اتجاه RTL.
  static pw.Widget text(
    String content, {
    double size = 11,
    bool bold = false,
    PdfColor color = PdfColors.black,
    pw.TextAlign align = pw.TextAlign.right,
    int? maxLines,
    pw.TextOverflow overflow = pw.TextOverflow.clip,
  }) {
    return pw.Text(
      content,
      textDirection: pw.TextDirection.rtl,
      textAlign: align,
      maxLines: maxLines,
      overflow: overflow,
      style: pw.TextStyle(
        fontSize: size,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: color,
      ),
    );
  }

  /// صف أفقي متوافق مع RTL.
  static pw.Widget row({
    required List<pw.Widget> children,
    pw.MainAxisAlignment mainAxisAlignment = pw.MainAxisAlignment.start,
    pw.CrossAxisAlignment crossAxisAlignment = pw.CrossAxisAlignment.center,
  }) {
    return pw.Row(
      mainAxisAlignment: mainAxisAlignment,
      crossAxisAlignment: crossAxisAlignment,
      children: children,
    );
  }

  /// صف LTR مخصص للعناصر التي تُقرأ من اليسار لليمين (مثل أرقام الهواتف أو درجات الأسئلة).
  static pw.Widget ltrRow({
    required List<pw.Widget> children,
    pw.MainAxisAlignment mainAxisAlignment = pw.MainAxisAlignment.start,
    pw.CrossAxisAlignment crossAxisAlignment = pw.CrossAxisAlignment.center,
  }) {
    return pw.Directionality(
      textDirection: pw.TextDirection.ltr,
      child: pw.Row(
        mainAxisAlignment: mainAxisAlignment,
        crossAxisAlignment: crossAxisAlignment,
        children: children,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // رسم الرموز بالأشكال (pw shapes) بدل الحروف لتفادي المربعات
  // ---------------------------------------------------------------------------

  /// رسم دائرة اختيار فارغة (○).
  static pw.Widget circleSymbol({
    double size = 8,
    PdfColor color = PdfColors.black,
    double strokeWidth = 0.8,
  }) {
    return pw.Container(
      width: size,
      height: size,
      decoration: pw.BoxDecoration(
        shape: pw.BoxShape.circle,
        color: PdfColors.white,
        border: pw.Border.all(color: color, width: strokeWidth),
      ),
    );
  }

  /// رسم علامة صح (✓) كمسار هندسي مرسوم.
  static pw.Widget checkSymbol({
    double size = 12,
    PdfColor color = PdfColors.black,
    double strokeWidth = 1.6,
  }) {
    return pw.CustomPaint(
      size: PdfPoint(size, size),
      painter: (canvas, pSize) {
        final w = pSize.x;
        final h = pSize.y;
        canvas.setStrokeColor(color);
        canvas.setLineWidth(strokeWidth);
        canvas.setLineCap(PdfLineCap.round);
        canvas.setLineJoin(PdfLineJoin.round);

        // نقطة البداية (يسار منتصف)، نقطة القاع، نقطة النهاية (يمين أعلى)
        canvas.moveTo(w * 0.15, h * 0.50);
        canvas.lineTo(w * 0.42, h * 0.85);
        canvas.lineTo(w * 0.88, h * 0.20);
        canvas.strokePath();
      },
    );
  }

  /// رسم سهم لليسار (←) كمسار هندسي (يناسب اللغة العربية).
  static pw.Widget arrowLeftSymbol({
    double width = 14,
    double height = 10,
    PdfColor color = PdfColors.black,
    double strokeWidth = 1.4,
  }) {
    return pw.CustomPaint(
      size: PdfPoint(width, height),
      painter: (canvas, size) {
        final w = size.x;
        final h = size.y;
        final midY = h / 2;

        canvas.setStrokeColor(color);
        canvas.setLineWidth(strokeWidth);
        canvas.setLineCap(PdfLineCap.round);

        // خط السهم الأفقي
        canvas.moveTo(w * 0.95, midY);
        canvas.lineTo(w * 0.1, midY);

        // رأس السهم المتجه يساراً
        canvas.moveTo(w * 0.45, h * 0.15);
        canvas.lineTo(w * 0.1, midY);
        canvas.lineTo(w * 0.45, h * 0.85);

        canvas.strokePath();
      },
    );
  }

  /// رسم سهم لليمين (→) كمسار هندسي.
  static pw.Widget arrowRightSymbol({
    double width = 14,
    double height = 10,
    PdfColor color = PdfColors.black,
    double strokeWidth = 1.4,
  }) {
    return pw.CustomPaint(
      size: PdfPoint(width, height),
      painter: (canvas, size) {
        final w = size.x;
        final h = size.y;
        final midY = h / 2;

        canvas.setStrokeColor(color);
        canvas.setLineWidth(strokeWidth);
        canvas.setLineCap(PdfLineCap.round);

        // خط السهم الأفقي
        canvas.moveTo(w * 0.05, midY);
        canvas.lineTo(w * 0.9, midY);

        // رأس السهم المتجه يميناً
        canvas.moveTo(w * 0.55, h * 0.15);
        canvas.lineTo(w * 0.9, midY);
        canvas.lineTo(w * 0.55, h * 0.85);

        canvas.strokePath();
      },
    );
  }
}
