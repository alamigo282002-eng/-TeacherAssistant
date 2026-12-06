import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/utils/date_helper.dart';
import '../../../core/widgets/app_scale_button.dart';
import '../../../data/models/attendance_model.dart';
import '../../../data/models/group_model.dart';
import '../../../data/models/payment_model.dart';
import '../../../data/models/student_model.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../data/repositories/group_repository.dart';
import '../../../data/repositories/payment_repository.dart';
import '../../../data/repositories/student_repository.dart';

/// =========================================================================
/// 1. صفحة تقارير الحضور والغياب (بتصميم مستوحى من صفحة الجدول)
/// =========================================================================
class AttendanceReportsScreen extends StatefulWidget {
  final List<GroupModel>? initialGroups;

  const AttendanceReportsScreen({super.key, this.initialGroups});

  @override
  State<AttendanceReportsScreen> createState() => _AttendanceReportsScreenState();
}

class _AttendanceReportsScreenState extends State<AttendanceReportsScreen> {
  DateTime _selectedDate = DateTime.now();
  DateTime _currentMonth = DateTime.now();

  String? _selectedGroupId;
  List<GroupModel> _groups = [];
  bool _loading = true;

  final AttendanceRepository _attendanceRepo = AttendanceRepository();
  final GroupRepository _groupRepo = GroupRepository();
  final StudentRepository _studentRepo = StudentRepository();

