import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/utils/date_helper.dart';
import '../../../core/widgets/app_scale_button.dart';
import '../../../data/models/group_model.dart';
import '../../groups/widgets/cancel_session_sheet.dart';
import '../attendance_provider.dart';

class SessionPickerBottomSheet extends StatefulWidget {
  final GroupModel group;
  final DateTime selectedDate;
  final Function(DateTime newDate) onDateSelected;
  final VoidCallback? onMarkAllPresent;
  final VoidCallback? onMarkAllHomework;
  final VoidCallback onExportPdf;
  final VoidCallback onOpenAbsenteesSheet;
  final VoidCallback? onOpenSessionPayment;
  final bool hasUnsavedChanges;
  final Future<bool> Function()? onSaveBeforeSwitch;
  final Map<String, SessionDateInfo>? monthSessionsMap;
  final VoidCallback? onSessionCancelled;
  final int absentCount;

  const SessionPickerBottomSheet({
    super.key,
    required this.group,
    required this.selectedDate,
    required this.onDateSelected,
    this.onMarkAllPresent,
    this.onMarkAllHomework,
    required this.onExportPdf,
    required this.onOpenAbsenteesSheet,
    this.onOpenSessionPayment,
    this.hasUnsavedChanges = false,
    this.onSaveBeforeSwitch,
    this.monthSessionsMap,
    this.onSessionCancelled,
    this.absentCount = 0,
  });

  static Future<void> show(
    BuildContext context, {
    required GroupModel group,
    required DateTime selectedDate,
    required Function(DateTime newDate) onDateSelected,
    VoidCallback? onMarkAllPresent,
    VoidCallback? onMarkAllHomework,
    required VoidCallback onExportPdf,
    required VoidCallback onOpenAbsenteesSheet,
    VoidCallback? onOpenSessionPayment,
    bool hasUnsavedChanges = false,
    Future<bool> Function()? onSaveBeforeSwitch,
    Map<String, SessionDateInfo>? monthSessionsMap,
    VoidCallback? onSessionCancelled,
    int absentCount = 0,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SessionPickerBottomSheet(
        group: group,
        selectedDate: selectedDate,
        onDateSelected: onDateSelected,
        onMarkAllPresent: onMarkAllPresent,
        onMarkAllHomework: onMarkAllHomework,
        onExportPdf: onExportPdf,
        onOpenAbsenteesSheet: onOpenAbsenteesSheet,
        onOpenSessionPayment: onOpenSessionPayment,
        hasUnsavedChanges: hasUnsavedChanges,
        onSaveBeforeSwitch: onSaveBeforeSwitch,
        monthSessionsMap: monthSessionsMap,
        onSessionCancelled: onSessionCancelled,
        absentCount: absentCount,
      ),
    );
  }

  @override
  State<SessionPickerBottomSheet> createState() => _SessionPickerBottomSheetState();
}

class _SessionPickerBottomSheetState extends State<SessionPickerBottomSheet> {
  late DateTime _currentDate;
  late int _selectedYear;
  late int _selectedMonth;
  final ScrollController _scrollController = ScrollController();

