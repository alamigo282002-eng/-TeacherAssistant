import 'dart:isolate';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/pdf/fonts/pdf_fonts.dart';
import '../../../core/pdf/generation/pdf_base.dart';
import '../../../core/pdf/generation/pdf_components.dart';
import '../../../core/pdf/generation/pdf_theme.dart';
import '../models/pdf_exam_models.dart';

/// توليد ورقة الامتحان وورقة الإجابة بتصميم PdfTheme و PdfComponents المعتمد (A4 / RTL / خطوط مدمجة).
class ExamPdfBuilder {
  static const List<String> _ordinals = [
    'أولاً', 'ثانيًا', 'ثالثًا', 'رابعًا', 'خامسًا', 'سادسًا', 'سابعًا', 'ثامنًا', 'تاسعًا', 'عاشرًا',
  ];

  static String ordinal(int i) => i < _ordinals.length ? _ordinals[i] : 'القسم ${i + 1}';

  static const List<String> _subLabels = ['أ', 'ب', 'ج', 'د', 'هـ', 'و', 'ز', 'ح', 'ط', 'ي'];
  static String _subLabel(int i) => i < _subLabels.length ? _subLabels[i] : '${i + 1}';

  /// بناء ورقة الامتحان
  static Future<Uint8List> buildExam(PdfExam exam, {PdfTheme theme = PdfTheme.standard}) =>
      _build(exam, answers: false, theme: theme);

  /// بناء ورقة الإجابة
  static Future<Uint8List> buildAnswerSheet(PdfExam exam, {PdfTheme theme = PdfTheme.standard}) =>
      _build(exam, answers: true, theme: theme);

  // ---------------------------------------------------------------------------
  // البناء الرئيسي
  // ---------------------------------------------------------------------------