  // Sessions stats cache for the selected date
  // groupId -> Map of stats (present, absent, total, recorded)
  final Map<String, _SessionSummary> _sessionsCache = {};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _currentMonth = DateTime(now.year, now.month, 1);
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _loading = true);
    if (widget.initialGroups != null && widget.initialGroups!.isNotEmpty) {
      _groups = widget.initialGroups!;
    } else {
      _groups = await _groupRepo.getAll();
    }
    await _loadDaySessionsData();
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  String _arabicDayNameFromDate(DateTime date) {
    const days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    return days[date.weekday - 1];
  }


  Future<void> _loadDaySessionsData() async {
    _sessionsCache.clear();
    for (final group in _groups) {
      final records = await _attendanceRepo.getByGroupAndDate(group.id, _selectedDate);
      final students = await _studentRepo.getByGroup(group.id);

      if (records.isNotEmpty) {
        int present = 0;
        int absent = 0;
        for (final r in records) {
          if (r.status == AttendanceStatus.absent) {
            absent++;
          } else {
            present++;
          }
        }
        _sessionsCache[group.id] = _SessionSummary(
          present: present,
          absent: absent,
          total: students.isNotEmpty ? students.length : (present + absent),
          isRecorded: true,
        );
      } else {
        _sessionsCache[group.id] = _SessionSummary(
          present: 0,
          absent: 0,
          total: students.length,
          isRecorded: false,
        );
      }
    }
    if (mounted) setState(() {});
  }

  void _onDateSelected(DateTime date) {
    setState(() {
      _selectedDate = DateTime(date.year, date.month, date.day);
      _currentMonth = DateTime(date.year, date.month, 1);
    });
    _loadDaySessionsData();
  }


  void _selectToday() {
    final now = DateTime.now();
    _onDateSelected(now);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final headerBg = isDark ? const Color(0xFF0D1813) : AppColors.lightPrimary;
    final headerGradientEnd = isDark ? const Color(0xFF17251E) : const Color(0xFF24573E);
    final now = DateTime.now();
    final isNotToday = !DateUtils.isSameDay(_selectedDate, now);

    final activeDayName = _arabicDayNameFromDate(_selectedDate);

    // Groups that are either scheduled on this day OR have recorded attendance
    final filteredGroups = _groups.where((g) {
      if (_selectedGroupId != null && g.id != _selectedGroupId) return false;
      final summary = _sessionsCache[g.id];
      final isScheduled = g.isScheduledOn(activeDayName);
      final hasRecords = summary != null && summary.isRecorded;
      return isScheduled || hasRecords;
    }).toList();

    return Scaffold(
      backgroundColor: _loading ? headerBg : headerGradientEnd,
      appBar: AppBar(
        backgroundColor: headerBg,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'تقارير الحضور والغياب',
          style: GoogleFonts.alexandria(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        leading: const BackButton(color: Colors.white),
        actions: [
          IconButton(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  _selectedGroupId == null ? Icons.tune_rounded : Icons.filter_alt_rounded,
                  color: Colors.white,
                ),
                if (_selectedGroupId != null)
                  Positioned(
                    top: -2,
                    left: -2,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.lightCard,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            tooltip: 'تصفية بالمجموعة',
            onPressed: () => _showGroupFilterSheet(isDark),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : ColoredBox(
              color: headerGradientEnd,
              child: Column(
                children: [
                  // 1. TOP CALENDAR HEADER
                  _buildCalendarHeader(
                    isDark: isDark,
                    isNotToday: isNotToday,
                    headerBg: headerBg,
                    headerGradientEnd: headerGradientEnd,
                  ),

                  // 2. SESSIONS REPORT SURFACE (Seamless bottom-header color behind rounded top corners)
                  Expanded(
                    child: ColoredBox(
                      color: headerGradientEnd,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                        child: Material(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Small handle & Date Badge
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.bar_chart_rounded,
                                            size: 19,
                                            color: primary,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              'حصص $activeDayName (${ArabicNumbers.convert(_selectedDate.day)} ${AppDateUtils.arabicMonthName(_selectedDate.month)})',
                                              style: GoogleFonts.alexandria(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.bold,
                                                color: isDark ? AppColors.darkText : AppColors.lightInk,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (_selectedGroupId != null)
                                      InkWell(
                                        onTap: () => setState(() => _selectedGroupId = null),
                                        borderRadius: BorderRadius.circular(8),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: primary.withValues(alpha: 0.12),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'عرض الكل',
                                                style: GoogleFonts.alexandria(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: primary,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(Icons.close_rounded, size: 12, color: primary),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                              // List of Group Report Cards
                              Expanded(
                                child: filteredGroups.isEmpty
                                    ? _buildEmptyState(activeDayName, isDark)
                                    : ListView.builder(
                                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                                        physics: const BouncingScrollPhysics(),
                                        itemCount: filteredGroups.length,
                                        itemBuilder: (ctx, index) {
                                          final group = filteredGroups[index];
                                          final summary = _sessionsCache[group.id] ??
                                              const _SessionSummary(present: 0, absent: 0, total: 0, isRecorded: false);
                                          return _buildCompactGroupReportCard(group, summary, activeDayName, isDark);
                                        },
                                      ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Future<void> _pickDate() async {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryCol = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final surfaceCol = isDark ? AppColors.darkCard : AppColors.lightCard;
    final textColor = isDark ? AppColors.darkText : AppColors.lightInk;
    final mutedColor = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      locale: const Locale('ar'),
      helpText: 'اختر التاريخ',
      cancelText: 'إلغاء',
      confirmText: 'تأكيد',
      fieldLabelText: 'أدخل التاريخ',
      builder: (pickerCtx, child) {
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(
              primary: primaryCol,
              onPrimary: isDark ? AppColors.darkOnPrimary : Colors.white,
              surface: surfaceCol,
              onSurface: textColor,
            ),
            dialogTheme: DialogThemeData(
              backgroundColor: surfaceCol,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            datePickerTheme: DatePickerThemeData(
              backgroundColor: surfaceCol,
              surfaceTintColor: Colors.transparent,
              headerBackgroundColor: isDark ? const Color(0xFF0D1813) : AppColors.lightPrimary,
              headerForegroundColor: Colors.white,
              weekdayStyle: GoogleFonts.alexandria(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: mutedColor,
              ),
              dayStyle: GoogleFonts.alexandria(fontSize: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: primaryCol,
                textStyle: GoogleFonts.alexandria(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        );
      },
    );
    if (picked != null && mounted) {
      _onDateSelected(picked);
    }
  }

  /// 1. Top Calendar Header
  Widget _buildCalendarHeader({
    required bool isDark,
    required bool isNotToday,
    required Color headerBg,
    required Color headerGradientEnd,
  }) {
    final monthYearLabel = ArabicNumbers.convert(
      DateFormat('MMMM yyyy', 'ar').format(_currentMonth),
    );

    return Container(
      decoration: BoxDecoration(
        color: headerBg,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [headerBg, headerGradientEnd],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        monthYearLabel,
                        style: GoogleFonts.alexandria(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: Colors.white.withValues(alpha: 0.85),
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isNotToday)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: AppScaleButton(
                    onTap: _selectToday,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.today_rounded,
                            size: 13,
                            color: Colors.white.withValues(alpha: 0.90),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'اليوم',
                            style: GoogleFonts.alexandria(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              AppScaleButton(
                onTap: _pickDate,
                child: Tooltip(
                  message: 'اختيار يوم من التقويم',
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                        width: 1,
                      ),
                    ),
                    child: const Icon(
                      Icons.calendar_month_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 2. Streamlined Group Report Card (View-only navigation to GroupSessionReportDetailScreen)
  Widget _buildCompactGroupReportCard(
    GroupModel group,
    _SessionSummary summary,
    String activeDayName,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final cardBg = isDark ? AppColors.darkCard : theme.cardColor;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final primaryCol = theme.colorScheme.primary;
    final warnCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final errorCol = isDark ? AppColors.darkRed : AppColors.lightRed;
    final textColor = isDark ? AppColors.darkText : AppColors.lightInk;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    final rawTime = group.timeForDay(activeDayName)?.trim() ?? '';
    final formattedTime = rawTime.isNotEmpty ? ArabicNumbers.formatTime12(rawTime) : '';

    final percent = summary.total > 0
        ? ((summary.present / summary.total) * 100).round()
        : (summary.isRecorded ? 100 : 0);

    final Color statusBg;
    final Color statusFg;
    if (!summary.isRecorded || percent == 0) {
      statusBg = mutedCol.withValues(alpha: isDark ? 0.14 : 0.09);
      statusFg = mutedCol;
    } else if (percent == 100) {
      statusBg = primaryCol.withValues(alpha: isDark ? 0.14 : 0.10);
      statusFg = primaryCol;
    } else {
      statusBg = warnCol.withValues(alpha: isDark ? 0.16 : 0.11);
      statusFg = isDark ? AppColors.darkOrange : const Color(0xFF92400E);
    }

    final statusLabel = summary.isRecorded
        ? 'تم الرصد ${ArabicNumbers.formatPercent(percent)}'
        : 'لم تسجل بعد';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder, width: 1.0),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          // IMPORTANT: Open VIEW-ONLY session report screen, DO NOT open attendance edit screen!
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => GroupSessionReportDetailScreen(
                  group: group,
                  sessionDate: _selectedDate,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Row: Group Name + Optional 12h Time (Right) & Semantic Status Badge (Left)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              group.name,
                              style: GoogleFonts.alexandria(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (formattedTime.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(
                              formattedTime,
                              style: GoogleFonts.alexandria(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: mutedCol,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        statusLabel,
                        style: GoogleFonts.alexandria(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Bottom Row: Crisp Labeled Counts + Single Trailing Chevron
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: primaryCol,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'حاضر ',
                              style: GoogleFonts.alexandria(
                                fontSize: 12,
                                color: mutedCol,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              ArabicNumbers.convert(summary.present),
                              style: GoogleFonts.alexandria(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: primaryCol,
                              ),
                            ),
                            Text(
                              '  ·  ',
                              style: GoogleFonts.alexandria(
                                fontSize: 12,
                                color: mutedCol,
                              ),
                            ),
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: summary.absent > 0
                                    ? errorCol
                                    : mutedCol.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'غائب ',
                              style: GoogleFonts.alexandria(
                                fontSize: 12,
                                color: mutedCol,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              ArabicNumbers.convert(summary.absent),
                              style: GoogleFonts.alexandria(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: summary.absent > 0 ? errorCol : textColor,
                              ),
                            ),
                            Text(
                              '  ·  ',
                              style: GoogleFonts.alexandria(
                                fontSize: 12,
                                color: mutedCol,
                              ),
                            ),
                            Text(
                              'الإجمالي ',
                              style: GoogleFonts.alexandria(
                                fontSize: 12,
                                color: mutedCol,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Text(
                              ArabicNumbers.convert(summary.total),
                              style: GoogleFonts.alexandria(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_left_rounded,
                      textDirection: TextDirection.ltr,
                      size: 20,
                      color: mutedCol,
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

  Widget _buildEmptyState(String dayName, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.event_busy_rounded,
              size: 52,
              color: isDark ? Colors.grey[700] : Colors.grey[400],
            ),
            const SizedBox(height: 12),
            Text(
              'لا توجد حصص مسجلة أو مجدولة يوم $dayName',
              style: GoogleFonts.alexandria(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'يمكنك اختيار يوم آخر من التقويم بالأعلى لمطالعة تقرير غيابه',
              style: GoogleFonts.alexandria(
                fontSize: 12,
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showGroupFilterSheet(bool isDark) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      elevation: 0,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final primaryCol = Theme.of(ctx).colorScheme.primary;
        final cardBorder = isDark ? AppColors.darkBorder : ctx.customColors.cardBorder;
        final textColor = isDark ? AppColors.darkText : AppColors.lightInk;
        final mutedColor = isDark ? AppColors.darkMuted : AppColors.lightMuted;
        final allSelected = _selectedGroupId == null;

        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.72,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: cardBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              color: primaryCol,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'تصفية تقارير المجموعات',
                                style: GoogleFonts.alexandria(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, color: mutedColor),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    minTileHeight: 50,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    tileColor: allSelected
                        ? primaryCol.withValues(alpha: isDark ? 0.14 : 0.08)
                        : Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    title: Text(
                      'جميع المجموعات',
                      style: GoogleFonts.alexandria(
                        fontSize: 14,
                        fontWeight: allSelected ? FontWeight.bold : FontWeight.w600,
                        color: allSelected ? primaryCol : textColor,
                      ),
                    ),
                    trailing: allSelected
                        ? Icon(Icons.check_rounded, color: primaryCol, size: 20)
                        : null,
                    onTap: () {
                      setState(() => _selectedGroupId = null);
                      Navigator.pop(ctx);
                    },
                  ),
                  Divider(height: 1, indent: 12, endIndent: 12, color: cardBorder),
                  const SizedBox(height: 4),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _groups.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        indent: 12,
                        endIndent: 12,
                        color: cardBorder.withValues(alpha: 0.6),
                      ),
                      itemBuilder: (_, i) {
                        final g = _groups[i];
                        final isSel = _selectedGroupId == g.id;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: ListTile(
                            minTileHeight: 50,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            tileColor: isSel
                                ? primaryCol.withValues(alpha: isDark ? 0.14 : 0.08)
                                : Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            title: Text(
                              g.name,
                              style: GoogleFonts.alexandria(
                                fontSize: 14,
                                fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                color: isSel ? primaryCol : textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: isSel
                                ? Icon(Icons.check_rounded, color: primaryCol, size: 20)
                                : null,
                            onTap: () {
                              setState(() => _selectedGroupId = g.id);
                              Navigator.pop(ctx);
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SessionSummary {
  final int present;
  final int absent;
  final int total;
  final bool isRecorded;

  const _SessionSummary({
    required this.present,
    required this.absent,
    required this.total,
    required this.isRecorded,
  });
}

/// =========================================================================
/// 2. صفحة عرض تفاصيل تقرير الحصة (عرض فقط - بدون إمكانية التعديل ولا فتح الغياب)
/// =========================================================================
class GroupSessionReportDetailScreen extends StatefulWidget {
  final GroupModel group;
  final DateTime sessionDate;

  const GroupSessionReportDetailScreen({
    super.key,
    required this.group,
    required this.sessionDate,
  });

  @override
  State<GroupSessionReportDetailScreen> createState() => _GroupSessionReportDetailScreenState();
}

class _GroupSessionReportDetailScreenState extends State<GroupSessionReportDetailScreen> {
  bool _loading = true;
  List<StudentModel> _students = [];
  Map<String, AttendanceModel> _attendanceMap = {};
  Map<String, double> _todayTxnMap = {};
  Map<String, PaymentModel> _monthlyPaymentMap = {};

  String _filter = 'all'; // 'all', 'present', 'absent', 'homework_not_done', 'unpaid'
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  final AttendanceRepository _attendanceRepo = AttendanceRepository();
  final StudentRepository _studentRepo = StudentRepository();
  final PaymentRepository _paymentRepo = PaymentRepository();

  @override
  void initState() {
    super.initState();
    _loadReportDetails();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadReportDetails() async {
    setState(() => _loading = true);
    try {
      final g = widget.group;
      final date = widget.sessionDate;

      // 1. Load students in this group
      _students = await _studentRepo.getByGroup(g.id);

      // 2. Load attendance records for this date
      final attList = await _attendanceRepo.getByGroupAndDate(g.id, date);
      _attendanceMap = {for (final a in attList) a.studentId: a};

      // 3. Load monthly payments for this group and month
      final payments = await _paymentRepo.getByGroupAndMonth(g.id, date.month, date.year);
      _monthlyPaymentMap = {for (final p in payments) p.studentId: p};

      // 4. Load transactions for this exact day (for daily payment check)
      _todayTxnMap = await _paymentRepo.getDailyPositivePaidByStudent(
        groupId: g.id,
        date: date,
      );
    } catch (e, stack) {
      AppLogger.e('Failed to load today transactions in attendance report',
          tag: 'AttendanceReports', error: e, stackTrace: stack);
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryCol = theme.colorScheme.primary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final cardBg = isDark ? AppColors.darkCard : theme.cardColor;
    final errorCol = isDark ? AppColors.darkRed : AppColors.lightRed;
    final warnCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final slateCol = isDark ? AppColors.darkText : const Color(0xFF334155);
    final appBarFg = isDark ? AppColors.darkText : Colors.white;
    final g = widget.group;
    final isPerSession = g.paymentMode == 'per_session';

    // Calculate session totals
    final totalCount = _students.length;
    int presentCount = 0;
    int absentCount = 0;
    int homeworkDoneCount = 0;
    int paidTodayOrMonthCount = 0;

    for (final s in _students) {
      final att = _attendanceMap[s.id];
      if (att != null) {
        if (att.status == AttendanceStatus.absent) {
          absentCount++;
        } else {
          presentCount++;
        }
        if (att.homeworkDone || att.homeworkStatus == 'done') {
          homeworkDoneCount++;
        }
      }

      // Check payment
      if (s.isExempt) {
        paidTodayOrMonthCount++;
      } else if (isPerSession) {
        if ((_todayTxnMap[s.id] ?? 0) > 0) {
          paidTodayOrMonthCount++;
        }
      } else {
        final p = _monthlyPaymentMap[s.id];
        final due = s.calculateDueAmount(g.monthlyPrice);
        if (p?.type == PaymentType.full || (p?.amount ?? 0) >= due) {
          paidTodayOrMonthCount++;
        }
      }
    }

    // Filter students
    final filteredStudents = _students.where((s) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!s.name.toLowerCase().contains(q) && !s.phone.contains(q)) return false;
      }
      final att = _attendanceMap[s.id];
      final isAbsent = att?.status == AttendanceStatus.absent;
      final isPresent = att != null && att.status != AttendanceStatus.absent;

      switch (_filter) {
        case 'present':
          return isPresent;
        case 'absent':
          return isAbsent;
        case 'homework_not_done':
          return att != null && (att.homeworkStatus == 'notDone' || (!att.homeworkDone && att.homeworkStatus != 'done'));
        case 'unpaid':
          if (s.isExempt) return false;
          if (isPerSession) {
            return (_todayTxnMap[s.id] ?? 0) <= 0;
          } else {
            final p = _monthlyPaymentMap[s.id];
            final due = s.calculateDueAmount(g.monthlyPrice);
            return (p?.amount ?? 0) < due;
          }
        default:
          return true;
      }
    }).toList();

    final formattedHeaderDate = ArabicNumbers.convert(
      '${AppDateUtils.arabicDayName(widget.sessionDate)}، ${widget.sessionDate.day} ${AppDateUtils.arabicMonthName(widget.sessionDate.month)} ${widget.sessionDate.year}',
    );

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        leading: BackButton(color: appBarFg),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'تقرير حضور: ${g.name}',
              style: GoogleFonts.alexandria(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: appBarFg,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              formattedHeaderDate,
              style: GoogleFonts.alexandria(
                fontSize: 12,
                color: appBarFg.withValues(alpha: 0.82),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Top Stats, Search & Filter Chips
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Column(
                      children: [
                        // 4-Column Stats Summary Card
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: cardBorder),
                          ),
                          child: Row(
                            children: [
                              Expanded(child: _buildStatItem('حاضر', presentCount, primaryCol, isDark)),
                              _buildStatDivider(cardBorder),
                              Expanded(child: _buildStatItem('غائب', absentCount, errorCol, isDark)),
                              _buildStatDivider(cardBorder),
                              Expanded(child: _buildStatItem('الواجب', homeworkDoneCount, slateCol, isDark)),
                              _buildStatDivider(cardBorder),
                              Expanded(
                                child: _buildStatItem(
                                  isPerSession ? 'سدد اليوم' : 'سدد الشهر',
                                  paidTodayOrMonthCount,
                                  warnCol,
                                  isDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Search Field
                        TextField(
                          controller: _searchController,
                          textDirection: TextDirection.rtl,
                          style: GoogleFonts.alexandria(
                            fontSize: 13,
                            color: isDark ? AppColors.darkText : AppColors.lightInk,
                          ),
                          decoration: InputDecoration(
                            hintText: 'بحث باسم الطالب أو الهاتف...',
                            hintStyle: GoogleFonts.alexandria(fontSize: 12.5, color: mutedCol),
                            prefixIcon: Icon(Icons.search_rounded, size: 19, color: mutedCol),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: Icon(Icons.clear_rounded, size: 18, color: mutedCol),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: cardBg,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: cardBorder),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: cardBorder),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: primaryCol, width: 1.5),
                            ),
                          ),
                          onChanged: (val) => setState(() => _searchQuery = val),
                        ),
                        const SizedBox(height: 10),

                        // Filter Chips (Strict Eastern Arabic Numerals + Calm Primary Semantics)
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: [
                              _buildFilterChip(
                                'all',
                                'الكل (${ArabicNumbers.convert(totalCount)})',
                                isDark,
                                primaryCol,
                                cardBorder,
                              ),
                              _buildFilterChip(
                                'present',
                                'حاضر (${ArabicNumbers.convert(presentCount)})',
                                isDark,
                                primaryCol,
                                cardBorder,
                              ),
                              _buildFilterChip(
                                'absent',
                                'غائب (${ArabicNumbers.convert(absentCount)})',
                                isDark,
                                primaryCol,
                                cardBorder,
                              ),
                              _buildFilterChip(
                                'homework_not_done',
                                'لم يسلم الواجب',
                                isDark,
                                primaryCol,
                                cardBorder,
                              ),
                              _buildFilterChip(
                                'unpaid',
                                'غير مسدد',
                                isDark,
                                primaryCol,
                                cardBorder,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Student Cards List (عرض فقط)
                filteredStudents.isEmpty
                    ? SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Text(
                            'لا يوجد طلاب مطابقين للبحث أو الفلتر',
                            style: GoogleFonts.alexandria(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: mutedCol,
                            ),
                          ),
                        ),
                      )
                    : SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (ctx, i) {
                              final student = filteredStudents[i];
                              final att = _attendanceMap[student.id];
                              return _buildStudentInspectionCard(
                                student: student,
                                attendance: att,
                                group: g,
                                isPerSession: isPerSession,
                                isDark: isDark,
                              );
                            },
                            childCount: filteredStudents.length,
                          ),
                        ),
                      ),
              ],
            ),
    );
  }

  Widget _buildStatItem(String label, int value, Color color, bool isDark) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          ArabicNumbers.convert(value),
          style: GoogleFonts.alexandria(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            height: 1.2,
            color: color,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: GoogleFonts.alexandria(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildStatDivider(Color borderColor) {
    return Container(
      width: 1,
      height: 30,
      color: borderColor,
    );
  }

  Widget _buildFilterChip(
    String key,
    String label,
    bool isDark,
    Color primaryCol,
    Color cardBorder,
  ) {
    final isSel = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: InkWell(
        onTap: () => setState(() => _filter = key),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: isSel
                ? primaryCol.withValues(alpha: isDark ? 0.16 : 0.10)
                : (isDark ? AppColors.darkCard : Theme.of(context).cardColor),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSel ? primaryCol : cardBorder,
              width: 1.0,
            ),
          ),
          child: Text(
            label,
            style: GoogleFonts.alexandria(
              fontSize: 11.5,
              fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
              color: isSel ? primaryCol : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
            ),
          ),
        ),
      ),
    );
  }

  /// Detailed Student Card (Strictly READ-ONLY View, Emoji-Free & Semantic)
  Widget _buildStudentInspectionCard({
    required StudentModel student,
    required AttendanceModel? attendance,
    required GroupModel group,
    required bool isPerSession,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final primaryCol = theme.colorScheme.primary;
    final errorCol = isDark ? AppColors.darkRed : AppColors.lightRed;
    final warnCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final textCol = isDark ? AppColors.darkText : AppColors.lightInk;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final cardBg = isDark ? AppColors.darkCard : theme.cardColor;
    final neutralBg = theme.colorScheme.onSurface.withValues(alpha: 0.06);

    final hasAtt = attendance != null;
    final isPresent = hasAtt && attendance.status != AttendanceStatus.absent;
    final isAbsent = hasAtt && attendance.status == AttendanceStatus.absent;

    // 1. Attendance Status Pill & Leading Avatar Semantics
    final Color statusBg;
    final Color statusFg;
    final String statusLabel;
    if (isPresent) {
      statusBg = primaryCol.withValues(alpha: isDark ? 0.16 : 0.10);
      statusFg = primaryCol;
      statusLabel = 'حاضر';
    } else if (isAbsent) {
      statusBg = errorCol.withValues(alpha: isDark ? 0.16 : 0.10);
      statusFg = isDark ? AppColors.darkRed : const Color(0xFFB43222);
      statusLabel = 'غائب';
    } else {
      statusBg = neutralBg;
      statusFg = mutedCol;
      statusLabel = 'غير مسجل';
    }

    // 2. Score / Recitation Semantic Evaluation (No parentheses)
    final double? score = attendance?.recitationPoints ?? attendance?.examScore;
    final String rating = attendance?.recitationRating ?? 'none';
    final String? normRating = rating == 'none' ? null : rating.trim();
    final List<String> scoreParts = [];
    if (normRating != null && normRating.isNotEmpty) {
      scoreParts.add(normRating);
    }
    if (score != null) {
      final scoreStr = score == score.roundToDouble()
          ? ArabicNumbers.convert(score.toInt())
          : ArabicNumbers.convert(score);
      scoreParts.add('$scoreStr/${ArabicNumbers.convert(10)}');
    }
    final bool hasScore = scoreParts.isNotEmpty;
    final String scoreLabel = hasScore
        ? 'الدرجة: ${scoreParts.join(' · ')}'
        : 'الدرجة: بدون تقييم';

    final Color scoreBg;
    final Color scoreFg;
    if (!hasScore) {
      scoreBg = neutralBg;
      scoreFg = mutedCol;
    } else if (normRating == 'ضعيف' || (normRating == null && score != null && score < 5)) {
      scoreBg = errorCol.withValues(alpha: isDark ? 0.14 : 0.09);
      scoreFg = isDark ? AppColors.darkRed : const Color(0xFFB43222);
    } else if (normRating == 'متوسط' ||
        normRating == 'مقبول' ||
        (normRating == null && score != null && score < 7)) {
      scoreBg = warnCol.withValues(alpha: isDark ? 0.14 : 0.10);
      scoreFg = isDark ? AppColors.darkOrange : const Color(0xFF92400E);
    } else {
      scoreBg = primaryCol.withValues(alpha: isDark ? 0.14 : 0.09);
      scoreFg = primaryCol;
    }

    // 3. Homework Evaluation (No emojis)
    final String hwStatus = attendance?.homeworkStatus ?? 'none';
    final bool hwDone = attendance?.homeworkDone ?? false;
    final String hwLabel;
    final Color hwBg;
    final Color hwFg;
    final IconData hwIcon;
    if (hwStatus == 'done' || hwDone) {
      hwLabel = 'الواجب: مكتمل';
      hwBg = primaryCol.withValues(alpha: isDark ? 0.14 : 0.09);
      hwFg = primaryCol;
      hwIcon = Icons.task_alt_rounded;
    } else if (hwStatus == 'partial') {
      hwLabel = 'واجب جزئي';
      hwBg = warnCol.withValues(alpha: isDark ? 0.14 : 0.10);
      hwFg = isDark ? AppColors.darkOrange : const Color(0xFF92400E);
      hwIcon = Icons.assignment_late_outlined;
    } else if (hwStatus == 'notDone') {
      hwLabel = 'الواجب: لم يسلم';
      hwBg = errorCol.withValues(alpha: isDark ? 0.14 : 0.09);
      hwFg = isDark ? AppColors.darkRed : const Color(0xFFB43222);
      hwIcon = Icons.assignment_late_outlined;
    } else {
      hwLabel = 'الواجب: غير مسجل';
      hwBg = neutralBg;
      hwFg = mutedCol;
      hwIcon = Icons.assignment_outlined;
    }

    // 4. Payment Strip Semantics (No emojis; calm neutral if unpaid & not present)
    final bool isExempt = student.isExempt;
    final String paymentPillText;
    final Color paymentBg;
    final Color paymentBorder;
    final Color paymentFg;
    final IconData paymentIcon;

    if (isExempt) {
      paymentPillText = 'إعفاء كامل';
      paymentBg = warnCol.withValues(alpha: isDark ? 0.14 : 0.08);
      paymentBorder = warnCol.withValues(alpha: 0.22);
      paymentFg = isDark ? AppColors.darkOrange : const Color(0xFF92400E);
      paymentIcon = Icons.verified_user_outlined;
    } else if (isPerSession) {
      final double paidToday = _todayTxnMap[student.id] ?? 0.0;
      if (paidToday > 0) {
        paymentPillText = 'سدد اليوم (${ArabicNumbers.formatCurrency(paidToday)})';
        paymentBg = primaryCol.withValues(alpha: isDark ? 0.14 : 0.08);
        paymentBorder = primaryCol.withValues(alpha: 0.22);
        paymentFg = primaryCol;
        paymentIcon = Icons.check_circle_outline_rounded;
      } else {
        paymentPillText = 'لم يسدد اليوم';
        paymentIcon = Icons.payments_outlined;
        if (isPresent) {
          paymentBg = errorCol.withValues(alpha: isDark ? 0.14 : 0.08);
          paymentBorder = errorCol.withValues(alpha: 0.22);
          paymentFg = isDark ? AppColors.darkRed : const Color(0xFFB43222);
        } else {
          paymentBg = neutralBg;
          paymentBorder = cardBorder;
          paymentFg = mutedCol;
        }
      }
    } else {
      final p = _monthlyPaymentMap[student.id];
      final due = student.calculateDueAmount(group.monthlyPrice);
      final paid = p?.amount ?? 0.0;
      if (p?.type == PaymentType.full || paid >= due) {
        paymentPillText = 'دفع الشهر (${ArabicNumbers.formatCurrency(paid)})';
        paymentBg = primaryCol.withValues(alpha: isDark ? 0.14 : 0.08);
        paymentBorder = primaryCol.withValues(alpha: 0.22);
        paymentFg = primaryCol;
        paymentIcon = Icons.check_circle_outline_rounded;
      } else if (paid > 0) {
        paymentPillText =
            'دفع جزئي (${ArabicNumbers.convert(paid.toInt())}/${ArabicNumbers.formatCurrency(due)})';
        paymentBg = warnCol.withValues(alpha: isDark ? 0.14 : 0.09);
        paymentBorder = warnCol.withValues(alpha: 0.22);
        paymentFg = isDark ? AppColors.darkOrange : const Color(0xFF92400E);
        paymentIcon = Icons.payments_outlined;
      } else {
        paymentPillText = 'غير مسدد للشهر';
        paymentIcon = Icons.payments_outlined;
        if (isPresent) {
          paymentBg = errorCol.withValues(alpha: isDark ? 0.14 : 0.08);
          paymentBorder = errorCol.withValues(alpha: 0.22);
          paymentFg = isDark ? AppColors.darkRed : const Color(0xFFB43222);
        } else {
          paymentBg = neutralBg;
          paymentBorder = cardBorder;
          paymentFg = mutedCol;
        }
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAbsent ? errorCol.withValues(alpha: 0.30) : cardBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Student Name + Calm Semantic Attendance Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: statusBg,
                      child: Text(
                        student.name.isNotEmpty ? student.name[0] : 'ط',
                        style: GoogleFonts.alexandria(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: statusFg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        student.name,
                        style: GoogleFonts.alexandria(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: textCol,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  statusLabel,
                  style: GoogleFonts.alexandria(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Divider(height: 1, color: cardBorder.withValues(alpha: 0.7)),
          const SizedBox(height: 9),

          // Row 2: Score Tile + Homework Tile
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: scoreBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.stars_rounded, size: 15, color: scoreFg),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          scoreLabel,
                          style: GoogleFonts.alexandria(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: scoreFg,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: hwBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(hwIcon, size: 15, color: hwFg),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          hwLabel,
                          style: GoogleFonts.alexandria(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: hwFg,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),

          // Row 3: Calm Payment Strip
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: paymentBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: paymentBorder, width: 0.8),
            ),
            child: Row(
              children: [
                Icon(paymentIcon, size: 16, color: paymentFg),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    paymentPillText,
                    style: GoogleFonts.alexandria(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: paymentFg,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  isPerSession ? 'نظام الحصة' : 'نظام شهري',
                  style: GoogleFonts.alexandria(
                    fontSize: 10.5,
                    color: mutedCol,
                  ),
                ),
              ],
            ),
          ),

          // Optional Note
          if (attendance != null && attendance.note.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor.withValues(alpha: isDark ? 0.45 : 0.65),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: cardBorder, width: 0.6),
              ),
              child: Row(
                children: [
                  Icon(Icons.note_alt_outlined, size: 14, color: mutedCol),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'ملاحظة: ${attendance.note}',
                      style: GoogleFonts.alexandria(
                        fontSize: 11,
                        color: mutedCol,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
