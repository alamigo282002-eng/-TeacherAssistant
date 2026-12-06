import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_helper.dart';
import '../../core/utils/pdf_generator.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/app_shimmer.dart';
import '../../core/widgets/confetti_celebration.dart';
import '../../core/widgets/pdf_viewer_screen.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/models/group_model.dart';
import '../attendance/attendance_provider.dart';
import '../finance/session_payment_screen.dart';
import '../groups/groups_provider.dart';
import '../home/widgets/absentees_bottom_sheet.dart';
import 'widgets/daily_student_followup_card.dart';
import 'widgets/session_picker_bottom_sheet.dart';

class AttendanceScreen extends StatefulWidget {
  final String groupId;
  final String groupName;

  const AttendanceScreen({
    super.key,
    required this.groupId,
    required this.groupName,
  });

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isScrolled = false;
  String _searchQuery = '';
  String _statusFilter = 'all'; // 'all', 'present', 'absent'
  late String _selectedGroupId;
  late String _selectedGroupName;
  DateTime? _lastSaveTap;

  bool _alertShownForThisSession = false;

  @override
  void initState() {
    super.initState();
    _selectedGroupId = widget.groupId;
    _selectedGroupName = widget.groupName;
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final groupsP = context.read<GroupsProvider>();
      if (groupsP.groups.isEmpty) {
        await groupsP.loadGroups();
      }
      final group = groupsP.groups.where((g) => g.id == _selectedGroupId).firstOrNull;
      if (group != null) {
        _checkScheduledDayAlert(group);
      }
      if (mounted) {
        context.read<AttendanceProvider>().loadForGroup(_selectedGroupId);
      }
    });
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final scrolled = _scrollController.offset > 2;
    if (scrolled != _isScrolled) {
      setState(() => _isScrolled = scrolled);
    }
  }

  void _checkScheduledDayAlert(GroupModel group) {
    if (_alertShownForThisSession || group.days.isEmpty || !mounted) return;
    final today = DateTime.now();
    final todayName = AppDateUtils.arabicDayName(today).trim();
    final scheduledDays = group.days.map((d) => d.day.trim()).toSet();

    if (!scheduledDays.contains(todayName)) {
      _alertShownForThisSession = true;
      showDialog<void>(
        context: context,
        builder: (ctx) {
          final theme = Theme.of(ctx);
          final isDark = theme.brightness == Brightness.dark;
          final primaryCol = theme.colorScheme.primary;
          final warnCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
          final textColor = isDark ? AppColors.darkText : AppColors.lightInk;
          final mutedColor = isDark ? AppColors.darkMuted : AppColors.lightMuted;
          final borderCol = ctx.customColors.cardBorder;
          final scheduleText = group.days
              .map((d) => '${d.day} ${ArabicNumbers.formatTime12(d.time)}')
              .join(' · ');

          return AlertDialog(
            backgroundColor: theme.cardColor,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: borderCol),
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: warnCol.withValues(alpha: isDark ? 0.16 : 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.event_note_rounded,
                    color: warnCol,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'النهاردة مش ميعاد حصة',
                    style: GoogleFonts.changa(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'مواعيد المجموعة: $scheduleText',
                  style: GoogleFonts.alexandria(
                    fontSize: 12.5,
                    height: 1.5,
                    color: mutedColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'تحب تضيف حصة إضافية النهاردة؟',
                  style: GoogleFonts.alexandria(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                    color: textColor,
                  ),
                ),
              ],
            ),
            actions: [
              SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primaryCol,
                          foregroundColor: theme.colorScheme.onPrimary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          'إضافة حصة النهاردة',
                          style: GoogleFonts.alexandria(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 42,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textColor,
                          side: BorderSide(color: borderCol),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _goToNearestScheduledDay(group);
                        },
                        child: Text(
                          'الذهاب لآخر حصة مجدولة',
                          style: GoogleFonts.alexandria(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      );
    }
  }

  void _goToNearestScheduledDay(GroupModel group) {
    if (group.days.isEmpty) return;
    final now = DateTime.now();
    final scheduledDayNames = group.days.map((d) => d.day.trim()).toSet();
    for (int i = 1; i <= 7; i++) {
      final pastDate = now.subtract(Duration(days: i));
      final pastDayName = AppDateUtils.arabicDayName(pastDate).trim();
      if (scheduledDayNames.contains(pastDayName)) {
        context.read<AttendanceProvider>().setDate(pastDate);
        return;
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AttendanceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.groupId != widget.groupId) {
      _selectedGroupId = widget.groupId;
      _selectedGroupName = widget.groupName;
      context.read<AttendanceProvider>().loadForGroup(_selectedGroupId);
    }
  }

  void _exportPdf(BuildContext context, AttendanceProvider provider, GroupsProvider groupsP) async {
    try {
      final group = groupsP.groups.where((g) => g.id == _selectedGroupId).firstOrNull ??
          GroupModel(
            id: _selectedGroupId,
            name: _selectedGroupName,
            type: GroupType.center,
            days: const [],
            createdAt: DateTime.now(),
          );
      final students = provider.entries.map((e) => e.student).toList();

      final file = await PdfGenerator.generateGroupReport(group, students);
      if (!context.mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PdfViewerScreen(
            file: file,
            title: 'تقرير متابعة $_selectedGroupName',
          ),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        AppToast.showError(
          context,
          'حدث خطأ أثناء استخراج التقرير: $e',
          belowAppBar: true,
        );
      }
    }
  }

  void _openAbsenteesSheet(BuildContext context) {
    final provider = context.read<AttendanceProvider>();
    final absentees = provider.entries
        .where((e) => e.status == AttendanceStatus.absent)
        .map((e) => e.student)
        .toList();

    AbsenteesBottomSheet.show(
      context,
      groupId: _selectedGroupId,
      groupName: _selectedGroupName,
      date: provider.date,
      preloadedAbsentees: absentees,
    );
  }

  void _openSessionPayment(
    BuildContext context,
    GroupModel group,
    DateTime sessionDate,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SessionPaymentScreen(
          group: group,
          sessionDate: sessionDate,
        ),
      ),
    );
  }

  void _openSessionBottomSheet(
    BuildContext context,
    AttendanceProvider provider,
    GroupsProvider groupsP,
    GroupModel group,
  ) {
    SessionPickerBottomSheet.show(
      context,
      group: group,
      selectedDate: provider.date,
      hasUnsavedChanges: provider.hasUnsavedChanges,
      monthSessionsMap: provider.monthSessionsMap,
      absentCount: provider.absentCount,
      onSaveBeforeSwitch: () async => await provider.save(),
      onDateSelected: (newDate) {
        provider.setDate(newDate);
      },
      onMarkAllPresent: provider.markAllPresent,
      onMarkAllHomework: provider.markAllHomeworkDone,
      onExportPdf: () => _exportPdf(context, provider, groupsP),
      onOpenAbsenteesSheet: () => _openAbsenteesSheet(context),
      onOpenSessionPayment: group.isPerSession
          ? () => _openSessionPayment(context, group, provider.date)
          : null,
      onSessionCancelled: () {
        provider.loadForGroup(group.id, date: provider.date);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AttendanceProvider>();
    final groupsP = context.watch<GroupsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final currentGroup = groupsP.groups.where((g) => g.id == _selectedGroupId).firstOrNull ??
        (groupsP.groups.isNotEmpty ? groupsP.groups.first : null) ??
        GroupModel(
          id: _selectedGroupId,
          name: _selectedGroupName,
          type: GroupType.center,
          days: const [],
          createdAt: DateTime.now(),
        );

    final filteredEntries = provider.entries.asMap().entries.where((entry) {
      if (_statusFilter == 'absent' && entry.value.status != AttendanceStatus.absent) return false;
      if (_statusFilter == 'present' && entry.value.status != AttendanceStatus.present) return false;

      if (_searchQuery.isEmpty) return true;
      final student = entry.value.student;
      return student.name.toLowerCase().contains(_searchQuery) ||
          student.phone.contains(_searchQuery) ||
          student.parentPhone.contains(_searchQuery);
    }).toList();

    final showSaveFab = !provider.loading && provider.entries.isNotEmpty;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appBarFg = theme.appBarTheme.foregroundColor ??
        (isDark ? AppColors.darkText : Colors.white);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'الحضور والغياب',
              style: GoogleFonts.changa(fontSize: 16.5, fontWeight: FontWeight.bold),
            ),
            Text(
              _selectedGroupName,
              style: GoogleFonts.alexandria(
                fontSize: 12,
                color: appBarFg.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
        actions: currentGroup.isPerSession
            ? [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: Tooltip(
                    message: 'تحصيل الحصة',
                    child: TextButton.icon(
                      onPressed: () => _openSessionPayment(
                        context,
                        currentGroup,
                        provider.date,
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: appBarFg,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.payments_outlined, size: 19),
                      label: Text(
                        'تحصيل الحصة',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ]
            : null,
      ),
      body: Column(
        children: [
          // 1. Sticky Top Header: Date Selector + Search & Slim Filters (no bulky box)
          _buildTopHeaderArea(context, provider, groupsP, currentGroup, isDark),

          // 2. Followup Cards Content (Virtual scroll list of students)
          Expanded(
            child: provider.loading || (groupsP.loading && groupsP.groups.isEmpty && provider.entries.isEmpty)
                ? const AppSkeletonList(itemCount: 6, cardHeight: 110)
                : provider.errorMessage != null
                    ? AppErrorState(
                        message: provider.errorMessage!,
                        subtitle: 'تعذر جلب بيانات الحضور للمجموعة، يرجى المحاولة مرة أخرى',
                        onRetry: () => provider.loadForGroup(_selectedGroupId),
                      )
                    : provider.entries.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF133224) : AppColors.lightCard,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.group_off_rounded, size: 48, color: isDark ? AppColors.darkMuted : AppColors.lightMuted),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'لا يوجد طلاب مسجلين في هذه المجموعة',
                                    style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkText : AppColors.lightInk),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'أضف طلاب للمجموعة أولاً عشان تقدر تسجل الحضور والمتابعة',
                                    style: GoogleFonts.alexandria(fontSize: 12.5, color: isDark ? AppColors.darkMuted : AppColors.lightMuted),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 16),
                                  AppScaleButton(
                                    onTap: () => provider.loadForGroup(_selectedGroupId),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: colorScheme.primary,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.refresh_rounded, size: 18, color: colorScheme.onPrimary),
                                          const SizedBox(width: 8),
                                          Text(
                                            'إعادة المحاولة',
                                            style: GoogleFonts.alexandria(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: colorScheme.onPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _buildViewContent(provider, groupsP, currentGroup, filteredEntries, isDark),
          ),
        ],
      ),
      floatingActionButton: AnimatedSlide(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
        offset: showSaveFab ? Offset.zero : const Offset(0, 1.5),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: showSaveFab ? 1.0 : 0.0,
          child: IgnorePointer(
            ignoring: provider.loading || provider.entries.isEmpty,
            child: FloatingActionButton.extended(
              onPressed: provider.saving
                  ? null
                  : () => _handleSave(provider, currentGroup),
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              elevation: 3,
              icon: provider.saving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : Icon(
                      Icons.check_circle_outline_rounded,
                      color: colorScheme.onPrimary,
                      size: 20,
                    ),
              label: Text(
                provider.saving
                    ? 'جاري الحفظ...'
                    : 'حفظ الحضور  |  ${ArabicNumbers.convert(provider.presentCount)} حاضر / ${ArabicNumbers.convert(provider.absentCount)} غائب',
                style: GoogleFonts.changa(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: colorScheme.onPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButtonAnimator: FloatingActionButtonAnimator.noAnimation,
    );
  }

  Widget _buildViewContent(
    AttendanceProvider provider,
    GroupsProvider groupsP,
    GroupModel currentGroup,
    List<MapEntry<int, dynamic>> filteredEntries,
    bool isDark,
  ) {
    return CustomScrollView(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(),
      slivers: [
        // Section Header + Mark All Present Button
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'قائمة المتابعة (${ArabicNumbers.convert(filteredEntries.length)})',
                    style: GoogleFonts.changa(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkText : AppColors.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                _buildMarkAllPresentButton(context, provider, isDark),
              ],
            ),
          ),
        ),

        // Virtualized Student Followup Cards List
        if (filteredEntries.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: EmptyState.search(
                onClear: () => setState(() {
                  _searchController.clear();
                  _searchQuery = '';
                  _statusFilter = 'all';
                }),
              ),
            ),
          )
        else
          SliverList.builder(
            itemCount: filteredEntries.length,
            itemBuilder: (ctx, i) {
              final originalIndex = filteredEntries[i].key;
              final entry = filteredEntries[i].value;

              return DailyStudentFollowupCard(
                key: ValueKey('card_${entry.student.id}_$originalIndex'),
                index: originalIndex,
                entry: entry,
                group: currentGroup,
                sessionDate: provider.date,
                recentAbsenceCount: provider.studentAbsenceCounts[entry.student.id] ?? 0,
                onToggleStatus: () => provider.toggleStatus(originalIndex),
                onSelectStatus: (status) => provider.setStatus(originalIndex, status),
                onCycleHomework: () => provider.cycleHomeworkStatus(originalIndex),
                onCycleRecitation: () => provider.cycleRecitationRating(originalIndex),
                onSetRecitationPoints: (pts) => provider.setRecitationPoints(originalIndex, pts),
                onCycleParticipation: () => provider.cycleParticipation(originalIndex),
                onSetNote: (note) => provider.setNote(originalIndex, note),
                onAddPoint: () => provider.addLiveParticipationPoint(originalIndex),
              );
            },
          ),

        const SliverToBoxAdapter(
          child: SizedBox(height: 110),
        ),
      ],
    );
  }

  Widget _buildMarkAllPresentButton(
    BuildContext context,
    AttendanceProvider provider,
    bool isDark,
  ) {
    final primaryCol = Theme.of(context).colorScheme.primary;
    final allPresent =
        provider.entries.isNotEmpty && provider.presentCount == provider.entries.length;
    final isDisabled = provider.entries.isEmpty || allPresent || provider.saving;
    final mutedColor =
        (isDark ? AppColors.darkMuted : AppColors.lightMuted).withValues(alpha: 0.55);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: isDisabled
            ? null
            : () {
                HapticFeedback.mediumImpact();
                provider.markAllPresent();
                AppToast.showSuccess(
                  context,
                  'تم تحضير كل طلاب المجموعة',
                  belowAppBar: true,
                  enableHaptics: false,
                );
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isDisabled
                ? Colors.transparent
                : primaryCol.withValues(alpha: isDark ? 0.14 : 0.08),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.done_all_rounded,
                size: 16,
                color: isDisabled ? mutedColor : primaryCol,
              ),
              const SizedBox(width: 5),
              Text(
                'تحضير الكل',
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  fontWeight: isDisabled ? FontWeight.w500 : FontWeight.w700,
                  color: isDisabled ? mutedColor : primaryCol,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Sticky Top Controls Area (Date Bar + Search + Slim Filters) ──
  Widget _buildTopHeaderArea(
    BuildContext context,
    AttendanceProvider provider,
    GroupsProvider groupsP,
    GroupModel currentGroup,
    bool isDark,
  ) {
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          bottom: BorderSide(
            color: _isScrolled ? cardBorder.withValues(alpha: 0.5) : Colors.transparent,
            width: 1.0,
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildDateSelectorBar(context, provider, groupsP, currentGroup, isDark),
          if (!provider.loading && provider.entries.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildSearchField(context, isDark),
            const SizedBox(height: 8),
            _buildFilterTabsRow(context, provider, isDark),
          ],
        ],
      ),
    );
  }

  Widget _buildDateSelectorBar(
    BuildContext context,
    AttendanceProvider provider,
    GroupsProvider groupsP,
    GroupModel currentGroup,
    bool isDark,
  ) {
    final primaryCol = Theme.of(context).colorScheme.primary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final isToday = AppDateUtils.isSameDay(provider.date, DateTime.now());
    final dayDateFormatted = ArabicNumbers.convert(AppDateUtils.formatArabicDate(provider.date));

    return Semantics(
      button: true,
      label: 'اختيار تاريخ الحصة',
      child: AppScaleButton(
        onTap: () => _openSessionBottomSheet(context, provider, groupsP, currentGroup),
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cardBorder, width: 1.0),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                size: 18,
                color: primaryCol,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  dayDateFormatted,
                  style: GoogleFonts.changa(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.darkText : AppColors.lightInk,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isToday) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: primaryCol,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'اليوم',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: primaryCol,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 20,
                color: primaryCol,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField(BuildContext context, bool isDark) {
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final primaryCol = Theme.of(context).colorScheme.primary;

    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder, width: 1.0),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
        textDirection: TextDirection.rtl,
        style: GoogleFonts.alexandria(
          fontSize: 13,
          color: isDark ? AppColors.darkText : AppColors.ink,
        ),
        decoration: InputDecoration(
          hintText: 'ابحث باسم الطالب أو رقم الهاتف...',
          hintStyle: GoogleFonts.alexandria(
            fontSize: 12,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 20,
            color: primaryCol,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.clear_rounded,
                    size: 18,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                )
              : null,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ),
    );
  }

  Widget _buildFilterTabsRow(
    BuildContext context,
    AttendanceProvider provider,
    bool isDark,
  ) {
    final total = provider.entries.length;
    final present = provider.presentCount;
    final absent = provider.absentCount;
    final primaryCol = Theme.of(context).colorScheme.primary;
    final absentCol = isDark ? AppColors.darkRed : AppColors.lightRed;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    return Container(
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: cardBorder, width: 1.0),
      ),
      child: Row(
        children: [
          _buildFilterTab(
            label: 'الكل (${ArabicNumbers.convert(total)})',
            isSelected: _statusFilter == 'all',
            activeColor: primaryCol,
            isDark: isDark,
            onTap: () => setState(() => _statusFilter = 'all'),
          ),
          const SizedBox(width: 3),
          _buildFilterTab(
            label: 'حاضر (${ArabicNumbers.convert(present)})',
            isSelected: _statusFilter == 'present',
            activeColor: primaryCol,
            isDark: isDark,
            onTap: () => setState(
              () => _statusFilter = _statusFilter == 'present' ? 'all' : 'present',
            ),
          ),
          const SizedBox(width: 3),
          _buildFilterTab(
            label: 'غائب (${ArabicNumbers.convert(absent)})',
            isSelected: _statusFilter == 'absent',
            activeColor: absentCol,
            isDark: isDark,
            onTap: () => setState(
              () => _statusFilter = _statusFilter == 'absent' ? 'all' : 'absent',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab({
    required String label,
    required bool isSelected,
    required Color activeColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected
                  ? activeColor.withValues(alpha: isDark ? 0.18 : 0.10)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: GoogleFonts.alexandria(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? activeColor
                    : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleSave(
    AttendanceProvider provider, [
    GroupModel? currentGroup,
  ]) async {
    final now = DateTime.now();
    if (_lastSaveTap != null && now.difference(_lastSaveTap!).inMilliseconds < 800) {
      return; // منع النقر السريع المزدوج
    }
    _lastSaveTap = now;

    if (provider.saving) return;
    HapticFeedback.lightImpact();

    final ok = await provider.save();
    if (mounted) {
      if (ok) {
        ConfettiCelebrationOverlay.show(context);
        final summaryMessage =
            'تم حفظ الحضور (${ArabicNumbers.convert(provider.presentCount)} حاضر / ${ArabicNumbers.convert(provider.absentCount)} غائب)';
        if (currentGroup != null && currentGroup.isPerSession) {
          final targetDate = provider.date;
          AppSnackBar.show(
            context,
            message: summaryMessage,
            duration: const Duration(seconds: 5),
            bottomMargin: 84.0,
            action: SnackBarAction(
              label: 'تحصيل الحصة',
              onPressed: () {
                if (!mounted) return;
                _openSessionPayment(context, currentGroup, targetDate);
              },
            ),
          );
        } else {
          AppToast.showSuccess(
            context,
            summaryMessage,
            belowAppBar: true,
            enableHaptics: false,
          );
        }
      } else {
        AppToast.showError(
          context,
          'حدث خطأ أثناء الحفظ، يرجى المحاولة مرة أخرى',
          belowAppBar: true,
          enableHaptics: false,
        );
      }
    }
  }
}
