import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../core/constants/app_constants.dart';
import '../../data/models/group_model.dart';
import '../../data/models/note_model.dart';
import '../../data/models/student_model.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/payment_model.dart';
import '../../features/certificates/certificate_model.dart';
import '../pdf/fonts/pdf_fonts.dart';
import '../pdf/generation/pdf_base.dart';
import '../pdf/generation/pdf_components.dart';
import '../pdf/generation/pdf_theme.dart';
import 'date_helper.dart';
import 'finance_calculator.dart';
import 'pdf_text_sanitizer.dart';

class PdfGenerator {
  /// نسخة عامة من محمّل الخطوط العربية (تُستخدم في ورقة امتحان PDF).
  static Future<({pw.Font font, pw.Font fontBold})> loadArabicFonts() => _loadArabicFonts();

  static Future<({pw.Font font, pw.Font fontBold})> _loadArabicFonts() async {
    final bundle = await PdfFonts.load();
    return (font: bundle.font, fontBold: bundle.fontBold);
  }

  /// Generate a Premium Multi-Page Comprehensive PDF Report for a Student
  static Future<File> generateStudentReport(
    StudentModel student,
    List<AttendanceModel> attendance,
    List<Map<String, dynamic>> exams,
    List<NoteModel> notes, {
    List<PaymentModel> payments = const [],
    GroupModel? group,
    PdfTheme theme = PdfTheme.standard,
  }) async {
    final rawFonts = await PdfFonts.loadRawBytes();
    final plainExams = exams.map((e) => Map<String, dynamic>.from(e)).toList();

    final bytes = await Isolate.run(() async {
      final bundle = rawFonts.toBundle();
      final font = bundle.font;
      final fontBold = bundle.fontBold;
      final pdf = pw.Document(
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: bundle.fontFallback,
        ),
      );

    // Attendance stats
    final presentCount = attendance.where((a) => a.status == AttendanceStatus.present).length;
    final absentCount = attendance.where((a) => a.status == AttendanceStatus.absent).length;
    final totalSessions = attendance.length;
    final attRate = totalSessions > 0 ? ((presentCount / totalSessions) * 100).round() : 100;

    // Homework & Recitation stats
    final hwDoneCount = attendance.where((a) => a.homeworkDone || a.homeworkStatus == 'done').length;
    final recDoneCount = attendance.where((a) => a.recitationRating != 'none' && a.recitationRating.isNotEmpty).length;

    // Financial stats
    final isPerSession =
        (group?.isPerSession ?? false) || student.paymentMode == 'per_session';
    final attendedForBilling = attendance
        .where((a) =>
            a.status != AttendanceStatus.absent &&
            a.status != AttendanceStatus.excused &&
            a.status != AttendanceStatus.cancelled)
        .length;
    final double basePrice;
    final double dueAmount;
    if (isPerSession) {
      final sessionRate = group?.effectiveSessionRate ?? 0.0;
      if (attendedForBilling > 0 && sessionRate > 0) {
        basePrice = attendedForBilling * sessionRate;
        dueAmount = student.isExempt ? 0.0 : student.calculateDueAmount(basePrice);
      } else {
        double recordedDue = 0.0;
        for (final p in payments) {
          recordedDue += p.totalDue;
        }
        basePrice = group?.sessionPrice ?? 0.0;
        dueAmount = student.isExempt ? 0.0 : recordedDue;
      }
    } else {
      basePrice = group?.monthlyPrice ?? 0.0;
      dueAmount = student.calculateDueAmount(basePrice);
    }
    double totalPaid = 0;
    for (final p in payments) {
      totalPaid += p.amount;
    }
    final double totalRemaining = student.isExempt ? 0.0 : (dueAmount > totalPaid ? dueAmount - totalPaid : 0.0);

    // Calc exam average
    double totalMarksObtained = 0;
    double totalMarksPossible = 0;
    for (final e in plainExams) {
      final num? m = e['marks'] as num?;
      final num? t = (e['total_marks'] as num?) ?? (e['total'] as num?);
      if (m != null) {
        totalMarksObtained += m.toDouble();
        totalMarksPossible += (t?.toDouble() ?? 100.0);
      }
    }
    final examAvgPercent = totalMarksPossible > 0 ? ((totalMarksObtained / totalMarksPossible) * 100).toStringAsFixed(1) : '-';

    // Sorted attendance records by date (most recent first)
    final sortedAttendance = List<AttendanceModel>.from(attendance)..sort((a, b) => b.date.compareTo(a.date));

    final now = DateTime.now();
    final dateStr = '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';

    final metaItems = [
      (label: 'الطالب', value: student.name),
      (label: 'المجموعة', value: group?.name ?? '-'),
      (label: 'المادة', value: group?.subject ?? '-'),
      (label: 'تاريخ التقرير', value: dateStr),
    ];

    final summaryCards = [
      (
        label: 'نسبة الحضور',
        value: '$attRate%',
        valueColor: attRate >= 80 ? theme.success : (attRate >= 60 ? theme.warning : theme.danger),
        subtext: 'حضور: $presentCount | غياب: $absentCount',
      ),
      (
        label: 'الاشتراك والمصروفات',
        value: student.isExempt ? 'معفى' : (totalRemaining == 0 ? 'مسدد بالكامل' : '${totalRemaining.toInt()} ج متبقي'),
        valueColor: totalRemaining == 0 ? theme.success : theme.warning,
        subtext: student.isExempt ? 'إعفاء كامل' : 'الاشتراك: ${dueAmount.toInt()} ج',
      ),
      (
        label: 'الواجبات والتسميع',
        value: '$hwDoneCount / $totalSessions',
        valueColor: theme.primary,
        subtext: 'تسميع مسجل: $recDoneCount حصة',
      ),
      (
        label: 'متوسط الاختبارات',
        value: examAvgPercent != '-' ? '$examAvgPercent%' : '-',
        valueColor: theme.primary,
        subtext: 'عدد الاختبارات: ${exams.length}',
      ),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: pw.EdgeInsets.all(theme.margin),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: [font, fontBold],
        ),
        header: (context) => PdfComponents.reportHeader(
          title: 'تقرير المتابعة الشامل للطالب: ${PdfTextSanitizer.clean(student.name)}',
          subtitle: 'المجموعة: ${PdfTextSanitizer.clean(group?.name ?? "-")} · المادة: ${PdfTextSanitizer.clean(group?.subject ?? "-")}',
          metaItems: metaItems,
          theme: theme,
        ),
        footer: (context) => PdfComponents.reportFooter(
          context: context,
          optionalText: 'تقرير متابعة: ${PdfTextSanitizer.clean(student.name)}',
          theme: theme,
        ),
        build: (context) => [
          // بطاقات الملخص الـ 4
          PdfComponents.summaryCards(cards: summaryCards, theme: theme),

          // شريط الخصم أو الإعفاء إن وجد
          if (student.hasDiscount || student.isExempt) ...[
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              margin: pw.EdgeInsets.only(bottom: theme.space8),
              decoration: pw.BoxDecoration(
                color: theme.fillSoft,
                borderRadius: pw.BorderRadius.circular(theme.borderRadius),
                border: pw.Border.all(color: student.isExempt ? theme.success : theme.warning, width: 0.8),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  PdfBase.text(
                    student.isExempt
                        ? 'حالة الطالب: معفى من المصروفات بالكامل ${student.discountReason.isNotEmpty ? "(${PdfTextSanitizer.clean(student.discountReason)})" : ""}'
                        : 'حالة الخصم: ${PdfTextSanitizer.clean(student.discountDescription)}',
                    size: 9.5,
                    bold: true,
                    color: student.isExempt ? theme.success : theme.warning,
                  ),
                  PdfBase.text(
                    'السعر الأصلي: ${basePrice.toInt()} ج  |  المطلوب الصافي: ${dueAmount.toInt()} ج',
                    size: 9,
                    color: theme.muted,
                  ),
                ],
              ),
            ),
          ],

          // 1. جدول الحضور بالأيام
          PdfComponents.sectionHeader(title: 'أولاً: جدول متابعة الحضور والحصص', subtitle: '($totalSessions حصة مسجلة)', theme: theme),
          if (sortedAttendance.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              margin: pw.EdgeInsets.only(bottom: theme.space12),
              decoration: pw.BoxDecoration(
                color: theme.fillSoft,
                borderRadius: pw.BorderRadius.circular(theme.borderRadius),
                border: pw.Border.all(color: theme.line, width: 0.6),
              ),
              child: pw.Center(child: PdfBase.text('لا توجد سجلات حضور يومية مسجلة بعد', size: 9.5, color: theme.muted)),
            )
          else ...[
            PdfComponents.reportTable(
              headers: ['#', 'التاريخ واليوم', 'الحضور', 'الواجب', 'التسميع', 'التفاعل', 'ملاحظات الحصة'],
              data: sortedAttendance.asMap().entries.map((e) {
                final idx = e.key + 1;
                final a = e.value;
                final dateStr =
                    '${DateFormat('yyyy/MM/dd').format(a.date)} (${AppDateUtils.arabicDayName(a.date)})';
                String attStr = 'حاضر';
                if (a.status == AttendanceStatus.absent) attStr = 'غائب';
                if (a.status == AttendanceStatus.excused) attStr = 'مستأذن';
                if (a.status == AttendanceStatus.cancelled) attStr = 'ملغاة';
                String hwStr = '-';
                if (a.homeworkStatus == 'done' || a.homeworkDone) {
                  hwStr = 'كامل';
                } else if (a.homeworkStatus == 'partial') {
                  hwStr = 'ناقص';
                } else if (a.homeworkStatus == 'notDone') {
                  hwStr = 'لم يُسلَم';
                }
                String recStr = a.recitationRating != 'none' && a.recitationRating.isNotEmpty ? PdfTextSanitizer.clean(a.recitationRating) : '-';
                String partStr = a.participation != 'none' && a.participation.isNotEmpty ? PdfTextSanitizer.clean(a.participation) : '-';
                String noteStr = a.note.isNotEmpty ? PdfTextSanitizer.clean(a.note) : '-';
                return [idx.toString(), dateStr, attStr, hwStr, recStr, partStr, noteStr];
              }).toList(),
              columnWidths: {
                0: const pw.FixedColumnWidth(24),
                1: const pw.FlexColumnWidth(2.8),
                2: const pw.FixedColumnWidth(44),
                3: const pw.FixedColumnWidth(44),
                4: const pw.FixedColumnWidth(48),
                5: const pw.FixedColumnWidth(48),
                6: const pw.FlexColumnWidth(3.0),
              },
              theme: theme,
            ),
            pw.SizedBox(height: theme.space12),
          ],

          // 2. جدول نتائج الاختبارات
          if (exams.isNotEmpty) ...[
            PdfComponents.sectionHeader(title: 'ثانياً: سجل نتائج الاختبارات والتقييمات', subtitle: '(${exams.length} اختبار)', theme: theme),
            PdfComponents.reportTable(
              headers: ['#', 'اسم الاختبار', 'الدرجة المحصلة', 'الدرجة النهائية', 'النسبة المئوية', 'التقدير'],
              data: exams.asMap().entries.map((item) {
                final idx = item.key + 1;
                final e = item.value;
                final examName = PdfTextSanitizer.clean(e['name']?.toString() ?? 'اختبار');
                final num? rawMarks = e['marks'] as num?;
                final num? rawTotal = (e['total_marks'] as num?) ?? (e['total'] as num?);
                final total = rawTotal?.toDouble() ?? 100.0;
                String marksStr = '-';
                String totalStr = total.toInt().toString();
                String percentStr = '-';
                String gradeStr = '-';
                if (rawMarks != null) {
                  final marks = rawMarks.toDouble();
                  marksStr = marks.toInt().toString();
                  if (total > 0) {
                    final p = (marks / total) * 100;
                    percentStr = '${p.toStringAsFixed(1)}%';
                    if (p >= 90) {
                      gradeStr = 'ممتاز';
                    } else if (p >= 80) {
                      gradeStr = 'جيد جداً';
                    } else if (p >= 65) {
                      gradeStr = 'جيد';
                    } else if (p >= 50) {
                      gradeStr = 'مقبول';
                    } else {
                      gradeStr = 'يحتاج لمتابعة';
                    }
                  }
                }
                return [idx.toString(), examName, marksStr, totalStr, percentStr, gradeStr];
              }).toList(),
              theme: theme,
            ),
            pw.SizedBox(height: theme.space12),
          ],

          // 3. جدول المدفوعات والاشتراكات
          if (payments.isNotEmpty) ...[
            PdfComponents.sectionHeader(title: 'ثالثاً: سجل المدفوعات والاشتراكات', subtitle: '(${payments.length} مدفوعات)', theme: theme),
            PdfComponents.reportTable(
              headers: ['#', 'الشهر / السنة', 'المبلغ المدفوع', 'المبلغ المطلوب', 'حالة السداد', 'تاريخ السداد'],
              data: payments.asMap().entries.map((item) {
                final idx = item.key + 1;
                final p = item.value;
                final dateStr = DateFormat('yyyy/MM/dd').format(p.date);
                return [
                  idx.toString(),
                  '${p.month} / ${p.year}',
                  '${p.amount.toInt()} ج',
                  '${p.totalDue.toInt()} ج',
                  PdfTextSanitizer.clean(p.type.label),
                  dateStr,
                ];
              }).toList(),
              totalRow: [
                'الإجمالي',
                '—',
                '${totalPaid.toInt()} ج',
                '—',
                '',
                '',
              ],
              theme: theme,
            ),
            pw.SizedBox(height: theme.space12),
          ],

          // 4. الملاحظات والتوجيهات السلوكية
          if (notes.isNotEmpty) ...[
            PdfComponents.sectionHeader(title: 'رابعاً: الملاحظات والتوجيهات السلوكية', subtitle: '(${notes.length} ملاحظة)', theme: theme),
            pw.Container(
              padding: pw.EdgeInsets.all(theme.space8),
              margin: pw.EdgeInsets.only(bottom: theme.space12),
              decoration: pw.BoxDecoration(
                color: theme.fillSoft,
                borderRadius: pw.BorderRadius.circular(theme.borderRadius),
                border: pw.Border.all(color: theme.line, width: 0.6),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: notes.map((n) => pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          PdfBase.text('• ', size: 10, bold: true, color: theme.primary),
                          pw.Expanded(child: PdfBase.text(PdfTextSanitizer.clean(n.content), size: 9, color: theme.text)),
                        ],
                      ),
                    )).toList(),
              ),
            ),
          ],

          // 5. التوقيعات والاعتماد
          pw.SizedBox(height: theme.space8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  PdfBase.text('توقيع ولي الأمر', size: 9.5, bold: true, color: theme.muted),
                  pw.SizedBox(height: 18),
                  pw.Container(width: 120, height: 0.8, color: theme.line),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  PdfBase.text('توقيع وختم المعلم', size: 9.5, bold: true, color: theme.muted),
                  pw.SizedBox(height: 18),
                  pw.Container(width: 120, height: 0.8, color: theme.line),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return await pdf.save();
    });

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/student_report_${student.id}.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }

  /// Generate a Comprehensive Executive Group Report (Attendance, Exams, Homework, & Finances)
  static Future<File> generateGroupReport(
    GroupModel group,
    List<StudentModel> students, {
    List<AttendanceModel> attendanceRecords = const [],
    List<ExamModel> exams = const [],
    List<ExamResultModel> examResults = const [],
    List<PaymentModel> payments = const [],
    PdfTheme theme = PdfTheme.standard,
  }) => generateComprehensiveGroupReport(
    group: group,
    students: students,
    attendanceRecords: attendanceRecords,
    exams: exams,
    examResults: examResults,
    payments: payments,
    theme: theme,
  );

  /// Generate a Comprehensive Multi-Page PDF report for a group
  static Future<File> generateComprehensiveGroupReport({
    required GroupModel group,
    required List<StudentModel> students,
    required List<AttendanceModel> attendanceRecords,
    required List<ExamModel> exams,
    required List<ExamResultModel> examResults,
    required List<PaymentModel> payments,
    PdfTheme theme = PdfTheme.standard,
  }) async {
    final rawFonts = await PdfFonts.loadRawBytes();

    final bytes = await Isolate.run(() async {
      final bundle = rawFonts.toBundle();
      final font = bundle.font;
      final fontBold = bundle.fontBold;
      final pdf = pw.Document(
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: bundle.fontFallback,
        ),
      );

    // Group-level calculations
    final totalStudents = students.length;
    final totalAttendanceRecords = attendanceRecords.length;
    final presentCount = attendanceRecords.where((a) => a.status == AttendanceStatus.present).length;
    final absentCount = attendanceRecords.where((a) => a.status == AttendanceStatus.absent).length;
    final overallAttRate = totalAttendanceRecords > 0 ? ((presentCount / totalAttendanceRecords) * 100).round() : 100;

    // Financial calculations
    double calcStudentExpectedDue(StudentModel s) {
      if (s.isExempt) return 0.0;
      if (group.isPerSession || s.paymentMode == 'per_session') {
        final attendedCount = attendanceRecords
            .where((a) =>
                a.studentId == s.id &&
                a.status != AttendanceStatus.absent &&
                a.status != AttendanceStatus.excused &&
                a.status != AttendanceStatus.cancelled)
            .length;
        if (attendedCount > 0 && group.effectiveSessionRate > 0) {
          return s.calculateDueAmount(attendedCount * group.effectiveSessionRate);
        }
        double recordedDue = 0.0;
        for (final p in payments.where((p) => p.studentId == s.id)) {
          recordedDue += p.totalDue;
        }
        return recordedDue;
      }
      return s.calculateDueAmount(group.monthlyPrice);
    }

    double totalExpected = 0;
    for (final s in students) {
      totalExpected += calcStudentExpectedDue(s);
    }
    double totalCollected = 0;
    for (final p in payments) {
      totalCollected += p.amount;
    }
    final double totalRemaining = totalExpected > totalCollected ? totalExpected - totalCollected : 0.0;
    final collectionRate = (FinanceCalculator.calculateCollectionRate(totalExpected, totalCollected) * 100).round();

    final now = DateTime.now();
    final dateStr = '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';

    final metaItems = [
      (label: 'المجموعة', value: PdfTextSanitizer.clean(group.name)),
      (label: 'المادة', value: PdfTextSanitizer.clean(group.subject ?? '-')),
      (label: 'النوع', value: PdfTextSanitizer.clean(group.type.label)),
      (label: 'تاريخ التقرير', value: dateStr),
    ];

    final summaryCards = [
      (
        label: 'متوسط الحضور العام',
        value: '$overallAttRate%',
        valueColor: overallAttRate >= 80 ? theme.success : (overallAttRate >= 60 ? theme.warning : theme.danger),
        subtext: 'حاضر: $presentCount | غياب: $absentCount',
      ),
      (
        label: 'التحصيل المالي',
        value: '$collectionRate٪',
        valueColor: collectionRate >= 80 ? theme.success : theme.warning,
        subtext: 'محصل: ${totalCollected.toInt()} ج | متبقي: ${totalRemaining.toInt()} ج',
      ),
      (
        label: 'الاختبارات والكويزات',
        value: '${exams.length}',
        valueColor: theme.primary,
        subtext: 'اختبار معقود بالمجموعة',
      ),
      (
        label: 'إجمالي الطلاب',
        value: '$totalStudents',
        valueColor: theme.primary,
        subtext: 'طالب مقيد بالمجموعة',
      ),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: pw.EdgeInsets.all(theme.margin),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: [font, fontBold],
        ),
        header: (context) => PdfComponents.reportHeader(
          title: 'التقرير الشامل لأداء ومتابعة المجموعة',
          subtitle: 'مجموعة: ${PdfTextSanitizer.clean(group.name)}',
          metaItems: metaItems,
          theme: theme,
        ),
        footer: (context) => PdfComponents.reportFooter(
          context: context,
          optionalText: 'تقرير رسمي صادر من تطبيق مُساعِد المُعلِّم',
          theme: theme,
        ),
        build: (context) => [
          PdfComponents.summaryCards(cards: summaryCards, theme: theme),
          pw.SizedBox(height: theme.space12),

          // 1. كشف ومصفوفة أداء طلاب المجموعة
          PdfComponents.sectionHeader(title: 'كشف ومصفوفة أداء طلاب المجموعة', subtitle: '($totalStudents طالب)', theme: theme),
          PdfComponents.reportTable(
            headers: ['#', 'اسم الطالب', 'الهاتف', 'حضور', 'غياب', 'نسبة الحضور', 'النقاط', 'الحالة'],
            data: students.asMap().entries.map((e) {
              final idx = e.key + 1;
              final s = e.value;
              final studentAtt = attendanceRecords.where((a) => a.studentId == s.id).toList();
              final sPres = studentAtt.where((a) => a.status == AttendanceStatus.present).length;
              final sAbs = studentAtt.where((a) => a.status == AttendanceStatus.absent).length;
              final sTotal = studentAtt.length;
              final sRate = sTotal > 0 ? ((sPres / sTotal) * 100).round() : 100;

              return [
                idx.toString(),
                PdfTextSanitizer.clean(s.name),
                s.parentPhone.isNotEmpty ? s.parentPhone : (s.phone.isNotEmpty ? s.phone : '-'),
                sPres.toString(),
                sAbs.toString(),
                '$sRate%',
                '${s.points}',
                s.status.name == 'active' ? 'نشط' : 'غير نشط',
              ];
            }).toList(),
            totalRow: [
              'الإجمالي / المتوسط',
              '$totalStudents طالب',
              '-',
              presentCount.toString(),
              absentCount.toString(),
              '$overallAttRate%',
              '-',
              '-',
            ],
            theme: theme,
          ),
          pw.SizedBox(height: theme.space12),

          // 2. كشف نتائج اختبارات المجموعة (إن وجدت)
          if (exams.isNotEmpty) ...[
            PdfComponents.sectionHeader(title: 'كشف نتائج اختبارات المجموعة', subtitle: '(${exams.length} اختبار)', theme: theme),
            PdfComponents.reportTable(
              headers: ['#', 'اسم الاختبار', 'التاريخ', 'الدرجة العظمى', 'المتوسط', 'أعلى درجة', 'نسبة النجاح'],
              data: exams.asMap().entries.map((item) {
                final idx = item.key + 1;
                final ex = item.value;
                final results = examResults.where((r) => r.examId == ex.id && r.marks != null).toList();

                double avg = 0;
                double maxMark = 0;
                int passedCount = 0;
                if (results.isNotEmpty) {
                  double sum = 0;
                  for (final r in results) {
                    final m = r.marks!;
                    sum += m;
                    if (m > maxMark) maxMark = m;
                    if (ex.totalMarks > 0 && (m / ex.totalMarks) >= 0.5) passedCount++;
                  }
                  avg = sum / results.length;
                }
                final passRate = results.isNotEmpty ? ((passedCount / results.length) * 100).round() : 0;
                final exDateStr = DateFormat('yyyy/MM/dd').format(ex.date);

                return [
                  idx.toString(),
                  PdfTextSanitizer.clean(ex.name),
                  exDateStr,
                  ex.totalMarks.toInt().toString(),
                  results.isNotEmpty ? avg.toStringAsFixed(1) : '-',
                  results.isNotEmpty ? maxMark.toInt().toString() : '-',
                  results.isNotEmpty ? '$passRate%' : '-',
                ];
              }).toList(),
              theme: theme,
            ),
            pw.SizedBox(height: theme.space12),
          ],

          // 3. كشف التحصيل المالي لاشتراكات المجموعة
          PdfComponents.sectionHeader(
            title: 'كشف التحصيل المالي لاشتراكات المجموعة',
            subtitle: group.isPerSession
                ? 'نظام الدفع: بالحصة (${group.sessionPrice.toInt()} ج)'
                : 'الاشتراك: ${group.monthlyPrice.toInt()} ج',
            theme: theme,
          ),
          PdfComponents.reportTable(
            headers: [
              '#',
              'اسم الطالب',
              group.isPerSession ? 'سعر الحصة' : 'سعر المجموعة',
              'الخصم / الإعفاء',
              'المطلوب الصافي',
              'المدفوع',
              'المتبقي',
              'حالة السداد',
            ],
            data: students.asMap().entries.map((item) {
              final idx = item.key + 1;
              final s = item.value;
              final due = calcStudentExpectedDue(s);
              final studentPayments = payments.where((p) => p.studentId == s.id).toList();
              double paid = 0;
              for (final p in studentPayments) {
                paid += p.amount;
              }
              final remaining = s.isExempt ? 0.0 : (due > paid ? due - paid : 0.0);

              String statusStr = 'مسدد بالكامل';
              if (s.isExempt) {
                statusStr = 'معفى بالكامل';
              } else if (group.isPerSession && due == 0 && paid == 0) {
                statusStr = 'لا توجد حصص';
              } else if (group.isPerSession && due == 0 && paid > 0) {
                statusStr = 'رصيد مقدم';
              } else if (paid == 0) {
                statusStr = 'لم يسدد';
              } else if (remaining > 0) {
                statusStr = 'مسدد جزئياً';
              }

              String discountStr = '-';
              if (s.isExempt) {
                discountStr = 'إعفاء كامل';
              } else if (s.hasDiscount) {
                discountStr = PdfTextSanitizer.clean(s.discountDescription);
              }

              final baseDisplay = group.isPerSession
                  ? '${group.sessionPrice.toInt()} ج'
                  : '${group.monthlyPrice.toInt()} ج';

              return [
                idx.toString(),
                PdfTextSanitizer.clean(s.name),
                baseDisplay,
                discountStr,
                '${due.toInt()} ج',
                '${paid.toInt()} ج',
                '${remaining.toInt()} ج',
                statusStr,
              ];
            }).toList(),
            totalRow: [
              'الإجمالي العام',
              '$totalStudents طالب',
              '-',
              '-',
              '${totalExpected.toInt()} ج',
              '${totalCollected.toInt()} ج',
              '${totalRemaining.toInt()} ج',
              '$collectionRate٪ مسدد',
            ],
            theme: theme,
          ),
          pw.SizedBox(height: theme.space20),

          // 4. التوقيعات والاعتماد
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  PdfBase.text('إدارة المركز / السنتر', size: 9.5, bold: true, color: theme.muted),
                  pw.SizedBox(height: 18),
                  pw.Container(width: 120, height: 0.8, color: theme.line),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  PdfBase.text('توقيع وختم الأستاذ', size: 9.5, bold: true, color: theme.muted),
                  pw.SizedBox(height: 18),
                  pw.Container(width: 120, height: 0.8, color: theme.line),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return await pdf.save();
    });

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/group_comprehensive_report_${group.id}.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }

  /// Generate a Specific Single Exam PDF Report with Student Rankings
  static Future<File> generateExamReport({
    required ExamModel exam,
    required GroupModel group,
    required List<StudentModel> students,
    required List<ExamResultModel> results,
    PdfTheme theme = PdfTheme.standard,
  }) async {
    final rawFonts = await PdfFonts.loadRawBytes();

    final bytes = await Isolate.run(() async {
      final bundle = rawFonts.toBundle();
      final font = bundle.font;
      final fontBold = bundle.fontBold;
      final pdf = pw.Document(
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: bundle.fontFallback,
        ),
      );

    final validResults = results.where((r) => r.marks != null).toList();
    double avg = 0;
    double highest = 0;
    double lowest = exam.totalMarks;
    int passCount = 0;

    if (validResults.isNotEmpty) {
      double sum = 0;
      for (final r in validResults) {
        final m = r.marks!;
        sum += m;
        if (m > highest) highest = m;
        if (m < lowest) lowest = m;
        if (exam.totalMarks > 0 && (m / exam.totalMarks) >= 0.5) passCount++;
      }
      avg = sum / validResults.length;
    } else {
      lowest = 0;
    }

    final passRate = validResults.isNotEmpty ? ((passCount / validResults.length) * 100).round() : 0;

    // Build ranked list
    final List<Map<String, dynamic>> ranked = [];

    for (final s in students) {
      final res = results.where((r) => r.studentId == s.id).firstOrNull;
      ranked.add({
        'student': s,
        'marks': res?.marks,
      });
    }

    // Sort descending by marks (nulls last)
    ranked.sort((a, b) {
      final num? ma = a['marks'] as num?;
      final num? mb = b['marks'] as num?;
      if (ma == null && mb == null) return 0;
      if (ma == null) return 1;
      if (mb == null) return -1;
      return mb.compareTo(ma);
    });

    final examDateStr = DateFormat('yyyy/MM/dd').format(exam.date);

    final metaItems = [
      (label: 'اختبار', value: PdfTextSanitizer.clean(exam.name)),
      (label: 'المجموعة', value: PdfTextSanitizer.clean(group.name)),
      (label: 'الدرجة العظمى', value: '${exam.totalMarks.toInt()} درجة'),
      (label: 'تاريخ الامتحان', value: examDateStr),
    ];

    final summaryCards = [
      (
        label: 'متوسط الدرجات',
        value: avg.toStringAsFixed(1),
        valueColor: theme.success,
        subtext: 'من ${exam.totalMarks.toInt()}',
      ),
      (
        label: 'أعلى درجة',
        value: highest.toInt().toString(),
        valueColor: theme.primary,
        subtext: 'الأول على المجموعة',
      ),
      (
        label: 'نسبة النجاح',
        value: '$passRate%',
        valueColor: passRate >= 70 ? theme.success : theme.warning,
        subtext: 'ناجح: $passCount من ${validResults.length}',
      ),
      (
        label: 'حضور الاختبار',
        value: '${validResults.length} / ${students.length}',
        valueColor: theme.primary,
        subtext: 'طالب تم رصدهم',
      ),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: pw.EdgeInsets.all(theme.margin),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: [font, fontBold],
        ),
        header: (context) => PdfComponents.reportHeader(
          title: 'كشف نتائج اختبار: ${PdfTextSanitizer.clean(exam.name)}',
          subtitle: 'المجموعة: ${PdfTextSanitizer.clean(group.name)}',
          metaItems: metaItems,
          theme: theme,
        ),
        footer: (context) => PdfComponents.reportFooter(
          context: context,
          optionalText: 'تقرير رسمي صادر من تطبيق مُساعِد المُعلِّم',
          theme: theme,
        ),
        build: (context) => [
          PdfComponents.summaryCards(cards: summaryCards, theme: theme),
          pw.SizedBox(height: theme.space12),

          PdfComponents.sectionHeader(title: 'كشف ترتيب ونتائج الطلاب', subtitle: '(${students.length} طالب)', theme: theme),
          PdfComponents.reportTable(
            headers: ['الترتيب', 'اسم الطالب', 'الدرجة المحصلة', 'الدرجة النهائية', 'النسبة المئوية', 'التقدير'],
            data: ranked.asMap().entries.map((item) {
              final rank = item.key + 1;
              final data = item.value;
              final StudentModel s = data['student'] as StudentModel;
              final num? marks = data['marks'] as num?;

              String rankStr = rank.toString();
              if (rank == 1) rankStr = 'الأول (1)';
              if (rank == 2) rankStr = 'الثاني (2)';
              if (rank == 3) rankStr = 'الثالث (3)';

              String marksStr = marks != null ? marks.toInt().toString() : 'غائب / لم يرصد';
              String totalStr = exam.totalMarks.toInt().toString();
              String percentStr = '-';
              String gradeStr = '-';

              if (marks != null && exam.totalMarks > 0) {
                final p = (marks / exam.totalMarks) * 100;
                percentStr = '${p.toStringAsFixed(1)}%';
                if (p >= 90) {
                  gradeStr = 'ممتاز';
                } else if (p >= 80) {
                  gradeStr = 'جيد جداً';
                } else if (p >= 65) {
                  gradeStr = 'جيد';
                } else if (p >= 50) {
                  gradeStr = 'مقبول';
                } else {
                  gradeStr = 'راسب';
                }
              }

              return [
                rankStr,
                PdfTextSanitizer.clean(s.name),
                marksStr,
                totalStr,
                percentStr,
                gradeStr,
              ];
            }).toList(),
            totalRow: [
              'المتوسط العام',
              '${students.length} طالب',
              avg.toStringAsFixed(1),
              exam.totalMarks.toInt().toString(),
              exam.totalMarks > 0 ? '${((avg / exam.totalMarks) * 100).toStringAsFixed(1)}%' : '-',
              '$passRate% نسبة النجاح',
            ],
            theme: theme,
          ),
          pw.SizedBox(height: theme.space20),

          // Signatures
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  PdfBase.text('اعتماد المصحح', size: 9.5, bold: true, color: theme.muted),
                  pw.SizedBox(height: 18),
                  pw.Container(width: 110, height: 0.8, color: theme.line),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  PdfBase.text('توقيع وختم المعلم', size: 9.5, bold: true, color: theme.muted),
                  pw.SizedBox(height: 18),
                  pw.Container(width: 110, height: 0.8, color: theme.line),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return await pdf.save();
    });

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/exam_report_${exam.id}.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }

  /// Generate a Printable PDF of the Classic School Timetable Matrix
  static Future<File> generateWeeklyTimetablePdf(
    List<GroupModel> groups, {
    PdfTheme theme = PdfTheme.standard,
  }) async {
    final rawFonts = await PdfFonts.loadRawBytes();

    final bytes = await Isolate.run(() async {
      final bundle = rawFonts.toBundle();
      final font = bundle.font;
      final fontBold = bundle.fontBold;
      final pdf = pw.Document(
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: bundle.fontFallback,
        ),
      );

    const days = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];
    final activeGroups = groups.where((g) => g.status.name == 'active').toList();
    final totalSessions = days.fold<int>(0, (sum, d) => sum + activeGroups.where((g) => g.isScheduledOn(d)).length);
    final activeDaysCount = days.where((d) => activeGroups.any((g) => g.isScheduledOn(d))).length;

    final now = DateTime.now();
    final dateStr = '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';

    final metaItems = [
      (label: 'المجموعات النشطة', value: '${activeGroups.length} مجموعة'),
      (label: 'إجمالي الحصص', value: '$totalSessions حصة أسبوعياً'),
      (label: 'تاريخ الإصدار', value: dateStr),
    ];

    final summaryCards = [
      (
        label: 'المجموعات النشطة',
        value: '${activeGroups.length}',
        valueColor: theme.primary,
        subtext: 'مجموعة دراسية مسجلة',
      ),
      (
        label: 'إجمالي الحصص بالأسبوع',
        value: '$totalSessions',
        valueColor: theme.success,
        subtext: 'حصة أسبوعية مجدولة',
      ),
      (
        label: 'أيام التشغيل',
        value: '$activeDaysCount / 7',
        valueColor: theme.warning,
        subtext: 'أيام عمل أسبوعياً',
      ),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        textDirection: pw.TextDirection.rtl,
        margin: pw.EdgeInsets.all(theme.margin),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: [font, fontBold],
        ),
        header: (context) => PdfComponents.reportHeader(
          title: 'الجدول الأسبوعي للحصص والمجموعات',
          subtitle: 'مواعيد المجموعات الدراسية المعتمدة خلال الأسبوع',
          metaItems: metaItems,
          theme: theme,
        ),
        footer: (context) => PdfComponents.reportFooter(
          context: context,
          optionalText: 'تم إنشاء وطباعة الجدول بواسطة تطبيق مُساعِد المُعلِّم',
          theme: theme,
        ),
        build: (context) => [
          PdfComponents.summaryCards(cards: summaryCards, theme: theme),
          pw.SizedBox(height: theme.space12),
          PdfComponents.sectionHeader(title: 'جدول مواعيد الحصص الأسبوعي', subtitle: '($totalSessions حصة مجدولة)', theme: theme),
          PdfComponents.reportTable(
            headers: ['اليوم', 'عدد الحصص', 'المجموعات والمواعيد'],
            columnWidths: const {
              0: pw.FixedColumnWidth(80),
              1: pw.FixedColumnWidth(80),
              2: pw.FlexColumnWidth(),
            },
            data: days.map((day) {
              final dayGroups = activeGroups.where((g) => g.isScheduledOn(day)).toList();
              dayGroups.sort((a, b) {
                final ta = a.timeForDay(day) ?? '00:00';
                final tb = b.timeForDay(day) ?? '00:00';
                return ta.compareTo(tb);
              });

              final sessionsSummary = dayGroups.isEmpty
                  ? '— لا توجد حصص —'
                  : dayGroups.map((g) {
                      final time = g.timeForDay(day) ?? '';
                      final subject = (g.subject != null && g.subject!.isNotEmpty) ? ' (${g.subject!})' : '';
                      return '• [ $time ]  ${g.name}$subject';
                    }).join('\n');

              return [
                day,
                dayGroups.length.toString(),
                sessionsSummary,
              ];
            }).toList(),
            totalRow: [
              'الإجمالي الأسبوعي',
              '$totalSessions حصة',
              '${activeGroups.length} مجموعة دراسية',
            ],
            theme: theme,
          ),
        ],
      ),
    );

    return await pdf.save();
    });

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/weekly_timetable.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }

  /// Generate a Printable PDF of the Monthly Calendar with enlarged cells
  static Future<File> generateMonthlyCalendarPdf(
    List<GroupModel> groups,
    DateTime month, {
    PdfTheme theme = PdfTheme.standard,
  }) async {
    final rawFonts = await PdfFonts.loadRawBytes();

    final bytes = await Isolate.run(() async {
      final bundle = rawFonts.toBundle();
      final font = bundle.font;
      final fontBold = bundle.fontBold;
      final pdf = pw.Document(
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: bundle.fontFallback,
        ),
      );

    final monthName = '${month.year}/${month.month.toString().padLeft(2, '0')}';
    const days = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];
    final activeGroups = groups.where((g) => g.status.name == 'active').toList();
    final totalWeeklySessions = days.fold<int>(0, (sum, d) => sum + activeGroups.where((g) => g.isScheduledOn(d)).length);

    final metaItems = [
      (label: 'الشهر المستهدف', value: monthName),
      (label: 'المجموعات النشطة', value: '${activeGroups.length} مجموعة'),
      (label: 'الحصص الأسبوعية', value: '$totalWeeklySessions حصة'),
    ];

    final summaryCards = [
      (
        label: 'الشهر الدراسي',
        value: monthName,
        valueColor: theme.primary,
        subtext: 'العام ${month.year}',
      ),
      (
        label: 'المجموعات النشطة',
        value: '${activeGroups.length}',
        valueColor: theme.success,
        subtext: 'مجموعة دراسية',
      ),
      (
        label: 'الحصص المجدولة أسبوعياً',
        value: '$totalWeeklySessions',
        valueColor: theme.warning,
        subtext: 'حصة في الأسبوع',
      ),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        textDirection: pw.TextDirection.rtl,
        margin: pw.EdgeInsets.all(theme.margin),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: [font, fontBold],
        ),
        header: (context) => PdfComponents.reportHeader(
          title: 'التقويم الشهري للحصص والمجموعات',
          subtitle: 'جدول الحصص المجدولة لشهر $monthName',
          metaItems: metaItems,
          theme: theme,
        ),
        footer: (context) => PdfComponents.reportFooter(
          context: context,
          optionalText: 'تم إنشاء وطباعة التقويم بواسطة تطبيق مُساعِد المُعلِّم',
          theme: theme,
        ),
        build: (context) => [
          PdfComponents.summaryCards(cards: summaryCards, theme: theme),
          pw.SizedBox(height: theme.space12),
          PdfComponents.sectionHeader(title: 'المصفوفة الأسبوعية للحصص في الشهر', subtitle: '($totalWeeklySessions حصة أسبوعية)', theme: theme),
          PdfComponents.reportTable(
            headers: ['اليوم', 'عدد الحصص', 'المجموعات والحصص المجدولة بالتفصيل'],
            columnWidths: const {
              0: pw.FixedColumnWidth(80),
              1: pw.FixedColumnWidth(80),
              2: pw.FlexColumnWidth(),
            },
            data: days.map((day) {
              final dayGroups = activeGroups.where((g) => g.isScheduledOn(day)).toList();
              final sessions = dayGroups.isEmpty
                  ? '— لا توجد حصص —'
                  : dayGroups.map((g) {
                      final time = g.timeForDay(day) ?? '';
                      final subject = (g.subject != null && g.subject!.isNotEmpty) ? ' [${g.subject}]' : '';
                      return '• [ $time ]  ${g.name}$subject';
                    }).join('\n');
              return [day, dayGroups.length.toString(), sessions];
            }).toList(),
            totalRow: [
              'الإجمالي',
              '$totalWeeklySessions حصة',
              '${activeGroups.length} مجموعة مسجلة',
            ],
            theme: theme,
          ),
        ],
      ),
    );

    return await pdf.save();
    });

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/monthly_calendar.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }

  /// Generate High-Resolution Egyptian School Certificate PDF as Uint8List (for Printing & Preview)
  static Future<Uint8List> generateCertificatePdfBytes(CertificateData cert) async {
    final rawFonts = await PdfFonts.loadRawBytes();

    return Isolate.run(() async {
      final bundle = rawFonts.toBundle();
      final font = bundle.font;
      final fontBold = bundle.fontBold;
      final pdf = pw.Document(
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: bundle.fontFallback,
        ),
      );

    // Theme color palette
    PdfColor primaryColor;
    PdfColor secondaryColor;
    PdfColor bgColor;

    switch (cert.themeKey) {
      case 'navy':
        primaryColor = PdfColor.fromHex('#1E3A8A'); // Royal Navy
        secondaryColor = PdfColor.fromHex('#D97706'); // Gold Accent
        bgColor = PdfColor.fromHex('#F8FAFC');
        break;
      case 'emerald':
        primaryColor = PdfColor.fromHex('#065F46'); // Deep Emerald
        secondaryColor = PdfColor.fromHex('#D4AF37'); // Gold Accent
        bgColor = PdfColor.fromHex('#F0FDF4');
        break;
      case 'burgundy':
        primaryColor = PdfColor.fromHex('#881337'); // Burgundy Crimson
        secondaryColor = PdfColor.fromHex('#D4AF37'); // Gold Accent
        bgColor = PdfColor.fromHex('#FFF5F5');
        break;
      case 'gold':
      default:
        primaryColor = PdfColor.fromHex('#92660A'); // Egyptian Antique Gold
        secondaryColor = PdfColor.fromHex('#0D7377'); // Egyptian Teal
        bgColor = PdfColor.fromHex('#FFFDF5');
        break;
    }

    PdfColor withAlpha(PdfColor c, double a) => PdfColor(c.red, c.green, c.blue, a);

    String cleanText(String t) => PdfTextSanitizer.clean(t);

    final safeStudentName = cleanText(cert.studentName.isNotEmpty ? cert.studentName : 'اسم الطالب المتفوق');
    final safeTitle = cleanText(cert.certificateTitle.isNotEmpty ? cert.certificateTitle : 'شـهـادة شـكـر وتـقـديـر وتـفـوّق');
    final safeInstitution = cleanText(cert.institutionName.isNotEmpty ? cert.institutionName : 'جمهورية مصر العربية - وزارة التربية والتعليم');
    final safeGroup = cleanText(cert.groupName);
    final safeSubject = cleanText(cert.subject);
    final safeReason = cleanText(cert.reason.isNotEmpty ? cert.reason : 'تقديراً لتميزه وتفوقه الدراسي الباهر وحصوله على أعلى المراتب.');
    final safeQuran = cleanText(cert.quranVerse);
    final safeRank = cleanText(cert.rankOrGrade);
    final safeTeacher = cleanText(cert.teacherName.isNotEmpty ? cert.teacherName : 'المعلم');
    final safeDate = cleanText(cert.dateStr.isNotEmpty ? cert.dateStr : '${DateTime.now().year}/${DateTime.now().month.toString().padLeft(2, '0')}/${DateTime.now().day.toString().padLeft(2, '0')}');

    pdf.addPage(
      pw.Page(
        pageFormat: cert.orientation == CertificateOrientation.portrait
            ? PdfPageFormat.a4
            : PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(18),
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: [font, fontBold],
        ),
        build: (context) {
          return pw.Container(
            decoration: pw.BoxDecoration(
              color: bgColor,
              border: pw.Border.all(color: primaryColor, width: 4),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            padding: const pw.EdgeInsets.all(12),
            child: pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: secondaryColor, width: 1.5),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              ),
              padding: const pw.EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  // 1. Header (Ministry / Republic / Center Title)
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      // Right header
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            safeInstitution,
                            style: pw.TextStyle(font: fontBold, fontSize: 11, color: primaryColor),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            safeGroup.isNotEmpty ? 'مجموعة: $safeGroup' : 'إدارة التعليم والتفوق',
                            style: pw.TextStyle(font: font, fontSize: 9.5, color: PdfColors.grey700),
                          ),
                        ],
                      ),

                      // Center Crest / Insignia Emblem
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        decoration: pw.BoxDecoration(
                          color: withAlpha(primaryColor, 0.1),
                          border: pw.Border.all(color: primaryColor, width: 1),
                          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(20)),
                        ),
                        child: pw.Text(
                          'شهادة تكريم وتفوق معتمدة',
                          style: pw.TextStyle(font: fontBold, fontSize: 10, color: primaryColor),
                        ),
                      ),

                      // Left header
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text(
                            'تطبيق مُساعِد المُعلِّم',
                            style: pw.TextStyle(font: fontBold, fontSize: 11, color: primaryColor),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            safeSubject.isNotEmpty ? 'المادة: $safeSubject' : 'سجل الشرف والريادة',
                            style: pw.TextStyle(font: font, fontSize: 9.5, color: PdfColors.grey700),
                          ),
                        ],
                      ),
                    ],
                  ),

                  pw.SizedBox(height: 4),

                  // 2. Quranic Verse / Motto
                  if (safeQuran.isNotEmpty)
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      decoration: pw.BoxDecoration(
                        color: withAlpha(secondaryColor, 0.08),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                      ),
                      child: pw.Text(
                        safeQuran,
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 11,
                          color: primaryColor,
                        ),
                        textAlign: pw.TextAlign.center,
                      ),
                    ),

                  pw.SizedBox(height: 6),

                  // 3. Main Certificate Title Banner (Calligraphic Egyptian School Style)
                  pw.Container(
                    width: 380,
                    padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 20),
                    decoration: pw.BoxDecoration(
                      color: primaryColor,
                      borderRadius: const pw.BorderRadius.all(pw.Radius.circular(12)),
                    ),
                    child: pw.Center(
                      child: pw.Text(
                        safeTitle,
                        style: pw.TextStyle(
                          font: fontBold,
                          fontSize: 20,
                          color: PdfColors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),

                  pw.SizedBox(height: 8),

                  // 4. Introductory Statement
                  pw.Text(
                    'يسر إدارة المركز وأستاذ المادة أن يمنحوا هذه الشهادة بكل فخر واعتزاز إلى الطالب / الطالبة:',
                    style: pw.TextStyle(font: font, fontSize: 12, color: PdfColors.grey800),
                    textAlign: pw.TextAlign.center,
                  ),

                  pw.SizedBox(height: 6),

                  // 5. Highlighted Student Name (Large & Prominent)
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 4),
                    decoration: pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: secondaryColor, width: 2),
                      ),
                    ),
                    child: pw.Text(
                      safeStudentName,
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 26,
                        color: primaryColor,
                      ),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),

                  pw.SizedBox(height: 6),

                  // 6. Reason and Achievement Description
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 40),
                    child: pw.Text(
                      safeReason,
                      style: pw.TextStyle(font: font, fontSize: 11.5, height: 1.4, color: PdfColors.grey900),
                      textAlign: pw.TextAlign.center,
                    ),
                  ),

                  // Rank Badge if exists
                  if (safeRank.isNotEmpty) ...[
                    pw.SizedBox(height: 4),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                      decoration: pw.BoxDecoration(
                        color: withAlpha(secondaryColor, 0.15),
                        border: pw.Border.all(color: secondaryColor, width: 1),
                        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(12)),
                      ),
                      child: pw.Text(
                        'التقدير: $safeRank',
                        style: pw.TextStyle(font: fontBold, fontSize: 11, color: primaryColor),
                      ),
                    ),
                  ],

                  pw.SizedBox(height: 8),

                  // 7. Footer: Date, Official Stamp Seal, Teacher Signature
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      // Date & Serial on right
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('تحريراً في: $safeDate', style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: PdfColors.grey800)),
                          pw.SizedBox(height: 2),
                          pw.Text('كود القيد: ${cert.serialNumber}', style: pw.TextStyle(font: font, fontSize: 8.5, color: primaryColor)),
                        ],
                      ),

                      // Center: Official Badge & Scannable QR Code
                      pw.Row(
                        mainAxisSize: pw.MainAxisSize.min,
                        children: [
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: pw.BoxDecoration(
                              border: pw.Border.all(color: secondaryColor, width: 1.2),
                              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
                            ),
                            child: pw.Column(
                              mainAxisAlignment: pw.MainAxisAlignment.center,
                              children: [
                                pw.Text('شهادة تفوق معتمدة', style: pw.TextStyle(font: fontBold, fontSize: 9.5, color: primaryColor)),
                                pw.SizedBox(height: 2),
                                pw.Text('مركز التفوق الأكاديمي', style: pw.TextStyle(font: font, fontSize: 7.5, color: secondaryColor)),
                              ],
                            ),
                          ),
                          if (cert.showQrCode) ...[
                            pw.SizedBox(width: 8),
                            pw.Container(
                              padding: const pw.EdgeInsets.all(3),
                              decoration: pw.BoxDecoration(
                                border: pw.Border.all(color: primaryColor, width: 0.8),
                                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                              ),
                              child: pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: cert.qrVerificationData,
                                width: 34,
                                height: 34,
                              ),
                            ),
                          ],
                        ],
                      ),

                      // Teacher Signature on left
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text('أستاذ المادة:', style: pw.TextStyle(font: fontBold, fontSize: 10, color: PdfColors.grey700)),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            'أ. $safeTeacher',
                            style: pw.TextStyle(font: fontBold, fontSize: 12, color: primaryColor),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Container(width: 80, height: 1, color: primaryColor),
                          pw.SizedBox(height: 2),
                          pw.Text('التوقيع والاعتماد', style: pw.TextStyle(font: font, fontSize: 8, color: PdfColors.grey600)),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    return await pdf.save();
    });
  }

  /// Generate a PDF timetable schedule (daily or weekly)
  static Future<Uint8List> generateSchedulePdf({
    required List<GroupModel> groups,
    required String teacherName,
    required String teacherPhone,
    DateTime? selectedDate,
    required bool isWeekly,
    PdfTheme theme = PdfTheme.standard,
  }) async {
    final rawFonts = await PdfFonts.loadRawBytes();

    return Isolate.run(() async {
      final bundle = rawFonts.toBundle();
      final font = bundle.font;
      final fontBold = bundle.fontBold;
      final pdf = pw.Document(
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: bundle.fontFallback,
        ),
      );

    const weekDays = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];
    final activeGroups = groups.where((g) => g.status.name == 'active').toList();
    final totalSessions = weekDays.fold<int>(0, (sum, d) => sum + activeGroups.where((g) => g.isScheduledOn(d)).length);

    final now = selectedDate ?? DateTime.now();
    final dateStr = '${now.year}/${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';

    final metaItems = [
      (label: 'المعلم', value: PdfTextSanitizer.clean(teacherName)),
      if (teacherPhone.isNotEmpty) (label: 'الهاتف', value: teacherPhone),
      (label: 'النوع', value: isWeekly ? 'جدول أسبوعي' : 'جدول يومي'),
      (label: 'التاريخ', value: dateStr),
    ];

    final summaryCards = [
      (
        label: 'الأستاذ / المعلم',
        value: PdfTextSanitizer.clean(teacherName),
        valueColor: theme.primary,
        subtext: teacherPhone.isNotEmpty ? teacherPhone : 'معلم المادة',
      ),
      (
        label: 'إجمالي المجموعات',
        value: '${groups.length}',
        valueColor: theme.success,
        subtext: '${activeGroups.length} نشطة',
      ),
      (
        label: 'نوع الجدول',
        value: isWeekly ? 'أسبوعي عام' : 'يومي',
        valueColor: theme.warning,
        subtext: isWeekly ? '$totalSessions حصة أسبوعياً' : 'حصص اليوم',
      ),
    ];

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        margin: pw.EdgeInsets.all(theme.margin),
        theme: pw.ThemeData.withFont(
          base: font,
          bold: fontBold,
          fontFallback: [font, fontBold],
        ),
        header: (context) => PdfComponents.reportHeader(
          title: isWeekly ? 'الجدول الأسبوعي العام للحصص' : 'جدول حصص اليوم',
          subtitle: 'أ. ${PdfTextSanitizer.clean(teacherName)}',
          metaItems: metaItems,
          theme: theme,
        ),
        footer: (context) => PdfComponents.reportFooter(
          context: context,
          optionalText: 'تم إنشاء وطباعة الجدول بواسطة تطبيق مُساعِد المُعلِّم',
          theme: theme,
        ),
        build: (context) => [
          PdfComponents.summaryCards(cards: summaryCards, theme: theme),
          pw.SizedBox(height: theme.space12),
          PdfComponents.sectionHeader(title: 'بيان الحصص والمجموعات المجدولة', subtitle: '($totalSessions حصة)', theme: theme),
          PdfComponents.reportTable(
            headers: ['اليوم', 'عدد الحصص', 'المجموعات والحصص المجدولة'],
            columnWidths: const {
              0: pw.FixedColumnWidth(80),
              1: pw.FixedColumnWidth(70),
              2: pw.FlexColumnWidth(),
            },
            data: weekDays.map((day) {
              final dayGroups = groups.where((g) => g.isScheduledOn(day)).toList();
              final sessionsSummary = dayGroups.isEmpty
                  ? '— لا توجد حصص —'
                  : dayGroups.map((g) {
                      final time = g.timeForDay(day) ?? '';
                      return '• [ $time ]  ${g.name} (${g.subject ?? "عام"})';
                    }).join('\n');
              return [
                day,
                dayGroups.length.toString(),
                sessionsSummary,
              ];
            }).toList(),
            totalRow: [
              'الإجمالي',
              '$totalSessions حصة',
              '${groups.length} مجموعة مسجلة',
            ],
            theme: theme,
          ),
        ],
      ),
    );

    return await pdf.save();
    });
  }

  /// Generate certificate as temporary file for direct WhatsApp sharing
  static Future<File> generateCertificatePdfFile(CertificateData cert) async {
    final bytes = await generateCertificatePdfBytes(cert);
    final dir = await getTemporaryDirectory();
    final safeName = cert.studentName.replaceAll(RegExp(r'[^a-zA-Z0-9\u0600-\u06FF]'), '_');
    final file = File('${dir.path}/certificate_${safeName}_${DateTime.now().millisecondsSinceEpoch}.pdf');
    await file.writeAsBytes(bytes);
    return file;
  }
}

