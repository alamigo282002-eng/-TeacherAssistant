import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/payment_model.dart';
import '../../features/finance/finance_provider.dart';
import '../constants/app_constants.dart';
import '../pdf/fonts/pdf_fonts.dart';
import '../pdf/generation/pdf_components.dart';
import '../pdf/generation/pdf_theme.dart';
import '../utils/date_helper.dart';
import '../utils/finance_calculator.dart';
import '../utils/pdf_text_sanitizer.dart';

/// خدمة تصدير التقارير المالية وسجلات المجموعات بصيغة PDF
/// موحدة بتصميم PdfTheme ومكونات PdfComponents.
class FinancePdfService {
  /// تصدير التقرير المالي ومتابعة الاشتراكات بتصميم موحد (خارج خيط الواجهة)
  Future<File> exportFinanceReport({
    required int month,
    required int year,
    required List<dynamic> summaries,
    required double totalExpected,
    required double totalCollected,
    required double totalRemaining,
    PdfTheme theme = PdfTheme.standard,
  }) async {
    try {
      // Pre-load font raw bytes and extract plain row data on the main isolate.
      final rawFonts = await PdfFonts.loadRawBytes();

      final monthName = AppDateUtils.arabicMonth(month);
      final rate = totalExpected > 0 ? (totalCollected / totalExpected * 100).round() : 0;
      final now = DateTime.now();
      final dateStr = '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';

      // 1. بناء صفوف الطلاب على شكل نصوص بدائية قابلة للنقل عبر Isolate
      final rows = <List<String>>[];
      int index = 1;
      double calcTotalDue = 0;
      double calcTotalPaid = 0;
      double calcTotalRemaining = 0;

      for (final s in summaries) {
        final groupName = s.groupName as String;
        final basePrice = s.basePrice as double;
        final isGroupPerSession = s.paymentMode == 'per_session';
        final studentStatuses = s.studentStatuses as List<dynamic>;

        for (final status in studentStatuses) {
          final student = status.student as StudentModel;
          final isStudentPerSession = isGroupPerSession || student.paymentMode == 'per_session';
          final int sessionCount = status is StudentPaymentStatus ? status.attendedSessionsCount : 0;
          final paymentMode = isStudentPerSession
              ? (sessionCount > 0 ? 'بالحصة ($sessionCount)' : 'بالحصة')
              : 'شهري';

          final double due;
          final double remaining;
          final double paid = (status.amountPaid as num).toDouble();

          if (status is StudentPaymentStatus) {
            due = status.effectiveDue(basePrice);
            remaining = status.remaining(basePrice);
          } else {
            final customDue = (status as dynamic).customDue as double?;
            if (student.isExempt) {
              due = 0.0;
            } else if (customDue != null) {
              due = customDue;
            } else {
              due = student.calculateDueAmount(basePrice);
            }
            remaining = (due - paid).clamp(0.0, double.infinity);
          }

          calcTotalDue += due;
          calcTotalPaid += paid;
          calcTotalRemaining += remaining;

          String pType = 'لم يدفع';
          if (student.isExempt) {
            pType = 'معفى';
          } else {
            try {
              if (status.paymentType is PaymentType) {
                pType = (status.paymentType as PaymentType).label;
              } else if (status.paymentType != null) {
                pType = status.paymentType.label.toString();
              }
            } catch (_) {
              pType = status.paymentType?.toString() ?? 'لم يدفع';
            }
          }

          String discountInfo = '-';
          if (student.isExempt) {
            discountInfo = 'إعفاء كامل';
          } else if (student.hasDiscount) {
            discountInfo = PdfTextSanitizer.clean(student.discountDescription);
          }

          rows.add([
            index.toString(),
            PdfTextSanitizer.clean(groupName),
            PdfTextSanitizer.clean(student.name),
            paymentMode,
            basePrice.toInt().toString(),
            discountInfo,
            due.toInt().toString(),
            paid.toInt().toString(),
            remaining.toInt().toString(),
            PdfTextSanitizer.clean(pType),
          ]);
          index++;
        }
      }

      calcTotalDue = FinanceCalculator.round(calcTotalDue);
      calcTotalPaid = FinanceCalculator.round(calcTotalPaid);
      calcTotalRemaining = FinanceCalculator.round(calcTotalRemaining);

      final totalRow = [
        'الإجمالي',
        '',
        '—',
        '',
        '',
        '',
        calcTotalDue.toInt().toString(),
        calcTotalPaid.toInt().toString(),
        calcTotalRemaining.toInt().toString(),
        '',
      ];

      final fileBytes = await Isolate.run(() async {
        final fonts = rawFonts.toBundle();
        final pdf = pw.Document(
          theme: pw.ThemeData.withFont(
            base: fonts.font,
            bold: fonts.fontBold,
            fontFallback: fonts.fontFallback,
          ),
        );

        final cards = [
          (label: 'إجمالي المتوقع', value: '${totalExpected.toInt()} ج.م', valueColor: theme.text, subtext: null),
          (label: 'المحصّل الفعلي', value: '${totalCollected.toInt()} ج.م', valueColor: theme.success, subtext: null),
          (label: 'المتبقي والمتأخرات', value: '${totalRemaining.toInt()} ج.م', valueColor: theme.danger, subtext: null),
          (label: 'نسبة التحصيل', value: '$rate٪', valueColor: theme.primary, subtext: null),
        ];

        final metaItems = [
          (label: 'الشهر والسنة', value: '$monthName $year'),
          (label: 'تاريخ التصدير', value: dateStr),
          (label: 'عدد الطلاب', value: '${rows.length} طالب'),
        ];

        pdf.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4.landscape,
            textDirection: pw.TextDirection.rtl,
            margin: pw.EdgeInsets.all(theme.margin),
            header: (context) => PdfComponents.reportHeader(
              title: 'التقرير المالي ومتابعة الاشتراكات',
              subtitle: '$monthName $year',
              metaItems: metaItems,
              theme: theme,
            ),
            footer: (context) => PdfComponents.reportFooter(
              context: context,
              optionalText: 'التقرير المالي ومتابعة الاشتراكات — $monthName $year',
              theme: theme,
            ),
            build: (context) => [
              PdfComponents.summaryCards(cards: cards, theme: theme),
              PdfComponents.reportTable(
                headers: ['م', 'المجموعة', 'اسم الطالب', 'النظام', 'الأصلي', 'الخصم', 'المستحق', 'المدفوع', 'المتبقي', 'الحالة'],
                data: rows,
                totalRow: totalRow,
                columnWidths: {
                  0: const pw.FixedColumnWidth(26),
                  1: const pw.FlexColumnWidth(2.2),
                  2: const pw.FlexColumnWidth(3.0),
                  3: const pw.FixedColumnWidth(46),
                  4: const pw.FixedColumnWidth(44),
                  5: const pw.FlexColumnWidth(1.8),
                  6: const pw.FixedColumnWidth(48),
                  7: const pw.FixedColumnWidth(48),
                  8: const pw.FixedColumnWidth(48),
                  9: const pw.FixedColumnWidth(54),
                },
                cellAlignments: {
                  0: pw.Alignment.center,
                  1: pw.Alignment.centerRight,
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.center,
                  4: pw.Alignment.center,
                  5: pw.Alignment.center,
                  6: pw.Alignment.center,
                  7: pw.Alignment.center,
                  8: pw.Alignment.center,
                  9: pw.Alignment.center,
                },
                theme: theme,
              ),
            ],
          ),
        );

        return await pdf.save();
      });

