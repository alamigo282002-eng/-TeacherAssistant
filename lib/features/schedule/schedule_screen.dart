import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/models/group_model.dart';
import '../../data/repositories/attendance_repository.dart';
import '../attendance/attendance_screen.dart';
import '../groups/add_edit_group_screen.dart';
import '../groups/group_profile_screen.dart';
import '../groups/groups_provider.dart';
import '../groups/widgets/cancel_session_sheet.dart';
import '../settings/settings_provider.dart';
import '../students/add_edit_student_screen.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen>
    with AutomaticKeepAliveClientMixin {
  DateTime _selectedDate = DateTime.now();
  DateTime _currentMonth = DateTime.now();
  bool _isMonthExpanded = false;

  // Filter state (null = All Groups / كل المجموعات)
  String? _selectedGroupId;
  final Set<String> _preparedGroupIdsToday = {};
  final Set<String> _cancelledGroupIdsToday = {};
  final AttendanceRepository _attendanceRepo = AttendanceRepository();

  // Realtime ticker for current active status
  Timer? _timeTicker;
  DateTime _now = DateTime.now();
  bool _isTickerEnabled = true;

  // Slide direction for smooth week animations (+1: next, -1: prev, 0: tap)
  double _weekSlideDirection = 0.0;

  static const List<String> _arabicDayShortNames = [
    'سبت',
    'أحد',
    'اثنين',
    'ثلاثاء',
    'أربعاء',
    'خميس',
    'جمعة',
  ];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = now;
    _currentMonth = DateTime(now.year, now.month, 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GroupsProvider>().loadGroups();
      _loadPreparedStatus();
    });

    _timeTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted || !_isTickerEnabled) return;
      final now = DateTime.now();
      if (!DateUtils.isSameDay(_selectedDate, now)) return;
      setState(() => _now = now);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isTickerEnabled = TickerMode.valuesOf(context).enabled;
    if (_isTickerEnabled) {
      final now = DateTime.now();
      if (DateUtils.isSameDay(_selectedDate, now)) {
        _now = now;
      }
    }
  }

  @override
  void dispose() {
    _timeTicker?.cancel();
    super.dispose();
  }

  void _selectToday() {
    final now = DateTime.now();
    setState(() {
      _weekSlideDirection = 0.0;
      _now = now;
      _selectedDate = now;
      _currentMonth = DateTime(now.year, now.month, 1);
    });
    _loadPreparedStatus();
  }

  Future<void> _loadPreparedStatus() async {
    final targetDate = _selectedDate;
    try {
      final status = await _attendanceRepo.getGroupStatusesForDate(targetDate);
      if (mounted && DateUtils.isSameDay(_selectedDate, targetDate)) {
        setState(() {
          _preparedGroupIdsToday
            ..clear()
            ..addAll(status.preparedGroupIds);
          _cancelledGroupIdsToday
            ..clear()
            ..addAll(status.cancelledGroupIds);
        });
      }
    } catch (_) {}
  }

  String _arabicDayNameFromDate(DateTime date) {
    const days = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    return days[date.weekday - 1];
  }

  String _formatMonthHeader(DateTime month) {
    final monthName = DateFormat('MMMM', 'ar').format(month);
    final yearStr = ArabicNumbers.convert(month.year);
    return '$monthName $yearStr';
  }

  String _formatSelectedDayHeader(DateTime date) {
    final dayName = _arabicDayNameFromDate(date);
    final dayNum = ArabicNumbers.convert(date.day);
    final monthName = DateFormat('MMMM', 'ar').format(date);
    final yearNum = ArabicNumbers.convert(date.year);
    return '$dayName، $dayNum $monthName $yearNum';
  }

  String _formatSessionsCount(int count) {
    if (count == 1) return 'حصة واحدة';
    if (count == 2) return 'حصتين';
    if (count >= 3 && count <= 10) return '${ArabicNumbers.convert(count)} حصص';
    return '${ArabicNumbers.convert(count)} حصة';
  }

  String _formatPendingAttendance(int count) {
    if (count == 1) return 'فاضل حصة واحدة للتحضير';
    if (count == 2) return 'فاضل حصتين للتحضير';
    if (count >= 3 && count <= 10) return 'فاضل ${ArabicNumbers.convert(count)} حصص للتحضير';
    return 'فاضل ${ArabicNumbers.convert(count)} حصة للتحضير';
  }

  String _formatWeeklyScheduleCount(int count) {
    if (count == 1) return 'موعد واحد أسبوعياً';
    if (count == 2) return 'موعدين أسبوعياً';
    return '${ArabicNumbers.convert(count)} مواعيد أسبوعياً';
  }

  Color _getGroupAssignedColor(GroupModel group, int index) {
    return group.color;
  }

  DateTime _getStartOfWeek(DateTime date) {
    final daysSinceSaturday = (date.weekday % 7 + 1) % 7;
    return DateTime(date.year, date.month, date.day).subtract(Duration(days: daysSinceSaturday));
  }

  List<DateTime> _getCurrentWeekDays(DateTime date) {
    final start = _getStartOfWeek(date);
    return List.generate(7, (i) => DateTime(start.year, start.month, start.day + i));
  }

  void _onDateSelected(DateTime date) {
    final now = DateTime.now();
    setState(() {
      _weekSlideDirection = 0.0;
      _selectedDate = date;
      _currentMonth = DateTime(date.year, date.month, 1);
      if (DateUtils.isSameDay(date, now)) {
        _now = now;
      }
    });
    _loadPreparedStatus();
  }

  void _onWeekChanged(int delta) {
    final now = DateTime.now();
    setState(() {
      _weekSlideDirection = delta.toDouble();
      _selectedDate = _selectedDate.add(Duration(days: delta * 7));
      _currentMonth = DateTime(_selectedDate.year, _selectedDate.month, 1);
      if (DateUtils.isSameDay(_selectedDate, now)) {
        _now = now;
      }
    });
    _loadPreparedStatus();
  }

  void _onMonthChanged(int delta) {
    final now = DateTime.now();
    setState(() {
      final nextMonth = DateTime(_currentMonth.year, _currentMonth.month + delta, 1);
      _currentMonth = nextMonth;
      final lastDay = DateTime(nextMonth.year, nextMonth.month + 1, 0).day;
      final clampedDay = _selectedDate.day.clamp(1, lastDay);
      _selectedDate = DateTime(nextMonth.year, nextMonth.month, clampedDay);
      if (DateUtils.isSameDay(_selectedDate, now)) {
        _now = now;
      }
    });
    _loadPreparedStatus();
  }

  bool _hasSessionsOnDate(DateTime date, List<GroupModel> groups) {
    final dayName = _arabicDayNameFromDate(date);
    final activeGroups = _selectedGroupId == null
        ? groups
        : groups.where((g) => g.id == _selectedGroupId);
    return activeGroups.any((g) => g.isScheduledOn(dayName));
  }

  bool _isSessionCurrentlyActive(String timeStr) {
    if (!DateUtils.isSameDay(_selectedDate, _now) || timeStr.isEmpty) return false;
    try {
      final clean = timeStr.replaceAll(RegExp(r'[^0-9:]'), '').trim();
      final parts = clean.split(':');
      if (parts.length >= 2) {
        int hour = int.parse(parts[0].trim());
        final min = int.parse(parts[1].trim());
        if (timeStr.contains('م') && hour < 12) hour += 12;
        if (timeStr.contains('ص') && hour == 12) hour = 0;
        final sessionStart = DateTime(_now.year, _now.month, _now.day, hour, min);
        final sessionEnd = sessionStart.add(const Duration(minutes: 90));
        return _now.isAfter(sessionStart.subtract(const Duration(minutes: 10))) &&
            _now.isBefore(sessionEnd);
      }
    } catch (_) {}
    return false;
  }

  void _showAllCalendarFilterModal(List<GroupModel> groups, bool isDark) {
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
        final textColor = isDark ? AppColors.darkText : AppColors.ink;
        final mutedColor = isDark ? AppColors.darkMuted : AppColors.muted;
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
                                'تصفية جدول المجموعات',
                                style: GoogleFonts.changa(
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

                  // Option 1: All Calendar (كل المجموعات)
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                    tileColor: allSelected
                        ? primaryCol.withValues(alpha: isDark ? 0.14 : 0.08)
                        : Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: allSelected
                            ? primaryCol.withValues(alpha: isDark ? 0.18 : 0.12)
                            : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.calendar_month_rounded,
                        color: allSelected ? primaryCol : mutedColor,
                        size: 18,
                      ),
                    ),
                    title: Text(
                      'كل المجموعات',
                      style: GoogleFonts.alexandria(
                        fontSize: 13.5,
                        fontWeight: allSelected ? FontWeight.bold : FontWeight.w600,
                        color: allSelected ? primaryCol : textColor,
                      ),
                    ),
                    trailing: allSelected
                        ? Icon(Icons.check_circle_rounded, color: primaryCol, size: 20)
                        : null,
                    onTap: () {
                      setState(() => _selectedGroupId = null);
                      Navigator.pop(ctx);
                    },
                  ),

                  const SizedBox(height: 6),
                  Divider(height: 1, color: cardBorder),
                  const SizedBox(height: 6),

                  // Option List: Specific Groups
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: groups.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        indent: 12,
                        endIndent: 12,
                        color: cardBorder.withValues(alpha: 0.6),
                      ),
                      itemBuilder: (ctx, idx) {
                        final g = groups[idx];
                        final isSelected = _selectedGroupId == g.id;
                        final groupColor = _getGroupAssignedColor(g, idx);

                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: ListTile(
                            dense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            tileColor: isSelected
                                ? primaryCol.withValues(alpha: isDark ? 0.14 : 0.08)
                                : Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            leading: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: groupColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            title: Text(
                              g.name,
                              style: GoogleFonts.alexandria(
                                fontSize: 13.5,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: isSelected ? primaryCol : textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '${g.type.label} · ${_formatWeeklyScheduleCount(g.days.length)}',
                              style: GoogleFonts.alexandria(
                                fontSize: 11,
                                color: mutedColor,
                              ),
                            ),
                            trailing: isSelected
                                ? Icon(Icons.check_circle_rounded, color: primaryCol, size: 20)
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final groupsP = context.watch<GroupsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final visibleGroups = _selectedGroupId == null
        ? groupsP.groups
        : groupsP.groups.where((g) => g.id == _selectedGroupId).toList();

    // Group sessions for selected date
    final activeDayName = _arabicDayNameFromDate(_selectedDate);
    final daySessions = <Map<String, dynamic>>[];

    for (int i = 0; i < visibleGroups.length; i++) {
      final g = visibleGroups[i];
      if (g.isScheduledOn(activeDayName)) {
        final timeStr = g.timeForDay(activeDayName) ?? '';
        final isPrepared = _preparedGroupIdsToday.contains(g.id);
        final isCancelled = _cancelledGroupIdsToday.contains(g.id);
        daySessions.add({
          'group': g,
          'time': timeStr,
          'color': _getGroupAssignedColor(g, i),
          'isPrepared': isPrepared,
          'isCancelled': isCancelled,
        });
      }
    }

    final selectedGroupName = _selectedGroupId == null
        ? 'كل المجموعات'
        : groupsP.groups.firstWhere((g) => g.id == _selectedGroupId, orElse: () => groupsP.groups.first).name;

    final headerBg = isDark ? const Color(0xFF0D1813) : AppColors.lightPrimary;
    final headerGradientEnd = isDark ? const Color(0xFF17251E) : const Color(0xFF24573E);
    final hasLoadedGroups = !groupsP.loading && groupsP.error == null && groupsP.groups.isNotEmpty;

    return Scaffold(
      backgroundColor: hasLoadedGroups
          ? headerGradientEnd
          : (isDark ? AppColors.darkBg : AppColors.primary),
      body: groupsP.loading
          ? Center(child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary))
          : groupsP.error != null
              ? AppErrorState(
                  message: groupsP.error!,
                  subtitle: 'تعذر جلب بيانات الجدول والمجموعات، يرجى المحاولة مرة أخرى',
                  onRetry: () => groupsP.loadGroups(),
                )
              : groupsP.groups.isEmpty
                  ? EmptyState.groups(
                      onAdd: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AddEditGroupScreen()),
                      ),
                    )
                  : ColoredBox(
                      color: headerGradientEnd,
                      child: Column(
                        children: [
                          // 1. TOP CALENDAR SECTION (Week Strip or Full Month Grid)
                          _buildCalendarHeader(
                            context: context,
                            groups: groupsP.groups,
                            selectedGroupName: selectedGroupName,
                            isDark: isDark,
                            headerBg: headerBg,
                            headerGradientEnd: headerGradientEnd,
                          ),

                          // 2. APPOINTMENTS SHEET (Seamless bottom-header color behind rounded top corners)
                          Expanded(
                            child: ColoredBox(
                              color: headerGradientEnd,
                              child: _buildAppointmentsSurface(
                                context: context,
                                groups: groupsP.groups,
                                daySessions: daySessions,
                                selectedGroupName: selectedGroupName,
                                isDark: isDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
    );
  }

  // =============================================================
  // 1. SLEEK DARK CALENDAR HEADER (Solid Colors & Smooth Curves)
  // =============================================================
  Widget _buildCalendarHeader({
    required BuildContext context,
    required List<GroupModel> groups,
    required String selectedGroupName,
    required bool isDark,
    required Color headerBg,
    required Color headerGradientEnd,
  }) {
    final isNotToday = !DateUtils.isSameDay(_selectedDate, _now);
    final toggleActiveBg = isDark ? const Color(0xFFEAF2EE) : AppColors.lightCard;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragEnd: (details) {
        final v = details.primaryVelocity;
        if (v != null && v.abs() > 100) {
          if (v > 0 && !_isMonthExpanded) {
            setState(() => _isMonthExpanded = true);
          } else if (v < 0 && _isMonthExpanded) {
            setState(() => _isMonthExpanded = false);
          }
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: headerBg,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              headerBg,
              headerGradientEnd,
            ],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Bar: Month Title & Controls
                Row(
                  children: [
                    // Month Name & Navigation Chevrons
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              _formatMonthHeader(_currentMonth),
                              style: GoogleFonts.changa(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Right Arrow: Previous week/month in RTL (explicit LTR prevents mirroring)
                          AppScaleButton(
                            onTap: () {
                              if (_isMonthExpanded) {
                                _onMonthChanged(-1);
                              } else {
                                _onWeekChanged(-1);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  width: 1,
                                ),
                              ),
                              child: const Icon(
                                Icons.chevron_right_rounded,
                                textDirection: TextDirection.ltr,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Left Arrow: Next week/month in RTL (explicit LTR prevents mirroring)
                          AppScaleButton(
                            onTap: () {
                              if (_isMonthExpanded) {
                                _onMonthChanged(1);
                              } else {
                                _onWeekChanged(1);
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  width: 1,
                                ),
                              ),
                              child: const Icon(
                                Icons.chevron_left_rounded,
                                textDirection: TextDirection.ltr,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    // Actions: Today Button & Toggle Month Grid Button
                    Row(
                      children: [
                        if (isNotToday)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: AppScaleButton(
                              onTap: _selectToday,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.10)
                                      : Colors.white.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.25),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.today_rounded,
                                      size: 14,
                                      color: Colors.white.withValues(alpha: 0.90),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'اليوم',
                                      style: GoogleFonts.changa(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                        // Toggle Week / Full Month Button (44x44 ergonomic hit box)
                        AppScaleButton(
                          onTap: () => setState(() => _isMonthExpanded = !_isMonthExpanded),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: _isMonthExpanded
                                      ? toggleActiveBg
                                      : (isDark
                                          ? Colors.white.withValues(alpha: 0.10)
                                          : Colors.white.withValues(alpha: 0.12)),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: _isMonthExpanded
                                        ? toggleActiveBg
                                        : Colors.white.withValues(alpha: 0.18),
                                    width: 1,
                                  ),
                                ),
                                child: Icon(
                                  _isMonthExpanded ? Icons.calendar_view_week_rounded : Icons.calendar_month_rounded,
                                  color: _isMonthExpanded ? AppColors.lightPrimary : Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Calendar View Switcher with Smooth Height Transition
                AnimatedCrossFade(
                  duration: const Duration(milliseconds: 250),
                  firstCurve: Curves.easeInOutCubic,
                  secondCurve: Curves.easeInOutCubic,
                  sizeCurve: Curves.easeInOutCubic,
                  crossFadeState: _isMonthExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                  firstChild: _buildWeekStripView(groups, isDark),
                  secondChild: _buildMonthGridView(groups, isDark),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // =============================================================
  // 2. WEEK STRIP VIEW (Swipe Gestures, Solid Colors & Smooth Pills)
  // =============================================================
  Widget _buildWeekStripView(List<GroupModel> groups, bool isDark) {
    final weekDays = _getCurrentWeekDays(_selectedDate);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        if (details.primaryVelocity != null && details.primaryVelocity!.abs() > 150) {
          if (details.primaryVelocity! < 0) {
            // Drag towards left in RTL -> Next week
            _onWeekChanged(1);
          } else {
            // Drag towards right in RTL -> Previous week
            _onWeekChanged(-1);
          }
        }
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final offsetAnimation = Tween<Offset>(
            begin: Offset(_weekSlideDirection * 0.15, 0),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: offsetAnimation, child: child),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(_getStartOfWeek(_selectedDate).millisecondsSinceEpoch),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(7, (i) {
              final day = weekDays[i];
              final dayLabel = _arabicDayShortNames[i];
              final isSelected = DateUtils.isSameDay(day, _selectedDate);
              final isToday = DateUtils.isSameDay(day, _now);
              final hasSessions = _hasSessionsOnDate(day, groups);

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: _buildDayPill(
                    day: day,
                    dayLabel: dayLabel,
                    isSelected: isSelected,
                    isToday: isToday,
                    hasSessions: hasSessions,
                    isDark: isDark,
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildDayPill({
    required DateTime day,
    required String dayLabel,
    required bool isSelected,
    required bool isToday,
    required bool hasSessions,
    required bool isDark,
  }) {
    Color bgColor;
    Color borderColor;
    Color textColor;
    Color numberColor;
    Color dotColor;

    if (isSelected) {
      bgColor = isDark ? const Color(0xFFEAF2EE) : AppColors.lightCard;
      borderColor = Colors.transparent;
      textColor = AppColors.lightPrimary;
      numberColor = AppColors.lightPrimary;
      dotColor = AppColors.lightPrimary;
    } else if (isToday) {
      bgColor = Colors.transparent;
      borderColor = Colors.white.withValues(alpha: 0.45);
      textColor = Colors.white;
      numberColor = Colors.white;
      dotColor = const Color(0xFFE5D7B2);
    } else {
      bgColor = Colors.transparent;
      borderColor = Colors.transparent;
      textColor = isDark ? AppColors.darkMuted : Colors.white.withValues(alpha: 0.72);
      numberColor = Colors.white;
      dotColor = const Color(0xFFE5D7B2);
    }

    final double pillHeight = isSelected ? 78.0 : 66.0;
    final EdgeInsets pillMargin = isSelected
        ? EdgeInsets.zero
        : const EdgeInsets.symmetric(vertical: 6.0, horizontal: 1.0);
    final EdgeInsets pillPadding = isSelected
        ? const EdgeInsets.symmetric(vertical: 8, horizontal: 2)
        : const EdgeInsets.symmetric(vertical: 5, horizontal: 1.5);
    final double pillRadius = isSelected ? 16.0 : 13.0;

    return AppScaleButton(
      onTap: () => _onDateSelected(day),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeInOut,
        height: pillHeight,
        margin: pillMargin,
        padding: pillPadding,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(pillRadius),
          border: Border.all(
            color: borderColor,
            width: isToday && !isSelected ? 1.2 : 0.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                dayLabel,
                style: GoogleFonts.alexandria(
                  fontSize: isSelected ? 11 : 10,
                  fontWeight: isSelected || isToday ? FontWeight.bold : FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
            SizedBox(height: isSelected ? 4 : 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                ArabicNumbers.convert(day.day),
                style: GoogleFonts.changa(
                  fontSize: isSelected ? 16 : 14,
                  fontWeight: FontWeight.bold,
                  color: numberColor,
                ),
              ),
            ),
            SizedBox(height: isSelected ? 4 : 2),
            if (hasSessions)
              Container(
                width: isSelected ? 5 : 4,
                height: isSelected ? 5 : 4,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              )
            else
              SizedBox(height: isSelected ? 5 : 4),
          ],
        ),
      ),
    );
  }

  // =============================================================
  // 3. FULL MONTH GRID VIEW (Swipe Navigation & Solid Cells)
  // =============================================================
  Widget _buildMonthGridView(List<GroupModel> groups, bool isDark) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        if (details.primaryVelocity != null && details.primaryVelocity!.abs() > 150) {
          if (details.primaryVelocity! < 0) {
            _onMonthChanged(1);
          } else {
            _onMonthChanged(-1);
          }
        }
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
        child: KeyedSubtree(
          key: ValueKey('${_currentMonth.year}-${_currentMonth.month}'),
          child: _buildMonthGridContent(groups, isDark),
        ),
      ),
    );
  }

  Widget _buildMonthGridContent(List<GroupModel> groups, bool isDark) {
    final firstDay = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final daysInMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day;
    final firstDayOffset = (firstDay.weekday % 7 + 1) % 7;
    final totalCells = firstDayOffset + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    return Column(
      children: [
        // Day letters row
        Row(
          children: _arabicDayShortNames.map((name) {
            return Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name,
                    style: GoogleFonts.alexandria(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkMuted : Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),

        // Grid rows
        for (int row = 0; row < rowCount; row++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: List.generate(7, (col) {
                final cellIndex = row * 7 + col;
                final dayNum = cellIndex - firstDayOffset + 1;

                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const Expanded(child: SizedBox(height: 42));
                }

                final cellDate = DateTime(_currentMonth.year, _currentMonth.month, dayNum);
                final isSelected = DateUtils.isSameDay(cellDate, _selectedDate);
                final isToday = DateUtils.isSameDay(cellDate, _now);
                final hasSessions = _hasSessionsOnDate(cellDate, groups);

                Color cellBg;
                Color cellBorder;
                Color cellTextColor;
                Color cellDotColor;

                if (isSelected) {
                  cellBg = isDark ? const Color(0xFFEAF2EE) : AppColors.lightCard;
                  cellBorder = Colors.transparent;
                  cellTextColor = AppColors.lightPrimary;
                  cellDotColor = AppColors.lightPrimary;
                } else if (isToday) {
                  cellBg = Colors.transparent;
                  cellBorder = Colors.white.withValues(alpha: 0.45);
                  cellTextColor = Colors.white;
                  cellDotColor = const Color(0xFFE5D7B2);
                } else {
                  cellBg = Colors.transparent;
                  cellBorder = Colors.transparent;
                  cellTextColor = Colors.white;
                  cellDotColor = const Color(0xFFE5D7B2);
                }

                final double cellHeight = isSelected ? 42.0 : 36.0;
                final EdgeInsets cellMargin = isSelected
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(vertical: 3.0, horizontal: 1.0);
                final double cellRadius = isSelected ? 12.0 : 9.0;

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: AppScaleButton(
                      onTap: () => _onDateSelected(cellDate),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeInOut,
                        height: cellHeight,
                        margin: cellMargin,
                        decoration: BoxDecoration(
                          color: cellBg,
                          borderRadius: BorderRadius.circular(cellRadius),
                          border: Border.all(
                            color: cellBorder,
                            width: isToday && !isSelected ? 1.2 : 0.0,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              ArabicNumbers.convert(dayNum),
                              style: GoogleFonts.changa(
                                fontSize: isSelected ? 13 : 11.5,
                                fontWeight: isSelected || isToday ? FontWeight.bold : FontWeight.w600,
                                color: cellTextColor,
                              ),
                            ),
                            if (hasSessions)
                              Container(
                                width: isSelected ? 4 : 3,
                                height: isSelected ? 4 : 3,
                                margin: const EdgeInsets.only(top: 2),
                                decoration: BoxDecoration(
                                  color: cellDotColor,
                                  shape: BoxShape.circle,
                                ),
                              )
                            else
                              SizedBox(height: isSelected ? 6 : 4),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }

  // =============================================================
  // 4. APPOINTMENTS SHEET (Smooth Curved Surface & Solid Accents)
  // =============================================================
  Widget _buildAppointmentsSurface({
    required BuildContext context,
    required List<GroupModel> groups,
    required List<Map<String, dynamic>> daySessions,
    required String selectedGroupName,
    required bool isDark,
  }) {
    final surfaceColor = isDark ? Theme.of(context).cardColor : Theme.of(context).scaffoldBackgroundColor;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final topBorderColor = isDark ? AppColors.darkBorder.withValues(alpha: 0.7) : AppColors.lightBorder;
    final primaryCol = Theme.of(context).colorScheme.primary;
    final pendingCount = daySessions
        .where((s) => s['isPrepared'] == false && s['isCancelled'] != true)
        .length;
    final showPendingLine = DateUtils.isSameDay(_selectedDate, _now) && pendingCount > 0;
    final conflictingTimes = _findConflictingTimes(daySessions);
    final dateHeaderText = _formatSelectedDayHeader(_selectedDate);
    final subtitleText = daySessions.isNotEmpty
        ? '$dateHeaderText · ${_formatSessionsCount(daySessions.length)}'
        : dateHeaderText;

    return Container(
      decoration: BoxDecoration(
        color: topBorderColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.only(top: 1.0),
      child: Material(
        color: surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(27.5)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // Soft Drag Handle Indicator with vertical swipe gesture
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragEnd: (details) {
                final v = details.primaryVelocity;
                if (v != null && v.abs() > 100) {
                  if (v > 0 && !_isMonthExpanded) {
                    setState(() => _isMonthExpanded = true);
                  } else if (v < 0 && _isMonthExpanded) {
                    setState(() => _isMonthExpanded = false);
                  }
                }
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.only(top: 10, bottom: 8),
                color: Colors.transparent,
                child: Center(
                  child: Container(
                    width: 40,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: cardBorder,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),

            // Row 1: Title + Date·Count Subtitle (Expanded) & 40x40 Filter Button
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                (showPendingLine || _selectedGroupId != null) ? 6 : 10,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'المواعيد والحصص',
                          style: GoogleFonts.changa(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.darkText : AppColors.ink,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitleText,
                          style: GoogleFonts.alexandria(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: isDark ? AppColors.darkMuted : AppColors.muted,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Fixed 40x40 rounded Filter button with primary dot when filtered
                  AppScaleButton(
                    onTap: () => _showAllCalendarFilterModal(groups, isDark),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _selectedGroupId != null
                            ? primaryCol.withValues(alpha: isDark ? 0.14 : 0.08)
                            : (isDark ? AppColors.darkCardAlt : Theme.of(context).cardColor),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: cardBorder,
                          width: 1,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Center(
                            child: Icon(
                              Icons.tune_rounded,
                              size: 19,
                              color: _selectedGroupId != null
                                  ? primaryCol
                                  : (isDark ? AppColors.darkText : AppColors.lightInk),
                            ),
                          ),
                          if (_selectedGroupId != null)
                            Positioned(
                              top: 7,
                              left: 7,
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: primaryCol,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Row 2: Calm Pending-Attendance Status Line (Today + unrecorded sessions)
            if (showPendingLine)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  _selectedGroupId != null ? 6 : 10,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkOrange : AppColors.lightOrange,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _formatPendingAttendance(pendingCount),
                        style: GoogleFonts.alexandria(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.darkOrange : const Color(0xFF92400E),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),

            // Compact Borderless Active Group Filter Strip
            if (_selectedGroupId != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: primaryCol.withValues(alpha: isDark ? 0.14 : 0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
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
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'مجموعة: $selectedGroupName',
                                style: GoogleFonts.alexandria(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: primaryCol,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => setState(() => _selectedGroupId = null),
                              child: Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: primaryCol,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Smart Schedule Workload & Conflict Monitor
            _buildSmartScheduleMonitor(daySessions, conflictingTimes, isDark),

            // Scrollable List of Sessions (with Pull-to-Refresh for both empty and populated states)
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await context.read<GroupsProvider>().loadGroups();
                  if (mounted) {
                    await _loadPreparedStatus();
                  }
                },
                color: primaryCol,
                child: daySessions.isEmpty
                    ? LayoutBuilder(
                        builder: (context, constraints) => SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minHeight: constraints.maxHeight),
                            child: _buildEmptyState(isDark),
                          ),
                        ),
                      )
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                        itemCount: daySessions.length,
                        itemBuilder: (context, index) {
                          final session = daySessions[index];
                          final rawTime = (session['time'] as String).trim();
                          final isConflicting = rawTime.isNotEmpty &&
                              session['isCancelled'] != true &&
                              conflictingTimes.containsKey(ArabicNumbers.formatTime12(rawTime));
                          return _buildScheduleItemCard(
                            context: context,
                            session: session,
                            index: index,
                            isDark: isDark,
                            isConflicting: isConflicting,
                          ).animate().fadeIn(duration: 200.ms, delay: Duration(milliseconds: 30 * index)).slideY(begin: 0.05, end: 0);
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Map<String, List<String>> _findConflictingTimes(List<Map<String, dynamic>> daySessions) {
    final timeMap = <String, List<String>>{};
    for (final s in daySessions) {
      if (s['isCancelled'] == true) continue;
      final rawTime = (s['time'] as String).trim();
      if (rawTime.isEmpty) continue;
      final timeKey = ArabicNumbers.formatTime12(rawTime);
      final group = s['group'] as GroupModel;
      timeMap.putIfAbsent(timeKey, () => []).add(group.name);
    }
    return Map.fromEntries(timeMap.entries.where((e) => e.value.length > 1));
  }

  Widget _buildSmartScheduleMonitor(
    List<Map<String, dynamic>> daySessions,
    Map<String, List<String>> conflictingTimes,
    bool isDark,
  ) {
    if (daySessions.isEmpty) return const SizedBox.shrink();

    final bool hasConflict = conflictingTimes.isNotEmpty;

    // 2. Workload
    final bool isHeavyDay = daySessions.length >= 4;

    if (!hasConflict && !isHeavyDay) {
      return const SizedBox.shrink();
    }

    String message;
    IconData icon;
    Color color;

    if (hasConflict) {
      final conflict = conflictingTimes.entries.first;
      message = 'تعارض في المواعيد: (${conflict.value.join(" و ")}) الساعة ${conflict.key}';
      icon = Icons.error_outline_rounded;
      color = isDark ? AppColors.darkRed : AppColors.lightRed;
    } else {
      message = 'جدول مكثف: لديك ${ArabicNumbers.convert(daySessions.length)} حصص مجدولة اليوم. يوصى بتنظيم فترات الراحة بين الحصص.';
      icon = Icons.speed_rounded;
      color = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28), width: 1.0),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.alexandria(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white.withValues(alpha: 0.95) : const Color(0xFF1E293B),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _getGroupMonthSessionInfo(GroupModel group, DateTime targetDate) {
    final daysInMonth = DateTime(targetDate.year, targetDate.month + 1, 0).day;
    final scheduledDayNames = group.days.map((d) => d.day.trim().replaceAll('إ', 'ا')).toSet();
    final List<DateTime> sessionDates = [];

    for (int day = 1; day <= daysInMonth; day++) {
      final d = DateTime(targetDate.year, targetDate.month, day);
      final dayName = _arabicDayNameFromDate(d).replaceAll('إ', 'ا');
      if (scheduledDayNames.contains(dayName)) {
        sessionDates.add(d);
      }
    }

    final totalSessions = sessionDates.length;
    final currentIndex = sessionDates.indexWhere((d) => DateUtils.isSameDay(d, targetDate));

    return {
      'total': totalSessions,
      'index': currentIndex >= 0 ? currentIndex + 1 : 0,
    };
  }

  // =============================================================
  // 5. SCHEDULE ITEM CARD (Native Timeline Card - Balanced & Clean)
  // =============================================================
  Widget _buildScheduleItemCard({
    required BuildContext context,
    required Map<String, dynamic> session,
    required int index,
    required bool isDark,
    bool isConflicting = false,
  }) {
    final group = session['group'] as GroupModel;
    final timeStr = session['time'] as String;
    final isPrepared = session['isPrepared'] as bool? ?? false;
    final isCancelled = session['isCancelled'] as bool? ?? false;
    final studentsCount = context.read<GroupsProvider>().getStudentCount(group.id);

    final monthInfo = _getGroupMonthSessionInfo(group, _selectedDate);
    final sessionIndex = monthInfo['index'] as int;
    final totalInMonth = monthInfo['total'] as int;
    final showQuotaBadge = context.watch<SettingsProvider>().showSessionQuotaBadge &&
        group.paymentMode == 'monthly' &&
        group.monthlyPrice > 0;

    final isCurrentActive = _isSessionCurrentlyActive(timeStr);

    // Build Single Calm Inline Metadata Line
    final metaSegments = <String>[];
    if (group.subject != null && group.subject!.trim().isNotEmpty && group.subject != 'عام') {
      metaSegments.add(group.subject!.trim());
    }
    metaSegments.add(group.type.label);
    if (studentsCount == 0) {
      metaSegments.add('بدون طلاب');
    } else {
      metaSegments.add(ArabicNumbers.formatStudentsCount(studentsCount));
    }
    if (showQuotaBadge && sessionIndex > 0) {
      if (sessionIndex <= totalInMonth) {
        metaSegments.add('الحصة ${ArabicNumbers.convert(sessionIndex)} من ${ArabicNumbers.convert(totalInMonth)}');
      } else {
        metaSegments.add('إضافية (${ArabicNumbers.convert(sessionIndex)})');
      }
    }
    final metaLine = metaSegments.join(' · ');

    final theme = Theme.of(context);
    final cardBg = isDark ? AppColors.darkCard : theme.cardColor;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final primaryCol = theme.colorScheme.primary;
    final onPrimaryCol = theme.colorScheme.onPrimary;
    final errorCol = isDark ? AppColors.darkRed : AppColors.lightRed;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.muted;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
        border: Border.all(
          color: isCancelled
              ? errorCol.withValues(alpha: 0.25)
              : (isCurrentActive
                  ? primaryCol.withValues(alpha: isDark ? 0.50 : 0.38)
                  : cardBorder),
          width: isCurrentActive && !isCancelled ? 1.2 : 1.0,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => GroupProfileScreen(group: group),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Row 1: Header (Group Name + Time & Calm Inline Status)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Right: Bold group name + Active inline dot indicator
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              group.name,
                              style: GoogleFonts.changa(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: isCancelled
                                    ? mutedCol
                                    : (isDark ? AppColors.darkText : AppColors.ink),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isCurrentActive && !isCancelled) ...[
                            const SizedBox(width: 8),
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
                              'جارية الآن',
                              style: GoogleFonts.alexandria(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: primaryCol,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(width: 10),

                    // Left: Calm inline Status + 12h Eastern Arabic Time
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isCancelled) ...[
                          Icon(
                            Icons.event_busy_outlined,
                            size: 13,
                            color: errorCol,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'حصة ملغاة',
                            style: GoogleFonts.alexandria(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: errorCol,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ] else if (isPrepared) ...[
                          Icon(
                            Icons.check_circle_rounded,
                            size: 13,
                            color: primaryCol,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'تم التحضير',
                            style: GoogleFonts.alexandria(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: primaryCol,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (isConflicting && !isCancelled) ...[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: errorCol,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                        ],
                        Text(
                          ArabicNumbers.formatTime12(timeStr),
                          style: GoogleFonts.changa(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: isCancelled ? mutedCol : primaryCol,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 5),

                // Row 2: Single Calm Inline Metadata Line
                Text(
                  metaLine,
                  style: GoogleFonts.alexandria(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: mutedCol,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),

                const SizedBox(height: 12),

                // Row 3: Action Footer
                if (isCancelled)
                  Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor.withValues(
                        alpha: isDark ? 0.45 : 0.65,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cardBorder, width: 1),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 15,
                          color: mutedCol,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'تم إلغاء حصة هذا اليوم',
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: mutedCol,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Row(
                    children: [
                      // Primary expanded CTA ("إضافة طلاب" outlined when 0 students, else Attendance)
                      Expanded(
                        child: AppScaleButton(
                          onTap: () {
                            if (studentsCount == 0) {
                              final groupsProvider =
                                  context.read<GroupsProvider>();
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AddEditStudentScreen(
                                    preselectedGroupId: group.id,
                                  ),
                                ),
                              ).then((_) {
                                if (!mounted) return;
                                groupsProvider.loadGroups();
                                _loadPreparedStatus();
                              });
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AttendanceScreen(
                                    groupId: group.id,
                                    groupName: group.name,
                                  ),
                                ),
                              ).then((_) => _loadPreparedStatus());
                            }
                          },
                          child: Container(
                            height: 42,
                            decoration: BoxDecoration(
                              color: studentsCount == 0
                                  ? Colors.transparent
                                  : (isPrepared
                                      ? primaryCol.withValues(alpha: isDark ? 0.16 : 0.10)
                                      : primaryCol),
                              borderRadius: BorderRadius.circular(12),
                              border: studentsCount == 0
                                  ? Border.all(
                                      color: primaryCol.withValues(alpha: isDark ? 0.45 : 0.35),
                                      width: 1.1,
                                    )
                                  : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  studentsCount == 0
                                      ? Icons.person_add_outlined
                                      : (isPrepared ? Icons.check_circle_outline_rounded : Icons.how_to_reg_rounded),
                                  size: 18,
                                  color: (studentsCount == 0 || isPrepared) ? primaryCol : onPrimaryCol,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    studentsCount == 0
                                        ? 'إضافة طلاب'
                                        : (isPrepared ? 'تعديل الحضور' : 'تسجيل الحضور'),
                                    style: GoogleFonts.changa(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: (studentsCount == 0 || isPrepared) ? primaryCol : onPrimaryCol,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      // Quiet ghost secondary cancel button
                      AppScaleButton(
                        onTap: () {
                          CancelSessionSheet.show(
                            context,
                            group: group,
                            initialDate: _selectedDate,
                          ).then((_) => _loadPreparedStatus());
                        },
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: errorCol.withValues(alpha: 0.25),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.event_busy_outlined,
                                color: errorCol,
                                size: 16,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'إلغاء',
                                style: GoogleFonts.changa(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: errorCol,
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

  Widget _buildEmptyState(bool isDark) {
    final isFiltered = _selectedGroupId != null;

    if (isFiltered) {
      return EmptyState(
        message: 'مفيش حصص للمجموعة دي في اليوم ده',
        subtitle: 'قد تكون مواعيد المجموعة في أيام تانية، أو تقدر تلغي التصفية لعرض كل الحصص.',
        icon: Icons.search_off_rounded,
        action: TextButton.icon(
          onPressed: () => setState(() => _selectedGroupId = null),
          icon: const Icon(Icons.clear_all_rounded, size: 18),
          label: Text(
            'عرض كل المجموعات',
            style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    return EmptyState(
      message: 'مفيش حصص في اليوم ده',
      subtitle: 'يومك فاضي! استمتع بوقتك أو أضف مجموعة جديدة للجدول.',
      icon: Icons.free_breakfast_rounded,
      action: ElevatedButton.icon(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddEditGroupScreen()),
        ),
        icon: const Icon(Icons.group_add_rounded, size: 18),
        label: Text(
          'إضافة مجموعة',
          style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        ),
      ),
    );
  }
}