  final List<String> _arabicMonths = const [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  @override
  void initState() {
    super.initState();
    _currentDate = widget.selectedDate;
    _selectedYear = widget.selectedDate.year;
    _selectedMonth = widget.selectedDate.month;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToDate(_currentDate, isInitial: true);
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _getDayName(DateTime date) {
    return AppDateUtils.arabicDayName(date);
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return AppDateUtils.isSameDay(a, b);
  }

  String _formatDateKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  List<DateTime> _computeSessionDates() {
    final List<DateTime> sessionDates = [];
    final daysInMonth = DateTime(_selectedYear, _selectedMonth + 1, 0).day;
    final scheduledDayNames = widget.group.days.map((d) => d.day.trim()).toSet();

    for (int day = 1; day <= daysInMonth; day++) {
      final d = DateTime(_selectedYear, _selectedMonth, day);
      final dayName = _getDayName(d);
      if (scheduledDayNames.contains(dayName)) {
        sessionDates.add(d);
      }
    }

    // Include any sessions recorded in the database for this month (e.g. extra sessions)
    if (widget.monthSessionsMap != null) {
      for (final sessionInfo in widget.monthSessionsMap!.values) {
        if (sessionInfo.date.year == _selectedYear && sessionInfo.date.month == _selectedMonth) {
          if (!sessionDates.any((d) => _isSameDay(d, sessionInfo.date))) {
            sessionDates.add(sessionInfo.date);
          }
        }
      }
    }

    // Always include currently selected date if in this month
    if (_currentDate.year == _selectedYear && _currentDate.month == _selectedMonth) {
      if (!sessionDates.any((d) => _isSameDay(d, _currentDate))) {
        sessionDates.add(_currentDate);
      }
    }

    sessionDates.sort((a, b) => a.compareTo(b));
    return sessionDates;
  }

  void _scrollToDate(DateTime targetDate, {bool isInitial = false}) {
    if (!mounted || !_scrollController.hasClients) return;
    final sessionDates = _computeSessionDates();
    final index = sessionDates.indexWhere((d) => _isSameDay(d, targetDate));
    if (index != -1) {
      final screenWidth = MediaQuery.of(context).size.width;
      // Item width is 86 + 8 separator = 94
      final itemOffset = index * 94.0;
      final targetOffset = (itemOffset - (screenWidth / 2) + 47.0)
          .clamp(0.0, _scrollController.position.maxScrollExtent);

      if (isInitial) {
        _scrollController.jumpTo(targetOffset);
      } else {
        _scrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  Future<void> _handleDateSelection(DateTime newDate) async {
    if (_isSameDay(newDate, _currentDate)) return;

    if (widget.hasUnsavedChanges) {
      final canProceed = await _showUnsavedConfirmationDialog();
      if (!canProceed) return;
    }

    HapticFeedback.selectionClick();
    _onDatePicked(newDate);
    _scrollToDate(newDate);
  }

  Future<bool> _showUnsavedConfirmationDialog() async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final errorColor = isDark ? AppColors.darkRed : AppColors.lightRed;
        final warnColor = isDark ? AppColors.darkOrange : AppColors.lightOrange;
        final mutedColor = isDark ? AppColors.darkMuted : AppColors.lightMuted;

        return AlertDialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: warnColor.withValues(alpha: isDark ? 0.16 : 0.12),
                ),
                alignment: Alignment.center,
                child: Icon(Icons.warning_amber_rounded, color: warnColor, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'تعديلات غير محفوظة',
                  style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            'لديك تعديلات لم تُحفظ بعد في هذه الحصة، تحب تحفظها قبل الانتقال؟',
            style: GoogleFonts.alexandria(fontSize: 13, height: 1.5, color: mutedColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: Text(
                'إلغاء',
                style: GoogleFonts.alexandria(fontWeight: FontWeight.w600, color: mutedColor),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'discard'),
              child: Text(
                'تجاهل التعديلات',
                style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, color: errorColor),
              ),
            ),
            if (widget.onSaveBeforeSwitch != null)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => Navigator.pop(ctx, 'save'),
                child: Text(
                  'حفظ ثم انتقال',
                  style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
                ),
              ),
          ],
        );
      },
    );

    if (result == 'save' && widget.onSaveBeforeSwitch != null) {
      final saved = await widget.onSaveBeforeSwitch!();
      return saved;
    } else if (result == 'discard') {
      return true;
    }
    return false;
  }

  void _onDatePicked(DateTime newDate) {
    setState(() {
      _currentDate = newDate;
      _selectedYear = newDate.year;
      _selectedMonth = newDate.month;
    });
    widget.onDateSelected(newDate);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryCol = theme.colorScheme.primary;
    final onPrimaryCol = theme.colorScheme.onPrimary;
    final errorCol = isDark ? AppColors.darkRed : AppColors.lightRed;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final cardBg = theme.cardColor;

    final sessionDates = _computeSessionDates();
    final now = DateTime.now();
    final isCurrentToday = _isSameDay(_currentDate, now);

    final activeDateKey = _formatDateKey(_currentDate);
    final effectiveAbsentCount = _isSameDay(_currentDate, widget.selectedDate)
        ? widget.absentCount
        : (widget.monthSessionsMap?[activeDateKey]?.absentCount ?? 0);

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: cardBorder, width: 1.0),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cardBorder.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Sheet Header: Title + Subtitle (Eastern Arabic) & Close Button
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.event_note_rounded, color: primaryCol, size: 20),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'تحديد الحصة وإعداداتها',
                                  style: GoogleFonts.changa(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? AppColors.darkText : AppColors.ink,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${ArabicNumbers.convert(widget.group.name)} · ${ArabicNumbers.convert(AppDateUtils.formatArabicDate(_currentDate))}',
                            style: GoogleFonts.alexandria(
                              fontSize: 11.5,
                              color: mutedCol,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      color: mutedCol,
                      tooltip: 'إغلاق',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Unified Navigation Bar: Month Dropdown + Calm Primary Tonal "اليوم" Button
                Row(
                  children: [
                    // Month Dropdown
                    Expanded(
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurface
                              : theme.scaffoldBackgroundColor.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: cardBorder, width: 1.0),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _selectedMonth,
                            isExpanded: true,
                            dropdownColor: cardBg,
                            icon: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: primaryCol),
                            style: GoogleFonts.changa(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: primaryCol,
                            ),
                            items: List.generate(12, (index) {
                              final mIndex = index + 1;
                              return DropdownMenuItem<int>(
                                value: mIndex,
                                child: Text('${_arabicMonths[index]} ${ArabicNumbers.convert(_selectedYear)}'),
                              );
                            }),
                            onChanged: (newMonth) async {
                              if (newMonth != null && newMonth != _selectedMonth) {
                                final newTargetDate = DateTime(_selectedYear, newMonth, 1);
                                if (widget.hasUnsavedChanges) {
                                  final canProceed = await _showUnsavedConfirmationDialog();
                                  if (!canProceed) return;
                                }
                                setState(() => _selectedMonth = newMonth);
                                _onDatePicked(newTargetDate);
                                _scrollToDate(newTargetDate);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Calm Primary Tonal "اليوم" Button (no neon borders)
                    AppScaleButton(
                      enableHaptics: false,
                      onTap: () => _handleDateSelection(DateTime.now()),
                      child: Container(
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: primaryCol.withValues(
                            alpha: isCurrentToday ? (isDark ? 0.18 : 0.12) : (isDark ? 0.12 : 0.08),
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.today_rounded, size: 16, color: primaryCol),
                            const SizedBox(width: 5),
                            Text(
                              'اليوم',
                              style: GoogleFonts.alexandria(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: primaryCol,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Horizontal Session Strip
                if (sessionDates.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurface
                          : theme.scaffoldBackgroundColor.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        'لا توجد حصص مجدولة لهذه المجموعة في هذا الشهر',
                        style: GoogleFonts.alexandria(fontSize: 12, color: mutedCol),
                      ),
                    ),
                  )
                else
                  SizedBox(
                    height: 96.0 *
                        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.45),
                    child: ListView.separated(
                      controller: _scrollController,
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: sessionDates.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final date = sessionDates[idx];
                        final isSelected = _isSameDay(date, _currentDate);
                        final isToday = _isSameDay(date, now);
                        final dayName = _getDayName(date);

                        final dateKey = _formatDateKey(date);
                        final sessionInfo = widget.monthSessionsMap?[dateKey];
                        final isCancelled = sessionInfo?.isCancelled == true;
                        final isRecorded = sessionInfo?.isRecorded == true;

                        final pillBg = isSelected
                            ? primaryCol
                            : (isCancelled
                                ? errorCol.withValues(alpha: isDark ? 0.14 : 0.08)
                                : (isToday
                                    ? primaryCol.withValues(alpha: isDark ? 0.14 : 0.08)
                                    : (isDark
                                        ? AppColors.darkSurface
                                        : theme.scaffoldBackgroundColor.withValues(alpha: 0.65))));

                        final pillBorder = isSelected
                            ? primaryCol
                            : (isCancelled
                                ? errorCol.withValues(alpha: 0.45)
                                : (isToday
                                    ? primaryCol.withValues(alpha: 0.45)
                                    : cardBorder));

                        final labelColor = isSelected
                            ? onPrimaryCol.withValues(alpha: 0.92)
                            : (isCancelled
                                ? errorCol
                                : (isToday ? primaryCol : mutedCol));

                        final dayColor = isSelected
                            ? onPrimaryCol
                            : (isCancelled
                                ? errorCol
                                : (isToday ? primaryCol : (isDark ? AppColors.darkText : AppColors.ink)));

                        final dateColor = isSelected
                            ? onPrimaryCol
                            : (isCancelled
                                ? errorCol
                                : (isToday ? primaryCol : (isDark ? AppColors.darkPrimary : AppColors.primary)));

                        final recordedColor = isSelected
                            ? onPrimaryCol.withValues(alpha: 0.92)
                            : (isDark ? AppColors.darkPrimary.withValues(alpha: 0.85) : AppColors.lightSecondary);

                        return AppScaleButton(
                          enableHaptics: false,
                          onTap: () => _handleDateSelection(date),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 86,
                            padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                            decoration: BoxDecoration(
                              color: pillBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: pillBorder,
                                width: isSelected || isToday || isCancelled ? 1.4 : 1.0,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: primaryCol.withValues(alpha: 0.22),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // رقم الحصة / شارة الإلغاء
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? onPrimaryCol.withValues(alpha: 0.16)
                                        : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isCancelled
                                        ? 'اتلغت'
                                        : 'حصة ${ArabicNumbers.convert(idx + 1)}',
                                    style: GoogleFonts.changa(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: labelColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                // اليوم
                                Text(
                                  dayName,
                                  style: GoogleFonts.alexandria(
                                    fontSize: 11.5,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                    color: dayColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 1),
                                // التاريخ (يوم / شهر)
                                Text(
                                  '${ArabicNumbers.convert(date.day)} / ${ArabicNumbers.convert(date.month)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.changa(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: dateColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                // حالة الرصد (هادئة بدون ألوان نيون)
                                if (isCancelled)
                                  Icon(Icons.event_busy_rounded, size: 12, color: isSelected ? onPrimaryCol : errorCol)
                                else if (isRecorded)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline_rounded,
                                        size: 12,
                                        color: recordedColor,
                                      ),
                                      const SizedBox(width: 3),
                                      Flexible(
                                        child: Text(
                                          'مسجلة',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.alexandria(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w600,
                                            color: recordedColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                else if (isToday)
                                  Text(
                                    'اليوم',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.alexandria(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected ? onPrimaryCol : primaryCol,
                                    ),
                                  )
                                else
                                  const SizedBox(height: 12),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                const SizedBox(height: 16),

                // قسم أدوات وإعدادات الحصة
                Row(
                  children: [
                    Icon(Icons.tune_rounded, size: 16, color: primaryCol),
                    const SizedBox(width: 6),
                    Text(
                      'أدوات وإعدادات الحصة',
                      style: GoogleFonts.changa(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.ink,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Clean Grouped Vertical Action List (Single subtle bordered container + 1px dividers)
                Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurface
                        : theme.scaffoldBackgroundColor.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: cardBorder, width: 1.0),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.group.isPerSession && widget.onOpenSessionPayment != null) ...[
                        _buildSheetActionRow(
                          icon: Icons.payments_outlined,
                          iconColor: primaryCol,
                          iconBgColor: primaryCol.withValues(alpha: isDark ? 0.14 : 0.10),
                          title: 'تحصيل الحصة',
                          trailingText: widget.group.effectiveSessionRate > 0
                              ? '${ArabicNumbers.formatCurrency(widget.group.effectiveSessionRate)} / طالب'
                              : null,
                          trailingBadgeColor: primaryCol,
                          mutedColor: mutedCol,
                          isDark: isDark,
                          onTap: () {
                            Navigator.pop(context);
                            widget.onOpenSessionPayment!();
                          },
                        ),
                        Divider(height: 1, thickness: 1, color: cardBorder.withValues(alpha: 0.7)),
                      ],

                      // 1. واتساب الغائبين
                      _buildSheetActionRow(
                        icon: Icons.chat_bubble_outline_rounded,
                        iconColor: primaryCol,
                        iconBgColor: primaryCol.withValues(alpha: isDark ? 0.14 : 0.10),
                        title: 'واتساب الغائبين',
                        trailingText: effectiveAbsentCount > 0
                            ? '${ArabicNumbers.convert(effectiveAbsentCount)} غائب'
                            : 'لا يوجد غائبون',
                        trailingBadgeColor: effectiveAbsentCount > 0 ? errorCol : null,
                        disabled: effectiveAbsentCount == 0,
                        mutedColor: mutedCol,
                        isDark: isDark,
                        onTap: effectiveAbsentCount == 0
                            ? null
                            : () {
                                Navigator.pop(context);
                                widget.onOpenAbsenteesSheet();
                              },
                      ),
                      Divider(height: 1, thickness: 1, color: cardBorder.withValues(alpha: 0.7)),

                      // 2. تصدير تقرير الحصة (PDF)
                      _buildSheetActionRow(
                        icon: Icons.picture_as_pdf_outlined,
                        iconColor: primaryCol,
                        iconBgColor: primaryCol.withValues(alpha: isDark ? 0.14 : 0.08),
                        title: 'تصدير تقرير الحصة (PDF)',
                        mutedColor: mutedCol,
                        isDark: isDark,
                        onTap: () {
                          Navigator.pop(context);
                          widget.onExportPdf();
                        },
                      ),
                      Divider(height: 1, thickness: 1, color: cardBorder.withValues(alpha: 0.7)),

                      // 3. إلغاء الحصة
                      _buildSheetActionRow(
                        icon: Icons.event_busy_rounded,
                        iconColor: errorCol,
                        iconBgColor: errorCol.withValues(alpha: isDark ? 0.14 : 0.09),
                        title: 'إلغاء الحصة',
                        titleColor: errorCol,
                        mutedColor: mutedCol,
                        isDark: isDark,
                        onTap: () async {
                          final rootCtx = Navigator.of(context).context;
                          Navigator.pop(context);
                          final cancelled = await CancelSessionSheet.show(
                            rootCtx,
                            group: widget.group,
                            initialDate: _currentDate,
                          );
                          if (cancelled == true) {
                            widget.onSessionCancelled?.call();
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSheetActionRow({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    Color? titleColor,
    String? trailingText,
    Color? trailingBadgeColor,
    bool disabled = false,
    required Color mutedColor,
    required bool isDark,
    required VoidCallback? onTap,
  }) {
    final effectiveTitleColor =
        titleColor ?? (isDark ? AppColors.darkText : AppColors.ink);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: disabled ? null : onTap,
        child: Opacity(
          opacity: disabled ? 0.50 : 1.0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 18, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.alexandria(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: effectiveTitleColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (trailingText != null) ...[
                  const SizedBox(width: 8),
                  if (trailingBadgeColor != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: trailingBadgeColor.withValues(alpha: isDark ? 0.14 : 0.09),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        trailingText,
                        style: GoogleFonts.alexandria(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: trailingBadgeColor,
                        ),
                      ),
                    )
                  else
                    Text(
                      trailingText,
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        color: mutedColor,
                      ),
                    ),
                ],
                if (!disabled) ...[
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_left_rounded,
                    size: 20,
                    color: (titleColor ?? mutedColor).withValues(alpha: 0.75),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