  static Future<Uint8List> _build(
    PdfExam exam, {
    required bool answers,
    required PdfTheme theme,
  }) async {
    // Pre-load font raw bytes on main isolate (safe against rootBundle in worker isolates)
    final rawFonts = await PdfFonts.loadRawBytes();
    final numbering = exam.numbering;

    return Isolate.run(() async {
      final fonts = rawFonts.toBundle();
      final doc = pw.Document(
        title: exam.header.examTitle,
        author: exam.header.teacherName,
        theme: pw.ThemeData.withFont(
          base: fonts.font,
          bold: fonts.fontBold,
          fontFallback: fonts.fontFallback,
        ),
      );

      // 1. الترويسة المعتمدة
      final titleText = answers
          ? '${exam.header.examTitle.trim().isEmpty ? 'الامتحان' : exam.header.examTitle.trim()} — ورقة الإجابة'
          : exam.header.examTitle.trim();

      final meta = <({String label, String value})>[
        (label: 'المادة', value: exam.header.subject),
        (label: 'الصف', value: exam.header.grade),
        (label: 'الزمن', value: exam.header.durationMinutes != null ? '${exam.header.durationMinutes} دقيقة' : ''),
        (label: 'إعداد', value: exam.header.teacherName),
        (label: 'الدرجة الكلية', value: '${fmtMarks(exam.totalMarks)} درجة'),
      ];

      final body = <pw.Widget>[
        PdfComponents.examHeader(
          title: titleText,
          metaItems: meta,
          theme: theme,
        ),
        pw.SizedBox(height: theme.space8),
      ];

      if (answers) {
        // 2. محتوى ورقة الإجابة: جدول RTL كامل بصفوف متبادلة
        body.add(_buildAnswerTable(exam, numbering, theme));
      } else {
        // 3. محتوى ورقة أسئلة الامتحان: أقسام وأسئلة غير قابلة للانقسام العشوائي
        for (var si = 0; si < exam.sections.length; si++) {
          final s = exam.sections[si];
          final secMarks = s.questions.fold(0.0, (sum, q) => sum + q.marks);
          final secTitle = '${ordinal(si)}: ${s.title} (${fmtMarks(secMarks)} درجة)';
          final secSubtitle = '(${s.questions.length} أسئلة)';

          if (s.questions.isEmpty) {
            body.add(PdfComponents.sectionHeader(title: secTitle, subtitle: '', theme: theme));
            continue;
          }

          // لضمان عدم بقاء عنوان القسم وحده في نهاية الصفحة:
          // نجمع عنوان القسم مع السؤال الأول في حاوية واحدة لا تنفصل.
          final firstQ = s.questions.first;
          final firstQNum = numbering[firstQ.id] ?? 1;

          body.add(
            pw.Container(
              margin: pw.EdgeInsets.only(bottom: theme.space8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  PdfComponents.sectionHeader(title: secTitle, subtitle: secSubtitle, theme: theme),
                  pw.SizedBox(height: theme.space4),
                  _questionItem(firstQNum, s, firstQ, theme),
                ],
              ),
            ),
          );

          // باقي أسئلة القسم: كل سؤال كعنصر مستقل في MultiPage لا يُقسم داخلياً
          for (var qi = 1; qi < s.questions.length; qi++) {
            final q = s.questions[qi];
            final qNum = numbering[q.id] ?? (qi + 1);
            body.add(
              pw.Container(
                margin: pw.EdgeInsets.only(bottom: theme.space8),
                child: _questionItem(qNum, s, q, theme),
              ),
            );
          }
        }
      }

      doc.addPage(
        pw.MultiPage(
          pageTheme: pw.PageTheme(
            pageFormat: PdfPageFormat.a4,
            margin: pw.EdgeInsets.all(theme.margin),
            textDirection: pw.TextDirection.rtl,
            theme: pw.ThemeData.withFont(
              base: fonts.font,
              bold: fonts.fontBold,
              fontFallback: fonts.fontFallback,
            ),
          ),
          footer: (ctx) => PdfComponents.examFooter(
            context: ctx,
            optionalText: exam.header.footer,
            theme: theme,
          ),
          build: (ctx) => body,
        ),
      );

      return await doc.save();
    });
  }

  // ---------------------------------------------------------------------------
  // تمثيل السؤال (لا يُقسم بين صفحتين)
  // ---------------------------------------------------------------------------

  static pw.Widget _questionItem(int n, ExamSection s, ExamQuestion q, PdfTheme theme) {
    final textWithFig = q.hasFigure && q.figureNote.trim().isNotEmpty
        ? '${q.text.trim()}  [${q.figureNote.trim()}]'
        : q.text.trim();

    // حالة القطعة (Passage): صندوق القطعة أولاً ثم الأسئلة الفرعية
    if (q.passage.trim().isNotEmpty || q.subQuestions.isNotEmpty) {
      return pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          _questionHeaderRow(n, textWithFig.isEmpty ? 'اقرأ القطعة الآتية ثم أجب عن الأسئلة:' : textWithFig, q.marks, theme),
          if (q.passage.trim().isNotEmpty) ...[
            PdfComponents.passageBox(q.passage.trim(), theme: theme),
          ],
          for (var i = 0; i < q.subQuestions.length; i++)
            _subQuestionItem(q.subQuestions[i], i, theme),
        ],
      );
    }

    // سؤال عادي (MCQ أو مقالي أو صواب وخطأ أو مطابقة)
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        _questionHeaderRow(n, textWithFig, q.marks, theme),
        if (q.choices.isNotEmpty) ...[
          pw.SizedBox(height: theme.space4),
          _choicesGrid(q.choices, theme),
        ],
        if (q.left.isNotEmpty || q.right.isNotEmpty) ...[
          pw.SizedBox(height: theme.space4),
          _matchingWidget(q, theme),
        ],
      ],
    );
  }

  /// سطر رأس السؤال: الرقم في دائرة يميناً، النص في المنتصف، والدرجة في صندوق يساراً
  static pw.Widget _questionHeaderRow(int n, String text, double marks, PdfTheme theme) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        PdfComponents.questionNumberCircle(n, theme: theme),
        pw.SizedBox(width: theme.space8),
        pw.Expanded(
          child: PdfBase.text(
            text,
            size: theme.bodySize,
            bold: true,
            color: theme.text,
          ),
        ),
        pw.SizedBox(width: theme.space8),
        PdfComponents.marksBox(marksLabel(marks), theme: theme),
      ],
    );
  }

  /// الاختيارات في عمودين: (أ، ج) يمين و (ب، د) يسار، كل خيار حرف داخل دائرة مرسومة ثم النص
  static pw.Widget _choicesGrid(List<String> choices, PdfTheme theme) {
    final rows = <pw.Widget>[];

    for (var i = 0; i < choices.length; i += 2) {
      final rightLetter = i == 0 ? 'أ' : (i == 2 ? 'ج' : _subLabel(i));
      final leftLetter = i + 1 == 1 ? 'ب' : (i + 1 == 3 ? 'د' : _subLabel(i + 1));

      rows.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 3),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // عمود اليمين (أ أو ج)
              pw.Expanded(
                child: _choiceItem(rightLetter, choices[i], theme),
              ),
              pw.SizedBox(width: theme.space12),
              // عمود اليسار (ب أو د)
              pw.Expanded(
                child: (i + 1 < choices.length)
                    ? _choiceItem(leftLetter, choices[i + 1], theme)
                    : pw.SizedBox(),
              ),
            ],
          ),
        ),
      );
    }

    return pw.Padding(
      padding: pw.EdgeInsets.only(right: 25, top: theme.space4),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: rows),
    );
  }

  /// خيار واحد: حرف في دائرة مرسومة + نص الخيار
  static pw.Widget _choiceItem(String letter, String text, PdfTheme theme) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        PdfComponents.choiceLetterCircle(letter, theme: theme),
        pw.SizedBox(width: theme.space4),
        pw.Expanded(
          child: PdfBase.text(
            text,
            size: theme.bodySize,
            color: theme.text,
          ),
        ),
      ],
    );
  }

  /// سؤال فرعي داخل قطعة
  static pw.Widget _subQuestionItem(SubQuestion sq, int i, PdfTheme theme) {
    final letter = _subLabel(i);
    return pw.Container(
      margin: pw.EdgeInsets.only(top: theme.space4, right: 18),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              PdfComponents.choiceLetterCircle(letter, theme: theme),
              pw.SizedBox(width: theme.space4),
              pw.Expanded(
                child: PdfBase.text(
                  sq.text,
                  size: theme.bodySize,
                  color: theme.text,
                ),
              ),
              if (sq.marks != null && sq.marks! > 0) ...[
                pw.SizedBox(width: theme.space4),
                PdfComponents.marksBox(marksLabel(sq.marks!), theme: theme),
              ],
            ],
          ),
          if (sq.choices.isNotEmpty) _choicesGrid(sq.choices, theme),
        ],
      ),
    );
  }

  /// أسئلة المطابقة / التوصيل
  static pw.Widget _matchingWidget(ExamQuestion q, PdfTheme theme) {
    pw.Widget columnBox(List<String> items, String header) {
      return pw.Container(
        padding: pw.EdgeInsets.all(theme.space8),
        decoration: pw.BoxDecoration(
          color: theme.fillSoft,
          borderRadius: pw.BorderRadius.circular(theme.borderRadius),
          border: pw.Border.all(color: theme.line, width: 0.6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            PdfBase.text(header, size: theme.smallSize, bold: true, color: theme.primary, align: pw.TextAlign.center),
            pw.SizedBox(height: theme.space4),
            for (var i = 0; i < items.length; i++)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    PdfComponents.choiceLetterCircle('${i + 1}', theme: theme),
                    pw.SizedBox(width: theme.space4),
                    pw.Expanded(child: PdfBase.text(items[i], size: theme.bodySize, color: theme.text)),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return pw.Padding(
      padding: pw.EdgeInsets.only(right: 25, top: theme.space4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(child: columnBox(q.right, 'العمود (أ)')),
          pw.SizedBox(width: theme.space12),
          pw.Expanded(child: columnBox(q.left, 'العمود (ب)')),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // جدول ورقة الإجابة (رقم، إجابة، مصدر)
  // ---------------------------------------------------------------------------

  static pw.Widget _buildAnswerTable(PdfExam exam, Map<String, int> numbering, PdfTheme theme) {
    final rows = <List<pw.Widget>>[];

    for (final s in exam.sections) {
      for (final q in s.questions) {
        final qNum = numbering[q.id] ?? 0;

        if (q.subQuestions.isNotEmpty) {
          for (var i = 0; i < q.subQuestions.length; i++) {
            final sq = q.subQuestions[i];
            final ansText = (sq.answer ?? sq.pdfAnswer ?? '—').trim();
            final source = sq.answerSource ?? q.answerSource;

            rows.add([
              // الرقم
              PdfBase.text('$qNum (${_subLabel(i)})', size: theme.bodySize, bold: true, color: theme.primary, align: pw.TextAlign.center),
              // الإجابة
              pw.Align(
                alignment: pw.Alignment.centerRight,
                child: PdfBase.text(ansText.isEmpty ? '—' : ansText, size: theme.bodySize, color: theme.text),
              ),
              // المصدر
              PdfComponents.answerSourceBadge(source, theme: theme),
            ]);
          }
        } else {
          final ans = (q.answer ?? q.pdfAnswer ?? '—').trim();
          final explanation = (q.shortExplanation ?? '').trim();
          final fullText = explanation.isNotEmpty ? '$ans\n[سبب: $explanation]' : ans;

          rows.add([
            // الرقم
            PdfBase.text('$qNum', size: theme.bodySize, bold: true, color: theme.primary, align: pw.TextAlign.center),
            // الإجابة
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: PdfBase.text(fullText.isEmpty ? '—' : fullText, size: theme.bodySize, color: theme.text),
            ),
            // المصدر
            PdfComponents.answerSourceBadge(q.answerSource, theme: theme),
          ]);
        }
      }
    }

    if (rows.isEmpty) {
      return pw.Center(
        child: PdfBase.text('لا توجد إجابات بعد.', size: theme.bodySize, color: theme.muted),
      );
    }

    return PdfComponents.rtlTable(
      headers: ['الرقم', 'الإجابة النموذجية', 'مصدر الإجابة'],
      columnWidths: {
        0: const pw.FixedColumnWidth(48),
        1: const pw.FlexColumnWidth(3),
        2: const pw.FixedColumnWidth(110),
      },
      rows: rows,
      theme: theme,
    );
  }
}