      final tempDir = await _getTempDirectory();
      final dateSuffix = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final file = File('${tempDir.path}/Finance_Report_${month}_${year}_$dateSuffix.pdf');
      await file.writeAsBytes(fileBytes);

      return file;
    } catch (e) {
      debugPrint('PDF Finance Export Error: $e');
      rethrow;
    }
  }

  /// تصدير سجلات المجموعة الشاملة كـ PDF بتصميم موحد (خارج خيط الواجهة)
  Future<File> exportGroupToPdf({
    required GroupModel group,
    required List<StudentModel> students,
    required List<AttendanceModel> attendanceRecords,
    required List<ExamModel> exams,
    required List<ExamResultModel> examResults,
    required List<PaymentModel> payments,
    PdfTheme theme = PdfTheme.standard,
  }) async {
    try {
      final rawFonts = await PdfFonts.loadRawBytes();
      final now = DateTime.now();

      final fileBytes = await Isolate.run(() async {
        final fonts = rawFonts.toBundle();
        final pdf = pw.Document(
          theme: pw.ThemeData.withFont(
            base: fonts.font,
            bold: fonts.fontBold,
            fontFallback: fonts.fontFallback,
          ),
        );

        final studentMap = {for (final s in students) s.id: s};
        final dateStr = '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';
        final totalPaymentsSum = payments.fold(0.0, (sum, p) => sum + p.amount);

        final cards = [
          (label: 'إجمالي الطلاب', value: '${students.length}', valueColor: theme.primary, subtext: null),
          (label: 'سجلات الحضور', value: '${attendanceRecords.length}', valueColor: theme.success, subtext: null),
          (label: 'الامتحانات', value: '${exams.length}', valueColor: theme.warning, subtext: null),
          (label: 'إجمالي المدفوعات', value: '${totalPaymentsSum.toInt()} ج.م', valueColor: theme.primary, subtext: null),
        ];

        final metaItems = [
          (label: 'المجموعة', value: group.name),
          (label: 'المادة', value: group.subject ?? 'عام'),
          (label: 'النوع', value: group.type.label),
          (label: 'تاريخ التقرير', value: dateStr),
        ];

        pdf.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4.landscape,
            textDirection: pw.TextDirection.rtl,
            margin: pw.EdgeInsets.all(theme.margin),
            header: (context) => PdfComponents.reportHeader(
              title: 'تقرير مجموعة: ${group.name}',
              subtitle: group.type.label,
              metaItems: metaItems,
              theme: theme,
            ),
            footer: (context) => PdfComponents.reportFooter(
              context: context,
              optionalText: 'تقرير مجموعة: ${group.name}',
              theme: theme,
            ),
            build: (context) => [
              PdfComponents.summaryCards(cards: cards, theme: theme),

              // 1. جدول بيانات الطلاب
              PdfComponents.sectionHeader(title: 'أولاً: بيانات الطلاب', subtitle: '(${students.length} طالب)', theme: theme),
              PdfComponents.reportTable(
                headers: ['م', 'الاسم', 'الهاتف', 'ولي الأمر', 'النقاط', 'الحالة', 'الخصم / الإعفاء', 'النظام'],
                data: students.asMap().entries.map((e) {
                  final s = e.value;
                  String discountInfo = '-';
                  if (s.isExempt) {
                    discountInfo = 'إعفاء كامل';
                  } else if (s.hasDiscount) {
                    discountInfo = PdfTextSanitizer.clean(s.discountDescription);
                  }
                  return [
                    (e.key + 1).toString(),
                    PdfTextSanitizer.clean(s.name),
                    s.phone.isNotEmpty ? s.phone : '-',
                    s.parentPhone.isNotEmpty ? s.parentPhone : '-',
                    s.points.toString(),
                    PdfTextSanitizer.clean(s.status.label),
                    discountInfo,
                    s.paymentMode == 'per_session' ? 'بالحصة' : 'شهري',
                  ];
                }).toList(),
                columnWidths: {
                  0: const pw.FixedColumnWidth(26),
                  1: const pw.FlexColumnWidth(3.0),
                  2: const pw.FlexColumnWidth(2.0),
                  3: const pw.FlexColumnWidth(2.0),
                  4: const pw.FixedColumnWidth(40),
                  5: const pw.FixedColumnWidth(55),
                  6: const pw.FlexColumnWidth(2.0),
                  7: const pw.FixedColumnWidth(50),
                },
                cellAlignments: {
                  0: pw.Alignment.center,
                  1: pw.Alignment.centerRight,
                  2: pw.Alignment.center,
                  3: pw.Alignment.center,
                  4: pw.Alignment.center,
                  5: pw.Alignment.center,
                  6: pw.Alignment.center,
                  7: pw.Alignment.center,
                },
                theme: theme,
              ),
              pw.SizedBox(height: theme.space12),

              // 2. جدول سجل الحضور
              if (attendanceRecords.isNotEmpty) ...[
                PdfComponents.sectionHeader(title: 'ثانياً: سجل الحضور والغياب', subtitle: '(${attendanceRecords.length} سجل)', theme: theme),
                PdfComponents.reportTable(
                  headers: ['التاريخ', 'اسم الطالب', 'الحالة', 'الواجب', 'التسميع', 'ملاحظات'],
                  data: attendanceRecords.map((a) {
                    final student = studentMap[a.studentId];
                    return [
                      a.date.toIso8601String().split('T').first,
                      PdfTextSanitizer.clean(student?.name ?? 'غير معروف'),
                      PdfTextSanitizer.clean(a.status.label),
                      a.homeworkDone ? 'نعم' : 'لا',
                      (a.recitationPoints ?? 0.0).toString(),
                      PdfTextSanitizer.clean(a.note),
                    ];
                  }).toList(),
                  cellAlignments: {
                    0: pw.Alignment.center,
                    1: pw.Alignment.centerRight,
                    2: pw.Alignment.center,
                    3: pw.Alignment.center,
                    4: pw.Alignment.center,
                    5: pw.Alignment.centerRight,
                  },
                  theme: theme,
                ),
                pw.SizedBox(height: theme.space12),
              ],

              // 3. جدول نتائج الامتحانات
              if (examResults.isNotEmpty) ...[
                PdfComponents.sectionHeader(title: 'ثالثاً: نتائج الامتحانات', subtitle: '(${examResults.length} نتيجة)', theme: theme),
                PdfComponents.reportTable(
                  headers: ['الامتحان', 'التاريخ', 'العظمى', 'الطالب', 'الدرجة', 'النسبة'],
                  data: examResults.map((r) {
                    ExamModel? exam;
                    for (final e in exams) {
                      if (e.id == r.examId) {
                        exam = e;
                        break;
                      }
                    }
                    final student = studentMap[r.studentId];
                    final marks = r.marks;
                    final totalMarks = exam?.totalMarks ?? 0;
                    final percentage = (marks != null && totalMarks > 0)
                        ? '${((marks / totalMarks) * 100).toStringAsFixed(1)}%'
                        : '-';
                    return [
                      PdfTextSanitizer.clean(exam?.name ?? 'امتحان محذوف'),
                      exam != null ? exam.date.toIso8601String().split('T').first : '-',
                      totalMarks > 0 ? totalMarks.toString() : '-',
                      PdfTextSanitizer.clean(student?.name ?? 'غير معروف'),
                      marks?.toString() ?? 'لم يرصد',
                      percentage,
                    ];
                  }).toList(),
                  cellAlignments: {
                    0: pw.Alignment.centerRight,
                    1: pw.Alignment.center,
                    2: pw.Alignment.center,
                    3: pw.Alignment.centerRight,
                    4: pw.Alignment.center,
                    5: pw.Alignment.center,
                  },
                  theme: theme,
                ),
                pw.SizedBox(height: theme.space12),
              ],

              // 4. جدول سجل المدفوعات
              if (payments.isNotEmpty) ...[
                PdfComponents.sectionHeader(title: 'رابعاً: سجل المدفوعات المالية', subtitle: '(${payments.length} مدفوعات)', theme: theme),
                PdfComponents.reportTable(
                  headers: ['التاريخ', 'الطالب', 'الشهر', 'السنة', 'المدفوع', 'المطلوب', 'الحالة'],
                  data: payments.map((p) {
                    final student = studentMap[p.studentId];
                    return [
                      p.date.toIso8601String().split('T').first,
                      PdfTextSanitizer.clean(student?.name ?? 'غير معروف'),
                      p.month.toString(),
                      p.year.toString(),
                      p.amount.toInt().toString(),
                      p.totalDue.toInt().toString(),
                      PdfTextSanitizer.clean(p.type.label),
                    ];
                  }).toList(),
                  totalRow: [
                    'الإجمالي',
                    '—',
                    '',
                    '',
                    totalPaymentsSum.toInt().toString(),
                    '',
                    '',
                  ],
                  cellAlignments: {
                    0: pw.Alignment.center,
                    1: pw.Alignment.centerRight,
                    2: pw.Alignment.center,
                    3: pw.Alignment.center,
                    4: pw.Alignment.center,
                    5: pw.Alignment.center,
                    6: pw.Alignment.center,
                  },
                  theme: theme,
                ),
              ],
            ],
          ),
        );

        return await pdf.save();
      });

      final tempDir = await _getTempDirectory();
      final safeGroupName = group.name.replaceAll(RegExp(r'[^a-zA-Z0-9\u0600-\u06FF]'), '_');
      final dateSuffix = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final file = File('${tempDir.path}/${safeGroupName}_$dateSuffix.pdf');
      await file.writeAsBytes(fileBytes);

      return file;
    } catch (e) {
      debugPrint('PDF Group Export Error: $e');
      rethrow;
    }
  }

  Future<Directory> _getTempDirectory() async {
    try {
      return await getTemporaryDirectory();
    } catch (_) {
      try {
        return await getApplicationDocumentsDirectory();
      } catch (_) {
        return Directory.systemTemp;
      }
    }
  }
}
