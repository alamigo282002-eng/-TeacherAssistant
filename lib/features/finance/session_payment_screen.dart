import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_helper.dart';
import '../../core/utils/finance_calculator.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../../data/repositories/payment_repository.dart';
import '../attendance/attendance_screen.dart';
import 'finance_provider.dart';

class SessionPaymentScreen extends StatefulWidget {
  final GroupModel group;
  final DateTime sessionDate;

  const SessionPaymentScreen({
    super.key,
    required this.group,
    required this.sessionDate,
  });

  @override
  State<SessionPaymentScreen> createState() => _SessionPaymentScreenState();
}

class _SessionPaymentScreenState extends State<SessionPaymentScreen> {
  final AttendanceRepository _attendanceRepo = AttendanceRepository();
  final StudentRepository _studentRepo = StudentRepository();
  final PaymentRepository _paymentRepo = PaymentRepository();

  bool _loading = true;
  List<StudentModel> _students = [];
  Map<String, AttendanceModel> _attendanceMap = {};
  Map<String, double> _sessionPaidAmountMap = {};
  Map<String, double> _monthPaidByStudent = {};
  Map<String, int> _monthAttendedCountByStudent = {};
  final Set<String> _busyStudentIds = {};
  bool _isSessionCancelled = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final students = await _studentRepo.getByGroup(widget.group.id);
      final attendanceList = await _attendanceRepo.getByGroupAndDate(
        widget.group.id,
        widget.sessionDate,
      );
      final monthPayments = await _paymentRepo.getByGroupAndMonth(
        widget.group.id,
        widget.sessionDate.month,
        widget.sessionDate.year,
      );
      final monthAttendance = await _attendanceRepo.getByGroupAndMonth(
        widget.group.id,
        widget.sessionDate.month,
        widget.sessionDate.year,
      );
      final sessionPaidMap = await _paymentRepo.getSessionNetPaidByStudent(
        widget.sessionDate,
        groupId: widget.group.id,
      );

      final attMap = {for (final a in attendanceList) a.studentId: a};
      final monthPaidMap = {for (final p in monthPayments) p.studentId: p.amount};
      final monthAttCounts = <String, int>{};
      for (final att in monthAttendance) {
        if (att.status != AttendanceStatus.absent &&
            att.status != AttendanceStatus.excused &&
            att.status != AttendanceStatus.cancelled) {
          monthAttCounts[att.studentId] = (monthAttCounts[att.studentId] ?? 0) + 1;
        }
      }
      final isCancelled = attendanceList.isNotEmpty &&
          attendanceList.every((a) => a.status == AttendanceStatus.cancelled);

      // Also ensure FinanceProvider is loaded for this month
      if (mounted) {
        await context.read<FinanceProvider>().loadForMonth(
              widget.sessionDate.month,
              widget.sessionDate.year,
            );
      }

