import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'pdf_base.dart';
import 'pdf_theme.dart';

/// مكونات واجهة الـ PDF الموحدة للامتحانات وتقارير التطبيق.
class PdfComponents {
  // ---------------------------------------------------------------------------
  // 1. الترويسة المعتمدة
  // ---------------------------------------------------------------------------

  /// ترويسة الامتحان الرسمية:
  /// - عنوان الامتحان في المنتصف بخط كبير غامق (20)
  /// - تحته خط مزدوج رفيع بلون primary
  /// - تحته صف خلايا (تسمية صغيرة فوق والقيمة تحتها): المادة، الصف، الزمن، إعداد، الدرجة الكلية. الخلية الفاضية تتحذف.
  /// - تحتها "اسم الطالب" و"رقم الجلوس" على خطوط منقطة.
  /// - بدون اسم جهة وبدون تاريخ.
  static pw.Widget examHeader({
    required String title,
    required List<({String label, String value})> metaItems,
    PdfTheme theme = PdfTheme.standard,
  }) {
    // تصفية العناصر الفارغة
    final validItems = metaItems.where((e) => e.value.trim().isNotEmpty).toList();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // 1. عنوان الامتحان في المنتصف
        pw.Center(
          child: PdfBase.text(
            title.trim().isEmpty ? 'امتحان' : title.trim(),
            size: theme.titleSize,
            bold: true,
            color: theme.primary,
            align: pw.TextAlign.center,
          ),
        ),
        pw.SizedBox(height: theme.space4),

        // 2. خط مزدوج رفيع بلون primary
        _doubleLine(theme),
        pw.SizedBox(height: theme.space8),

        // 3. صف خلايا البيانات الوصفية (تسمية صغيرة فوق والقيمة تحتها)
        if (validItems.isNotEmpty) ...[
          pw.Container(
            padding: pw.EdgeInsets.symmetric(horizontal: theme.space8, vertical: theme.space4),
            decoration: pw.BoxDecoration(
              color: theme.fillSoft,
              borderRadius: pw.BorderRadius.circular(theme.borderRadius),
              border: pw.Border.all(color: theme.line, width: 0.6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: validItems.map((item) => _metaCell(item.label, item.value, theme)).toList(),
            ),
          ),
          pw.SizedBox(height: theme.space8),
        ],

        // 4. اسم الطالب ورقم الجلوس على خطوط منقطة
        _studentIdentificationRow(theme),
        pw.SizedBox(height: theme.space8),
      ],
    );
  }

  /// خط مزدوج أنيق بلون primary
  static pw.Widget _doubleLine(PdfTheme theme) {
    return pw.Column(
      children: [
        pw.Container(height: 1.0, color: theme.primary),
        pw.SizedBox(height: 1.8),
        pw.Container(height: 0.6, color: theme.primary),
      ],
    );
  }

  /// خلية واحدة للبيانات الوصفية (تسمية فوق، قيمة تحت)
  static pw.Widget _metaCell(String label, String value, PdfTheme theme) {
    return pw.Expanded(
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          PdfBase.text(label, size: theme.smallSize, color: theme.muted, align: pw.TextAlign.center),
          pw.SizedBox(height: 1.5),
          PdfBase.text(value, size: theme.bodySize, bold: true, color: theme.text, align: pw.TextAlign.center),
        ],
      ),
    );
  }

  /// سطر اسم الطالب ورقم الجلوس مع خطوط منقطة للكتابة اليدوية
  static pw.Widget _studentIdentificationRow(PdfTheme theme) {
    return pw.Row(
      children: [
        PdfBase.text('اسم الطالب: ', size: theme.bodySize, bold: true, color: theme.text),
        pw.Expanded(
          flex: 5,
          child: _dottedLine(theme),
        ),
        pw.SizedBox(width: theme.space12),
        PdfBase.text('رقم الجلوس: ', size: theme.bodySize, bold: true, color: theme.text),
        pw.Expanded(
          flex: 2,
          child: _dottedLine(theme),
        ),
      ],
    );
  }

  /// رسم خط منقط
  static pw.Widget _dottedLine(PdfTheme theme) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 8),
      height: 1,
      child: pw.LayoutBuilder(
        builder: (ctx, constraints) {
          final boxWidth = constraints?.maxWidth ?? 100;
          const dashWidth = 2.0;
          const dashSpace = 2.5;
          final dashCount = (boxWidth / (dashWidth + dashSpace)).floor();
          return pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: List.generate(
              dashCount,
              (_) => pw.SizedBox(width: dashWidth, height: 0.8, child: pw.DecoratedBox(decoration: pw.BoxDecoration(color: theme.muted))),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. الفوتر
  // ---------------------------------------------------------------------------

  /// الفوتر المعتمد: خط رفيع، في المنتصف "صفحة N من M"، ونص اختياري على الجانب
  static pw.Widget examFooter({
    required pw.Context context,
    String optionalText = '',
    PdfTheme theme = PdfTheme.standard,
  }) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(height: 0.6, color: theme.line),
        pw.SizedBox(height: theme.space4),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: PdfBase.text(
                optionalText.trim(),
                size: theme.smallSize,
                color: theme.muted,
                align: pw.TextAlign.right,
              ),
            ),
            PdfBase.text(
              'صفحة ${context.pageNumber} من ${context.pagesCount}',
              size: theme.smallSize,
              color: theme.muted,
              align: pw.TextAlign.center,
            ),
            pw.Expanded(child: pw.SizedBox()),
          ],
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. عنوان القسم
  // ---------------------------------------------------------------------------

  /// شريط fillSoft بخط جانبي سميك primary يمين، "أولاً: العنوان"، وعلى الطرف الآخر "(عدد الأسئلة · مجموع الدرجات)"
  static pw.Widget sectionHeader({
    required String title,
    String subtitle = '',
    PdfTheme theme = PdfTheme.standard,
  }) {
    return pw.Container(
      margin: pw.EdgeInsets.symmetric(vertical: theme.space4),
      decoration: pw.BoxDecoration(
        color: theme.fillSoft,
        borderRadius: pw.BorderRadius.circular(theme.borderRadius),
        border: pw.Border.all(color: theme.line, width: 0.6),
      ),
      child: pw.Row(
        children: [
          // خط جانبي سميك primary يمين
          pw.Container(
            width: 3.5,
            height: 24,
            decoration: pw.BoxDecoration(
              color: theme.primary,
              borderRadius: pw.BorderRadius.only(
                topRight: pw.Radius.circular(theme.borderRadius),
                bottomRight: pw.Radius.circular(theme.borderRadius),
              ),
            ),
          ),
          pw.SizedBox(width: theme.space8),
          pw.Expanded(
            child: PdfBase.text(
              title,
              size: theme.sectionTitleSize,
              bold: true,
              color: theme.primary,
            ),
          ),
          if (subtitle.trim().isNotEmpty)
            pw.Padding(
              padding: pw.EdgeInsets.only(left: theme.space8),
              child: PdfBase.text(
                subtitle,
                size: theme.smallSize,
                color: theme.muted,
              ),
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. دائرة الرقم ودائرة الاختيار وشارات الدرجة
  // ---------------------------------------------------------------------------

  /// دائرة رقم السؤال بلون primary ورقم أبيض بداخلها
  static pw.Widget questionNumberCircle(int number, {PdfTheme theme = PdfTheme.standard}) {
    return pw.Container(
      width: 17,
      height: 17,
      decoration: pw.BoxDecoration(
        shape: pw.BoxShape.circle,
        color: theme.primary,
      ),
      child: pw.Center(
        child: PdfBase.text(
          '$number',
          size: theme.smallSize,
          bold: true,
          color: PdfColors.white,
          align: pw.TextAlign.center,
        ),
      ),
    );
  }

  /// صندوق الدرجة الصغير يسار السطر (مثل "[2 درجات]")
  static pw.Widget marksBox(String label, {PdfTheme theme = PdfTheme.standard}) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
      decoration: pw.BoxDecoration(
        color: theme.fillSoft,
        borderRadius: pw.BorderRadius.circular(3),
        border: pw.Border.all(color: theme.line, width: 0.6),
      ),
      child: PdfBase.text(
        label,
        size: theme.smallSize,
        bold: true,
        color: theme.primary,
      ),
    );
  }

  /// دائرة مرسومة وبداخلها الحرف (أ، ب، ج، د) للاختيار من متعدد
  static pw.Widget choiceLetterCircle(String letter, {PdfTheme theme = PdfTheme.standard}) {
    return pw.Container(
      width: 14,
      height: 14,
      decoration: pw.BoxDecoration(
        shape: pw.BoxShape.circle,
        color: PdfColors.white,
        border: pw.Border.all(color: theme.text, width: 0.8),
      ),
      child: pw.Center(
        child: PdfBase.text(
          letter,
          size: 8.5,
          bold: true,
          color: theme.text,
          align: pw.TextAlign.center,
        ),
      ),
    );
  }

  /// صندوق القطعة المظلل بخلفية fillSoft قبل أسئلتها
  static pw.Widget passageBox(String passage, {PdfTheme theme = PdfTheme.standard}) {
    return pw.Container(
      margin: pw.EdgeInsets.only(top: theme.space4, bottom: theme.space4),
      padding: pw.EdgeInsets.all(theme.space8),
      decoration: pw.BoxDecoration(
        color: theme.fillSoft,
        borderRadius: pw.BorderRadius.circular(theme.borderRadius),
        border: pw.Border.all(color: theme.line, width: 0.6),
      ),
      child: PdfBase.text(
        passage,
        size: theme.bodySize,
        color: theme.text,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 5. الشارات المعتمدة للطباعة (تعتمد على النص والحدود لتطبع واضحة بالأبيض والأسود)
  // ---------------------------------------------------------------------------

  /// شارة معتمدة لمصدر الإجابة:
  /// - "من الملف": إطار محايد + علامة صح هندسية
  /// - "من خارج الملف": إطار بارز وتنبيه (warning) + مثلث تحذير مرسوم
  /// - "راجع": إطار بارز عريض (danger) + علامة X مرسومة
  static pw.Widget answerSourceBadge(String? source, {PdfTheme theme = PdfTheme.standard}) {
    String label;
    PdfColor color;
    PdfColor bg;
    pw.Widget icon;

    if (source == 'outside_pdf') {
      label = 'من خارج الملف';
      color = theme.warning;
      bg = const PdfColor.fromInt(0xFFFEF3C7);
      icon = _warningTriangle(color: color);
    } else if (source == 'needs_teacher_review') {
      label = 'راجع';
      color = theme.danger;
      bg = const PdfColor.fromInt(0xFFFEE2E2);
      icon = _crossSymbol(color: color);
    } else {
      label = 'من الملف';
      color = theme.muted;
      bg = theme.fillSoft;
      icon = PdfBase.checkSymbol(size: 8, color: color, strokeWidth: 1.2);
    }

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: pw.BorderRadius.circular(3),
        border: pw.Border.all(color: color, width: 0.8),
      ),
      child: pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          icon,
          pw.SizedBox(width: 3.5),
          PdfBase.text(
            label,
            size: theme.smallSize,
            bold: true,
            color: color,
            align: pw.TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// رسم علامة X هندسياً
  static pw.Widget _crossSymbol({double size = 8, PdfColor color = PdfColors.red}) {
    return pw.CustomPaint(
      size: PdfPoint(size, size),
      painter: (canvas, pSize) {
        canvas.setStrokeColor(color);
        canvas.setLineWidth(1.3);
        canvas.setLineCap(PdfLineCap.round);
        canvas.moveTo(1.5, 1.5);
        canvas.lineTo(pSize.x - 1.5, pSize.y - 1.5);
        canvas.moveTo(pSize.x - 1.5, 1.5);
        canvas.lineTo(1.5, pSize.y - 1.5);
        canvas.strokePath();
      },
    );
  }

  /// رسم مثلث تحذير هندسياً
  static pw.Widget _warningTriangle({double size = 8, PdfColor color = PdfColors.orange}) {
    return pw.CustomPaint(
      size: PdfPoint(size, size),
      painter: (canvas, pSize) {
        canvas.setStrokeColor(color);
        canvas.setLineWidth(1.1);
        canvas.setLineCap(PdfLineCap.round);
        canvas.setLineJoin(PdfLineJoin.round);
        canvas.moveTo(pSize.x / 2, 1);
        canvas.lineTo(pSize.x - 1, pSize.y - 1);
        canvas.lineTo(1, pSize.y - 1);
        canvas.lineTo(pSize.x / 2, 1);
        canvas.strokePath();
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 6. جدول RTL بصفوف متبادلة لخفة القراءة
  // ---------------------------------------------------------------------------

  /// جدول RTL رسمي لورقة الإجابة بصفوف متبادلة
  static pw.Widget rtlTable({
    required List<String> headers,
    required List<List<pw.Widget>> rows,
    Map<int, pw.TableColumnWidth>? columnWidths,
    PdfTheme theme = PdfTheme.standard,
  }) {
    return pw.Table(
      columnWidths: columnWidths,
      border: pw.TableBorder.all(color: theme.line, width: 0.6),
      children: [
        // ترويسة الجدول
        pw.TableRow(
          decoration: pw.BoxDecoration(color: theme.primary),
          children: headers
              .map((h) => pw.Container(
                    padding: pw.EdgeInsets.symmetric(horizontal: theme.space4, vertical: theme.space4),
                    child: PdfBase.text(
                      h,
                      size: theme.bodySize,
                      bold: true,
                      color: PdfColors.white,
                      align: pw.TextAlign.center,
                    ),
                  ))
              .toList(),
        ),
        // صفوف الجدول المتبادلة
        ...rows.asMap().entries.map((entry) {
          final i = entry.key;
          final cells = entry.value;
          final isEven = i % 2 == 0;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: isEven ? PdfColors.white : theme.fillSoft),
            children: cells
                .map((cell) => pw.Container(
                      padding: pw.EdgeInsets.symmetric(horizontal: theme.space4, vertical: theme.space4),
                      alignment: pw.Alignment.center,
                      child: cell,
                    ))
                .toList(),
          );
        }),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 7. مكونات التقارير الرسمية (مالية، حضور، متابعة)
  // ---------------------------------------------------------------------------

  /// ترويسة التقارير الرسمية:
  /// - عنوان التقرير بخط عريض بحجم كبير ولون primary
  /// - تحته خط مزدوج رفيع بلون primary
  /// - صف خلايا بيانات التقرير (مثل التاريخ، المادة، المجموعة، اسم المعلم)
  static pw.Widget reportHeader({
    required String title,
    String? subtitle,
    List<({String label, String value})> metaItems = const [],
    PdfTheme theme = PdfTheme.standard,
  }) {
    final validItems = metaItems.where((e) => e.value.trim().isNotEmpty).toList();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                PdfBase.text(
                  title.trim(),
                  size: theme.titleSize,
                  bold: true,
                  color: theme.primary,
                ),
                if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                  pw.SizedBox(height: 2),
                  PdfBase.text(
                    subtitle.trim(),
                    size: theme.smallSize,
                    color: theme.muted,
                  ),
                ],
              ],
            ),
            pw.Container(
              padding: pw.EdgeInsets.symmetric(horizontal: theme.space8, vertical: theme.space4),
              decoration: pw.BoxDecoration(
                color: theme.primary,
                borderRadius: pw.BorderRadius.circular(theme.borderRadius),
              ),
              child: PdfBase.text(
                'مُساعِد المُعلِّم',
                size: theme.smallSize,
                bold: true,
                color: PdfColors.white,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: theme.space4),
        _doubleLine(theme),
        if (validItems.isNotEmpty) ...[
          pw.SizedBox(height: theme.space8),
          pw.Container(
            padding: pw.EdgeInsets.symmetric(horizontal: theme.space8, vertical: theme.space4),
            decoration: pw.BoxDecoration(
              color: theme.fillSoft,
              borderRadius: pw.BorderRadius.circular(theme.borderRadius),
              border: pw.Border.all(color: theme.line, width: 0.6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: validItems.map((item) => _metaCell(item.label, item.value, theme)).toList(),
            ),
          ),
        ],
        pw.SizedBox(height: theme.space12),
      ],
    );
  }

  /// بطاقات الملخص في الأعلى (3 أو 4 بحدود رفيعة وأرقام كبيرة)
  static pw.Widget summaryCards({
    required List<({String label, String value, PdfColor? valueColor, String? subtext})> cards,
    PdfTheme theme = PdfTheme.standard,
  }) {
    if (cards.isEmpty) return pw.SizedBox();
    return pw.Container(
      margin: pw.EdgeInsets.only(bottom: theme.space12),
      child: pw.Row(
        children: cards.asMap().entries.map((entry) {
          final idx = entry.key;
          final card = entry.value;
          final vCol = card.valueColor ?? theme.primary;
          return pw.Expanded(
            child: pw.Container(
              margin: pw.EdgeInsets.only(
                left: idx < cards.length - 1 ? theme.space8 : 0,
              ),
              padding: pw.EdgeInsets.symmetric(horizontal: theme.space8, vertical: theme.space8),
              decoration: pw.BoxDecoration(
                color: theme.fillSoft,
                borderRadius: pw.BorderRadius.circular(theme.borderRadius),
                border: pw.Border.all(color: theme.line, width: 0.6),
              ),
              child: pw.Column(
                mainAxisSize: pw.MainAxisSize.min,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  PdfBase.text(
                    card.label,
                    size: theme.smallSize,
                    color: theme.muted,
                    align: pw.TextAlign.center,
                  ),
                  pw.SizedBox(height: 3),
                  PdfBase.text(
                    card.value,
                    size: 16,
                    bold: true,
                    color: vCol,
                    align: pw.TextAlign.center,
                  ),
                  if (card.subtext != null && card.subtext!.trim().isNotEmpty) ...[
                    pw.SizedBox(height: 2),
                    PdfBase.text(
                      card.subtext!.trim(),
                      size: 8,
                      color: theme.muted,
                      align: pw.TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// جدول تقرير رسمي:
  /// - رأس بخلفية primary ونص أبيض
  /// - صفوف متبادلة (أبيض و fillSoft)
  /// - صف إجمالي في الأسفل (اختياري)
  /// - تكرار رأس الجدول في كل صفحة (repeatHeader: true)
  static pw.Widget reportTable({
    required List<String> headers,
    required List<List<String>> data,
    List<String>? totalRow,
    Map<int, pw.TableColumnWidth>? columnWidths,
    Map<int, pw.Alignment>? cellAlignments,
    PdfTheme theme = PdfTheme.standard,
  }) {
    return pw.Table(
      columnWidths: columnWidths,
      border: pw.TableBorder.all(color: theme.line, width: 0.5),
      children: [
        // ترويسة الجدول (تتكرر في كل صفحة)
        pw.TableRow(
          decoration: pw.BoxDecoration(color: theme.primary),
          repeat: true,
          children: headers.asMap().entries.map((e) {
            return pw.Container(
              padding: pw.EdgeInsets.symmetric(horizontal: theme.space4, vertical: 5),
              alignment: cellAlignments?[e.key] ?? pw.Alignment.center,
              child: PdfBase.text(
                e.value,
                size: theme.smallSize,
                bold: true,
                color: PdfColors.white,
                align: pw.TextAlign.center,
              ),
            );
          }).toList(),
        ),
        // صفوف الجدول المتبادلة
        ...data.asMap().entries.map((entry) {
          final idx = entry.key;
          final row = entry.value;
          final isEven = idx % 2 == 0;
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: isEven ? PdfColors.white : theme.fillSoft),
            children: row.asMap().entries.map((cellEntry) {
              final colIdx = cellEntry.key;
              final cellText = cellEntry.value;
              return pw.Container(
                padding: pw.EdgeInsets.symmetric(horizontal: theme.space4, vertical: 4.5),
                alignment: cellAlignments?[colIdx] ?? pw.Alignment.center,
                child: PdfBase.text(
                  cellText,
                  size: 8.5,
                  color: theme.text,
                  align: cellAlignments?[colIdx] == pw.Alignment.centerRight
                      ? pw.TextAlign.right
                      : pw.TextAlign.center,
                ),
              );
            }).toList(),
          );
        }),
        // صف الإجمالي في الأسفل
        if (totalRow != null && totalRow.isNotEmpty)
          pw.TableRow(
            decoration: pw.BoxDecoration(
              color: PdfColor(theme.primary.red, theme.primary.green, theme.primary.blue, 0.10),
            ),
            children: totalRow.asMap().entries.map((cellEntry) {
              final colIdx = cellEntry.key;
              final cellText = cellEntry.value;
              return pw.Container(
                padding: pw.EdgeInsets.symmetric(horizontal: theme.space4, vertical: 5),
                alignment: cellAlignments?[colIdx] ?? pw.Alignment.center,
                child: PdfBase.text(
                  cellText,
                  size: 9.0,
                  bold: true,
                  color: theme.primary,
                  align: cellAlignments?[colIdx] == pw.Alignment.centerRight
                      ? pw.TextAlign.right
                      : pw.TextAlign.center,
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  /// فوتر التقرير: خط رفيع، "صفحة N من M"، ونص المعلم/التطبيق على الجانب
  static pw.Widget reportFooter({
    required pw.Context context,
    String optionalText = 'مُساعِد المُعلِّم',
    PdfTheme theme = PdfTheme.standard,
  }) {
    return examFooter(context: context, optionalText: optionalText, theme: theme);
  }
}