      if (!mounted) return;
      setState(() {
        _students = students;
        _attendanceMap = attMap;
        _isSessionCancelled = isCancelled;
        _sessionPaidAmountMap = sessionPaidMap;
        _monthPaidByStudent = monthPaidMap;
        _monthAttendedCountByStudent = monthAttCounts;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<FinanceProvider>();
    final isDark = theme.brightness == Brightness.dark;
    final primaryCol = theme.colorScheme.primary;
    final errorCol = isDark ? AppColors.darkRed : AppColors.lightRed;
    final errorTextCol = isDark ? AppColors.darkRed : const Color(0xFFB43222);
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final cardBg = isDark ? AppColors.darkCard : theme.cardColor;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final appBarFg = isDark ? AppColors.darkText : Colors.white;

    final sessionRate = widget.group.effectiveSessionRate;

    // Find summary for this group
    final groupSummary = provider.summaries
        .where((g) => g.groupId == widget.group.id)
        .firstOrNull;

    // Calculate present, absent, and discounted expected total for today
    int presentCount = 0;
    int absentCount = 0;
    double expectedTodayTotal = 0.0;
    for (final s in _students) {
      final att = _attendanceMap[s.id];
      if (att != null) {
        if (att.status == AttendanceStatus.present) {
          presentCount++;
          expectedTodayTotal = FinanceCalculator.safeAdd(
            expectedTodayTotal,
            s.calculateDueAmount(sessionRate),
          );
        } else if (att.status == AttendanceStatus.absent) {
          absentCount++;
        }
      }
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: BackButton(color: appBarFg),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'تحصيل الحصة (دفع بالحصة)',
              style: GoogleFonts.ibmPlexSansArabic(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: appBarFg,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              ArabicNumbers.convert(
                '${widget.group.name} · ${AppDateUtils.formatArabicDate(widget.sessionDate)}',
              ),
              style: GoogleFonts.ibmPlexSansArabic(
                fontSize: 11.5,
                color: appBarFg.withValues(alpha: 0.82),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          // Open Attendance Screen to adjust attendance
          IconButton(
            icon: const Icon(Icons.fact_check_rounded),
            tooltip: 'تعديل كشف الحضور والغياب',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AttendanceScreen(
                    groupId: widget.group.id,
                    groupName: widget.group.name,
                  ),
                ),
              ).then((_) => _loadData());
            },
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: primaryCol))
          : RefreshIndicator(
              onRefresh: _loadData,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                slivers: [
                  // Session Overview Card
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        children: [
                          if (_isSessionCancelled)
                            Container(
                              margin: const EdgeInsets.only(bottom: 14),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: errorCol.withValues(alpha: isDark ? 0.16 : 0.10),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: errorCol.withValues(alpha: 0.35),
                                  width: 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.event_busy_rounded, color: errorTextCol, size: 26),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'تم إلغاء هذه الحصة رسمياً',
                                          style: GoogleFonts.ibmPlexSansArabic(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.bold,
                                            color: errorTextCol,
                                          ),
                                        ),
                                        Text(
                                          'لا يتم احتساب أي مستحقات مالية للطلاب عن الحصص الملغاة.',
                                          style: GoogleFonts.ibmPlexSansArabic(
                                            fontSize: 12,
                                            color: isDark ? AppColors.darkText : AppColors.lightInk,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Session Rates & Stats Header Card
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: isDark
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.04),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                              border: Border.all(color: cardBorder, width: 1.0),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(9),
                                            decoration: BoxDecoration(
                                              color: primaryCol.withValues(alpha: isDark ? 0.16 : 0.10),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: Icon(
                                              Icons.payments_outlined,
                                              color: primaryCol,
                                              size: 21,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'سعر الحصة المقررة',
                                                  style: GoogleFonts.ibmPlexSansArabic(
                                                    fontSize: 12,
                                                    color: mutedCol,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                Text(
                                                  '${ArabicNumbers.formatCurrency(sessionRate)} / طالب',
                                                  style: GoogleFonts.ibmPlexSansArabic(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold,
                                                    color: isDark ? AppColors.darkText : AppColors.lightPrimary,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // Attendance Pills
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: primaryCol.withValues(alpha: isDark ? 0.16 : 0.10),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.check_circle_outline_rounded,
                                                color: primaryCol,
                                                size: 14,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${ArabicNumbers.convert(presentCount)} حاضر',
                                                style: GoogleFonts.ibmPlexSansArabic(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: primaryCol,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: errorCol.withValues(alpha: isDark ? 0.16 : 0.10),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.cancel_outlined,
                                                color: errorTextCol,
                                                size: 14,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${ArabicNumbers.convert(absentCount)} غائب',
                                                style: GoogleFonts.ibmPlexSansArabic(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: errorTextCol,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Divider(height: 1, color: cardBorder),
                                const SizedBox(height: 10),

                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'المتوقع تحصيله اليوم (الحاضرين فقط):',
                                        style: GoogleFonts.ibmPlexSansArabic(
                                          fontSize: 12.5,
                                          color: mutedCol,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      ArabicNumbers.formatCurrency(expectedTodayTotal),
                                      style: GoogleFonts.ibmPlexSansArabic(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Student list
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final student = _students[index];
                          final att = _attendanceMap[student.id];
                          final status = groupSummary?.studentStatuses
                              .where((st) => st.student.id == student.id)
                              .firstOrNull;

                          return _buildStudentSessionCard(
                            student: student,
                            attendance: att,
                            status: status,
                            sessionRate: sessionRate,
                            isDark: isDark,
                          );
                        },
                        childCount: _students.length,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildStudentSessionCard({
    required StudentModel student,
    required AttendanceModel? attendance,
    required StudentPaymentStatus? status,
    required double sessionRate,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final provider = context.read<FinanceProvider>();
    final primaryCol = theme.colorScheme.primary;
    final onPrimaryCol = theme.colorScheme.onPrimary;
    final errorCol = isDark ? AppColors.darkRed : AppColors.lightRed;
    final errorTextCol = isDark ? AppColors.darkRed : const Color(0xFFB43222);
    final warnCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final cardBg = isDark ? AppColors.darkCard : theme.cardColor;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final neutralBg = theme.colorScheme.onSurface.withValues(alpha: 0.06);

    final isPresent = attendance?.status == AttendanceStatus.present;
    final isAbsent = attendance?.status == AttendanceStatus.absent;
    final isExempt = student.isExempt;

    final dueAmount = student.calculateDueAmount(sessionRate);
    final sessionPaid = _sessionPaidAmountMap[student.id] ?? 0.0;
    final isPaidForSession = sessionPaid > 0.0;
    final isPartiallyPaidForSession =
        isPaidForSession && !isExempt && dueAmount > 0 && sessionPaid + 0.001 < dueAmount;
    final canEditCustomAmount = !_isSessionCancelled && !isExempt && !isAbsent;
    final isBusy = _busyStudentIds.contains(student.id);

    final Color attBg;
    final Color attFg;
    final String attLabel;
    if (isPresent) {
      attBg = primaryCol.withValues(alpha: isDark ? 0.16 : 0.10);
      attFg = primaryCol;
      attLabel = 'حاضر';
    } else if (isAbsent) {
      attBg = errorCol.withValues(alpha: isDark ? 0.16 : 0.10);
      attFg = errorTextCol;
      attLabel = 'غائب';
    } else {
      attBg = neutralBg;
      attFg = mutedCol;
      attLabel = 'لم يرصد';
    }

    final String subtitleAmountText;
    if (isExempt) {
      subtitleAmountText = 'معفى';
    } else if (isPaidForSession && isAbsent) {
      subtitleAmountText = 'مدفوع: ${ArabicNumbers.formatCurrency(sessionPaid)}';
    } else if (isPartiallyPaidForSession) {
      subtitleAmountText =
          'مدفوع ${ArabicNumbers.formatCurrency(sessionPaid)} / ${ArabicNumbers.formatCurrency(dueAmount)}';
    } else if (isAbsent) {
      subtitleAmountText = 'معفي لغيابه';
    } else {
      subtitleAmountText = ArabicNumbers.formatCurrency(dueAmount);
    }

    final borderRadius = BorderRadius.circular(16);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: borderRadius,
        border: Border.all(
          color: (isPaidForSession && isAbsent)
              ? warnCol.withValues(alpha: isDark ? 0.45 : 0.35)
              : cardBorder,
          width: 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: InkWell(
          borderRadius: borderRadius,
          onLongPress: (canEditCustomAmount && !isBusy)
              ? () => _showCustomSessionPaymentDialog(
                    student: student,
                    attendance: attendance,
                    status: status,
                    sessionRate: sessionRate,
                    dueAmount: dueAmount,
                    currentSessionPaid: sessionPaid,
                  )
              : null,
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Row(
              children: [
                // Student Avatar
                CircleAvatar(
                  radius: 20,
                  backgroundColor: attBg,
                  child: Text(
                    student.name.isNotEmpty ? student.name[0] : 'ط',
                    style: GoogleFonts.ibmPlexSansArabic(
                      fontWeight: FontWeight.bold,
                      color: attFg,
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Name and Attendance Status
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name,
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkText : AppColors.lightInk,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: attBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              attLabel,
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: attFg,
                              ),
                            ),
                          ),
                          const SizedBox(width: 7),
                          Flexible(
                            child: Text(
                              subtitleAmountText,
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 11.5,
                                color: isPartiallyPaidForSession ? warnCol : mutedCol,
                                fontWeight: isPartiallyPaidForSession
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Payment Status & Action
                if (_isSessionCancelled)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: warnCol.withValues(alpha: isDark ? 0.16 : 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'حصة ملغاة',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11.5,
                        color: isDark ? AppColors.darkOrange : const Color(0xFF92400E),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  )
                else if (isPaidForSession && isAbsent)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                        decoration: BoxDecoration(
                          color: warnCol.withValues(alpha: isDark ? 0.18 : 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'مسدد (غائب)',
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkOrange : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _buildCompactIconAction(
                        tooltip: 'تراجع عن السداد',
                        icon: Icons.undo_rounded,
                        color: mutedCol,
                        bgColor: neutralBg,
                        borderColor: cardBorder,
                        onTap: isBusy
                            ? null
                            : () => _undoSessionPayment(
                                  provider: provider,
                                  student: student,
                                  status: status,
                                  sessionRate: sessionRate,
                                ),
                      ),
                    ],
                  )
                else if (isPaidForSession)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: (isPartiallyPaidForSession ? warnCol : primaryCol)
                              .withValues(alpha: isDark ? 0.16 : 0.10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPartiallyPaidForSession
                                  ? Icons.timelapse_rounded
                                  : Icons.check_circle_outline_rounded,
                              color: isPartiallyPaidForSession
                                  ? (isDark ? AppColors.darkOrange : const Color(0xFFB45309))
                                  : primaryCol,
                              size: 15,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              isPartiallyPaidForSession
                                  ? 'دفع جزئي · ${ArabicNumbers.formatCurrency(sessionPaid)}'
                                  : 'تم السداد',
                              style: GoogleFonts.ibmPlexSansArabic(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: isPartiallyPaidForSession
                                    ? (isDark ? AppColors.darkOrange : const Color(0xFFB45309))
                                    : primaryCol,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canEditCustomAmount) ...[
                        const SizedBox(width: 4),
                        _buildCompactIconAction(
                          tooltip: 'تعديل مبلغ الحصة',
                          icon: Icons.edit_note_rounded,
                          color: mutedCol,
                          bgColor: neutralBg,
                          borderColor: cardBorder,
                          onTap: isBusy
                              ? null
                              : () => _showCustomSessionPaymentDialog(
                                    student: student,
                                    attendance: attendance,
                                    status: status,
                                    sessionRate: sessionRate,
                                    dueAmount: dueAmount,
                                    currentSessionPaid: sessionPaid,
                                  ),
                        ),
                      ],
                      const SizedBox(width: 4),
                      _buildCompactIconAction(
                        tooltip: 'تراجع عن السداد',
                        icon: Icons.undo_rounded,
                        color: mutedCol,
                        bgColor: neutralBg,
                        borderColor: cardBorder,
                        onTap: isBusy
                            ? null
                            : () => _undoSessionPayment(
                                  provider: provider,
                                  student: student,
                                  status: status,
                                  sessionRate: sessionRate,
                                ),
                      ),
                    ],
                  )
                else if (isExempt)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: neutralBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'معفى',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11.5,
                        color: mutedCol,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                else if (isAbsent)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: neutralBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'معفي (غائب)',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11.5,
                        color: mutedCol,
                      ),
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildCompactIconAction(
                        tooltip: 'دفع مخصص / جزئي',
                        icon: Icons.edit_note_rounded,
                        color: mutedCol,
                        bgColor: neutralBg,
                        borderColor: cardBorder,
                        onTap: isBusy
                            ? null
                            : () => _showCustomSessionPaymentDialog(
                                  student: student,
                                  attendance: attendance,
                                  status: status,
                                  sessionRate: sessionRate,
                                  dueAmount: dueAmount,
                                  currentSessionPaid: sessionPaid,
                                ),
                      ),
                      const SizedBox(width: 6),
                      AppScaleButton(
                        enableHaptics: false,
                        onTap: isBusy
                            ? () {}
                            : () => _recordSessionPaymentAmount(
                                  provider: provider,
                                  student: student,
                                  attendance: attendance,
                                  status: status,
                                  sessionRate: sessionRate,
                                  fullSessionDue: dueAmount,
                                  targetSessionAmount: dueAmount,
                                ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: primaryCol,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.payments_rounded,
                                color: onPrimaryCol,
                                size: 16,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'سداد الحصة',
                                style: GoogleFonts.ibmPlexSansArabic(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: onPrimaryCol,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactIconAction({
    required String tooltip,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required Color borderColor,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: AppScaleButton(
        enableHaptics: false,
        onTap: onTap ?? () {},
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: borderColor, width: 0.9),
          ),
          child: Icon(
            icon,
            size: 16,
            color: color,
          ),
        ),
      ),
    );
  }

  Future<({double currentMonthPaid, int attendedCount})> _resolveStudentMonthContext({
    required FinanceProvider provider,
    required StudentModel student,
    required StudentPaymentStatus? status,
    bool extraPresentIfNoDb = false,
  }) async {
    final paymentRow = await _paymentRepo.getByStudentGroupMonth(
      student.id,
      widget.group.id,
      widget.sessionDate.month,
      widget.sessionDate.year,
    );
    final monthAttRows = await _attendanceRepo.getByStudentAndMonth(
      student.id,
      widget.sessionDate.month,
      widget.sessionDate.year,
    );
    final dbAttCount = monthAttRows
        .where((a) =>
            a.groupId == widget.group.id &&
            a.status != AttendanceStatus.absent &&
            a.status != AttendanceStatus.excused &&
            a.status != AttendanceStatus.cancelled)
        .length;

    final isSameMonth =
        provider.month == widget.sessionDate.month &&
        provider.year == widget.sessionDate.year;

    final currentMonthPaid = paymentRow?.amount ??
        _monthPaidByStudent[student.id] ??
        (isSameMonth ? status?.amountPaid : null) ??
        0.0;

    final attendedCount = dbAttCount > 0
        ? dbAttCount
        : ((_monthAttendedCountByStudent[student.id] ??
                (isSameMonth ? status?.attendedSessionsCount : null) ??
                0) +
            (extraPresentIfNoDb ? 1 : 0));

    return (
      currentMonthPaid: currentMonthPaid,
      attendedCount: attendedCount,
    );
  }

  Future<void> _recordSessionPaymentAmount({
    required FinanceProvider provider,
    required StudentModel student,
    required AttendanceModel? attendance,
    required StudentPaymentStatus? status,
    required double sessionRate,
    required double fullSessionDue,
    required double targetSessionAmount,
  }) async {
    if (_busyStudentIds.contains(student.id)) return;
    HapticFeedback.lightImpact();

    final cleanTarget = FinanceCalculator.round(targetSessionAmount);
    if (cleanTarget <= 0) {
      await _undoSessionPayment(
        provider: provider,
        student: student,
        status: status,
        sessionRate: sessionRate,
      );
      return;
    }

    final previousSessionPaid = _sessionPaidAmountMap[student.id] ?? 0.0;
    final previousAttendance = _attendanceMap[student.id];
    final previousMonthPaid = _monthPaidByStudent[student.id];
    final previousAttendedCount = _monthAttendedCountByStudent[student.id];
    final isPresent = attendance?.status == AttendanceStatus.present;
    final isAbsent = attendance?.status == AttendanceStatus.absent;
    final shouldAutoMarkPresent = !isPresent && !isAbsent;

    final formattedSessionDate = ArabicNumbers.convert(
      AppDateUtils.formatArabicDate(widget.sessionDate),
    );
    final newAtt = AttendanceModel(
      id: AttendanceModel.generateId(student.id, widget.sessionDate),
      studentId: student.id,
      groupId: widget.group.id,
      date: widget.sessionDate,
      status: AttendanceStatus.present,
    );

    setState(() {
      _busyStudentIds.add(student.id);
      _sessionPaidAmountMap[student.id] = cleanTarget;
      if (shouldAutoMarkPresent) {
        _attendanceMap[student.id] = newAtt;
      }
    });

    try {
      if (shouldAutoMarkPresent) {
        await _attendanceRepo.upsert(newAtt);
      }

      final ctx = await _resolveStudentMonthContext(
        provider: provider,
        student: student,
        status: status,
        extraPresentIfNoDb: shouldAutoMarkPresent,
      );
      final sessionDelta = FinanceCalculator.safeSubtract(
        cleanTarget,
        previousSessionPaid,
      );
      final newMonthPaid = FinanceCalculator.round(
        (ctx.currentMonthPaid + sessionDelta).clamp(0.0, double.infinity),
      );

      final attendedCount = ctx.attendedCount == 0 && shouldAutoMarkPresent
          ? 1
          : ctx.attendedCount;
      final expectedMonth = student.calculateDueAmount(attendedCount * sessionRate);
      final effectiveDue = expectedMonth > 0 ? expectedMonth : newMonthPaid;
      final paymentType = newMonthPaid <= 0
          ? PaymentType.unpaid
          : (newMonthPaid >= effectiveDue ? PaymentType.full : PaymentType.partial);

      final isPartialSession =
          fullSessionDue > 0 && cleanTarget + 0.001 < fullSessionDue;
      final noteText = isPartialSession
          ? 'دفع حصة يوم $formattedSessionDate (دفع جزئي)'
          : 'دفع حصة يوم $formattedSessionDate';

      await provider.setPaymentExact(
        studentId: student.id,
        groupId: widget.group.id,
        type: paymentType,
        totalDue: effectiveDue,
        exactAmountPaid: newMonthPaid,
        overrideMonth: widget.sessionDate.month,
        overrideYear: widget.sessionDate.year,
        paymentDate: DateTime.now(),
        sessionDate: widget.sessionDate,
        note: noteText,
      );

      if (mounted) {
        setState(() {
          _monthPaidByStudent[student.id] = newMonthPaid;
          _monthAttendedCountByStudent[student.id] = attendedCount;
        });
        AppToast.showSuccess(
          context,
          isPartialSession
              ? 'تم تسجيل دفع جزئي (${ArabicNumbers.formatCurrency(cleanTarget)}) لحصة الطالب "${student.name}"'
              : 'تم تسجيل سداد حصة الطالب "${student.name}" فوراً',
          belowAppBar: true,
          enableHaptics: false,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (previousSessionPaid > 0) {
            _sessionPaidAmountMap[student.id] = previousSessionPaid;
          } else {
            _sessionPaidAmountMap.remove(student.id);
          }
          if (previousAttendance != null) {
            _attendanceMap[student.id] = previousAttendance;
          } else {
            _attendanceMap.remove(student.id);
          }
          if (previousMonthPaid != null) {
            _monthPaidByStudent[student.id] = previousMonthPaid;
          } else {
            _monthPaidByStudent.remove(student.id);
          }
          if (previousAttendedCount != null) {
            _monthAttendedCountByStudent[student.id] = previousAttendedCount;
          } else {
            _monthAttendedCountByStudent.remove(student.id);
          }
        });
        AppToast.showError(
          context,
          'تعذر تسجيل سداد الحصة: $e',
          belowAppBar: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyStudentIds.remove(student.id));
      }
    }
  }

  Future<void> _undoSessionPayment({
    required FinanceProvider provider,
    required StudentModel student,
    required StudentPaymentStatus? status,
    required double sessionRate,
  }) async {
    if (_busyStudentIds.contains(student.id)) return;
    HapticFeedback.lightImpact();

    final cachedSessionPaid = _sessionPaidAmountMap[student.id] ?? 0.0;
    final previousMonthPaid = _monthPaidByStudent[student.id];
    final formattedSessionDate = ArabicNumbers.convert(
      AppDateUtils.formatArabicDate(widget.sessionDate),
    );

    setState(() {
      _busyStudentIds.add(student.id);
      _sessionPaidAmountMap.remove(student.id);
    });

    try {
      final netSessionMap = await _paymentRepo.getSessionNetPaidByStudent(
        widget.sessionDate,
        groupId: widget.group.id,
      );
      final authoritativeSessionPaid =
          netSessionMap[student.id] ?? cachedSessionPaid;

      final ctx = await _resolveStudentMonthContext(
        provider: provider,
        student: student,
        status: status,
      );
      final reversedAmount = FinanceCalculator.round(
        (ctx.currentMonthPaid - authoritativeSessionPaid).clamp(0.0, double.infinity),
      );
      final expectedMonth = student.calculateDueAmount(ctx.attendedCount * sessionRate);
      final paymentType = reversedAmount <= 0
          ? PaymentType.unpaid
          : (expectedMonth > 0 && reversedAmount >= expectedMonth
              ? PaymentType.full
              : PaymentType.partial);

      await provider.setPaymentExact(
        studentId: student.id,
        groupId: widget.group.id,
        type: paymentType,
        totalDue: expectedMonth,
        exactAmountPaid: reversedAmount,
        overrideMonth: widget.sessionDate.month,
        overrideYear: widget.sessionDate.year,
        paymentDate: DateTime.now(),
        sessionDate: widget.sessionDate,
        note: 'إلغاء سداد حصة يوم $formattedSessionDate',
      );

      if (mounted) {
        setState(() {
          _monthPaidByStudent[student.id] = reversedAmount;
        });
        AppToast.showInfo(
          context,
          'تم إلغاء سداد حصة الطالب "${student.name}"',
          belowAppBar: true,
          enableHaptics: false,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          if (cachedSessionPaid > 0) {
            _sessionPaidAmountMap[student.id] = cachedSessionPaid;
          }
          if (previousMonthPaid != null) {
            _monthPaidByStudent[student.id] = previousMonthPaid;
          }
        });
        AppToast.showError(
          context,
          'تعذر إلغاء سداد الحصة: $e',
          belowAppBar: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyStudentIds.remove(student.id));
      }
    }
  }

  Future<void> _showCustomSessionPaymentDialog({
    required StudentModel student,
    required AttendanceModel? attendance,
    required StudentPaymentStatus? status,
    required double sessionRate,
    required double dueAmount,
    required double currentSessionPaid,
  }) async {
    final initialAmount = currentSessionPaid > 0 ? currentSessionPaid : dueAmount;
    final enteredAmount = await showDialog<double>(
      context: context,
      builder: (_) => _CustomSessionPaymentDialog(
        studentName: student.name,
        sessionDate: widget.sessionDate,
        fullSessionDue: dueAmount,
        initialAmount: initialAmount,
        alreadyPaidForSession: currentSessionPaid > 0,
      ),
    );
    if (enteredAmount == null || !mounted) return;

    await _recordSessionPaymentAmount(
      provider: context.read<FinanceProvider>(),
      student: student,
      attendance: attendance,
      status: status,
      sessionRate: sessionRate,
      fullSessionDue: dueAmount,
      targetSessionAmount: enteredAmount,
    );
  }
}

class _CustomSessionPaymentDialog extends StatefulWidget {
  final String studentName;
  final DateTime sessionDate;
  final double fullSessionDue;
  final double initialAmount;
  final bool alreadyPaidForSession;

  const _CustomSessionPaymentDialog({
    required this.studentName,
    required this.sessionDate,
    required this.fullSessionDue,
    required this.initialAmount,
    required this.alreadyPaidForSession,
  });

  @override
  State<_CustomSessionPaymentDialog> createState() =>
      _CustomSessionPaymentDialogState();
}

class _CustomSessionPaymentDialogState
    extends State<_CustomSessionPaymentDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;

  @override
  void initState() {
    super.initState();
    final val = widget.initialAmount;
    final text = val <= 0
        ? ''
        : (val == val.roundToDouble()
            ? val.toInt().toString()
            : val.toStringAsFixed(2));
    _amountController = TextEditingController(text: text);
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final formattedDate = ArabicNumbers.convert(
      AppDateUtils.formatArabicDate(widget.sessionDate),
    );

    return AlertDialog(
      title: Text(
        widget.alreadyPaidForSession ? 'تعديل مبلغ الحصة' : 'دفع مخصص / جزئي للحصة',
        style: GoogleFonts.ibmPlexSansArabic(
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.studentName} · $formattedDate',
              style: GoogleFonts.ibmPlexSansArabic(
                fontSize: 12.5,
                color: mutedCol,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: 'المبلغ المدفوع لهذه الحصة',
                suffixText: 'ج.م',
                helperText:
                    'قيمة الحصة بعد الخصم: ${ArabicNumbers.formatCurrency(widget.fullSessionDue)}',
                helperStyle: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 11.5,
                  color: mutedCol,
                ),
              ),
              validator: (value) {
                final parsed = FinanceCalculator.parseAmount(value ?? '');
                if (parsed == null || parsed < 0) {
                  return 'أدخل مبلغاً صحيحاً';
                }
                if (!widget.alreadyPaidForSession && parsed <= 0) {
                  return 'أدخل مبلغاً أكبر من صفر';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'إلغاء',
            style: GoogleFonts.ibmPlexSansArabic(),
          ),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() != true) return;
            final parsed = FinanceCalculator.parseAmount(_amountController.text)!;
            Navigator.of(context).pop(FinanceCalculator.round(parsed));
          },
          child: Text(
            'حفظ المبلغ',
            style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}
