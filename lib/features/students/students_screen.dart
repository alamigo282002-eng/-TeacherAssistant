import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/contact_helper.dart';
import '../../core/widgets/app_animations.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_shimmer.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../finance/student_financial_details_screen.dart';
import '../groups/groups_provider.dart';
import 'add_edit_student_screen.dart';
import 'student_detail_screen.dart';
import 'students_provider.dart';

class StudentsScreen extends StatefulWidget {
  final String? initialGroupId;
  final ValueChanged<bool>? onSelectionModeChanged;

  const StudentsScreen({
    super.key,
    this.initialGroupId,
    this.onSelectionModeChanged,
  });

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen>
    with AutomaticKeepAliveClientMixin {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isFabVisible = true;

  // Multi-Selection State
  bool _isSelectionMode = false;
  final Set<String> _selectedStudentIds = {};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final studentsP = context.read<StudentsProvider>();
      studentsP.loadStudents();
      context.read<GroupsProvider>().loadGroups();
      if (widget.initialGroupId != null) {
        studentsP.setGroupFilter(widget.initialGroupId);
      }
    });
  }

  void _handleScroll() {
    if (_scrollController.position.userScrollDirection == ScrollDirection.reverse) {
      if (_isFabVisible) setState(() => _isFabVisible = false);
    } else if (_scrollController.position.userScrollDirection == ScrollDirection.forward) {
      if (!_isFabVisible) setState(() => _isFabVisible = true);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _toggleSelection(String studentId) {
    setState(() {
      if (_selectedStudentIds.contains(studentId)) {
        _selectedStudentIds.remove(studentId);
      } else {
        _selectedStudentIds.add(studentId);
      }
    });
  }

  void _enterSelectionMode([String? initialStudentId]) {
    setState(() {
      _isSelectionMode = true;
      if (initialStudentId != null) {
        _selectedStudentIds.add(initialStudentId);
      }
    });
    widget.onSelectionModeChanged?.call(true);
  }

  void _exitSelectionMode() {
    setState(() {
      _selectedStudentIds.clear();
      _isSelectionMode = false;
    });
    widget.onSelectionModeChanged?.call(false);
  }

  void _selectAll(List<StudentModel> students) {
    setState(() {
      if (_selectedStudentIds.length == students.length) {
        _selectedStudentIds.clear();
      } else {
        _selectedStudentIds.clear();
        _selectedStudentIds.addAll(students.map((s) => s.id));
      }
    });
  }

  String _formatSelectedCount(int count) {
    if (count == 0) return 'اختر الطلاب';
    final countStr = ArabicNumbers.convert(count);
    if (count == 1) return 'تم تحديد ١ طالب';
    if (count >= 2 && count <= 10) return 'تم تحديد $countStr طلاب';
    return 'تم تحديد $countStr طالب';
  }

  Future<void> _confirmBulkArchive(BuildContext context, StudentsProvider studentsP) async {
    if (_selectedStudentIds.isEmpty) return;

    final count = _selectedStudentIds.length;
    final countStr = ArabicNumbers.convert(count);
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'أرشفة الطلاب المحددين',
      message: 'هل أنت متأكد من نقل ($countStr) طالب إلى الأرشيف؟ يمكنك استرجاعهم في أي وقت.',
      confirmLabel: 'أرشفة المحدد ($countStr)',
      danger: false,
    );

    if (confirmed == true && mounted) {
      await studentsP.archiveBulkStudents(_selectedStudentIds.toList());
      _exitSelectionMode();
      if (context.mounted) {
        AppToast.showWarning(
          context,
          'تم نقل ($countStr) طالب إلى الأرشيف بنجاح',
          belowAppBar: true,
        );
      }
    }
  }

  Future<void> _confirmBulkDelete(BuildContext context, StudentsProvider studentsP) async {
    if (_selectedStudentIds.isEmpty) return;

    final count = _selectedStudentIds.length;
    final countStr = ArabicNumbers.convert(count);
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'حذف جماعي للطلاب',
      message: 'هل أنت متأكد من حذف ($countStr) طالب ونقلهم إلى سلة المحذوفات؟',
      confirmLabel: 'حذف المحدد ($countStr)',
      danger: true,
    );

    if (confirmed == true && mounted) {
      await studentsP.deleteBulkStudents(_selectedStudentIds.toList());
      _exitSelectionMode();
      if (context.mounted) {
        AppToast.showWarning(
          context,
          'تم حذف ($countStr) طالب بنجاح',
          belowAppBar: true,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final studentsP = context.watch<StudentsProvider>();
    final groupsP = context.watch<GroupsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: !_isSelectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSelectionMode) {
          _exitSelectionMode();
        }
      },
      child: Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButtonAnimator: FloatingActionButtonAnimator.noAnimation,
      appBar: _isSelectionMode
          ? AppBar(
              backgroundColor: isDark ? AppColors.darkCard : AppColors.lightPrimary,
              foregroundColor: isDark ? AppColors.darkText : const Color(0xFFF3EBD6),
              leading: IconButton(
                icon: Icon(Icons.close_rounded, color: isDark ? AppColors.darkText : const Color(0xFFF3EBD6)),
                onPressed: _exitSelectionMode,
                tooltip: 'إلغاء التحديد',
              ),
              title: Text(
                _formatSelectedCount(_selectedStudentIds.length),
                style: GoogleFonts.changa(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : const Color(0xFFF3EBD6),
                ),
              ),
              actions: [
                IconButton(
                  icon: Icon(
                    _selectedStudentIds.length == studentsP.students.length && studentsP.students.isNotEmpty
                        ? Icons.deselect_rounded
                        : Icons.select_all_rounded,
                    color: isDark ? AppColors.darkText : Colors.white,
                  ),
                  tooltip: _selectedStudentIds.length == studentsP.students.length && studentsP.students.isNotEmpty
                      ? 'إلغاء تحديد الكل'
                      : 'تحديد الكل',
                  onPressed: () => _selectAll(studentsP.students),
                ),
                IconButton(
                  icon: Opacity(
                    opacity: _selectedStudentIds.isNotEmpty ? 1.0 : 0.35,
                    child: const Icon(Icons.archive_outlined, color: Color(0xFFF59E0B)),
                  ),
                  tooltip: _selectedStudentIds.isNotEmpty ? 'أرشفة الطلاب المحددين' : null,
                  onPressed: _selectedStudentIds.isNotEmpty ? () => _confirmBulkArchive(context, studentsP) : null,
                ),
                IconButton(
                  icon: Opacity(
                    opacity: _selectedStudentIds.isNotEmpty ? 1.0 : 0.35,
                    child: const Icon(Icons.delete_sweep_rounded, color: Color(0xFFEF4444)),
                  ),
                  tooltip: _selectedStudentIds.isNotEmpty ? 'حذف الطلاب المحددين' : null,
                  onPressed: _selectedStudentIds.isNotEmpty ? () => _confirmBulkDelete(context, studentsP) : null,
                ),
              ],
            )
          : AppBar(
              automaticallyImplyLeading: false,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              elevation: 0,
              scrolledUnderElevation: 0,
              toolbarHeight: 68,
              titleSpacing: 16,
              title: _buildClearHeader(context, isDark, studentsP, groupsP),
            ),
      body: Column(
        children: [
          // Search Bar + Filter Button (hidden in Empty State & Multi-Select Mode)
          if (!_isSelectionMode && studentsP.allStudents.isNotEmpty)
            _buildSearchAndFilterHeader(context, isDark, studentsP, groupsP),
          Expanded(
            child: studentsP.loading
                ? const AppSkeletonList(itemCount: 7, cardHeight: 88)
                : studentsP.errorMessage != null
                    ? AppErrorState(
                        message: studentsP.errorMessage!,
                        subtitle: 'تعذر جلب قائمة الطلاب، يرجى المحاولة مرة أخرى',
                        onRetry: () => studentsP.loadStudents(),
                      )
                    : studentsP.allStudents.isEmpty
                        ? EmptyState(
                            icon: Icons.school_rounded,
                            message: 'لسه مفيش طلاب متسجلين',
                            subtitle: 'أضف أول طالب وحدد مجموعته عشان تتابع حضوره ومالياته بسهولة.',
                            actionLabel: 'إضافة طالب جديد',
                            onAction: () => _openAddStudent(context, groupsP),
                          )
                        : studentsP.students.isEmpty
                            ? EmptyState(
                                icon: Icons.search_off_rounded,
                                message: 'مفيش نتائج مطابقة',
                                subtitle: studentsP.searchQuery.isNotEmpty
                                    ? 'تأكد من كتابة الاسم أو رقم الهاتف بشكل صحيح، أو امسح البحث.'
                                    : 'لا يوجد طلاب في المجموعة المحددة.',
                                action: TextButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _searchController.clear();
                                      studentsP.setSearchQuery('');
                                      studentsP.setGroupFilter(null);
                                    });
                                  },
                                  icon: const Icon(Icons.refresh_rounded, size: 18),
                                  label: Text(
                                    'عرض كل الطلاب',
                                    style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              )
                            : RefreshIndicator(
                                onRefresh: () => studentsP.loadStudents(),
                                color: AppColors.primary,
                                child: ListView.builder(
                                  controller: _scrollController,
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                                  itemCount: studentsP.students.length,
                                  itemBuilder: (ctx, i) {
                                    final card = _buildStudentCard(
                                      ctx,
                                      studentsP.students[i],
                                      i,
                                      studentsP.students.length,
                                      groupsP,
                                      studentsP,
                                      isDark,
                                    );
                                    return i < 10
                                        ? card
                                            .animate()
                                            .fadeIn(duration: 250.ms, delay: Duration(milliseconds: 20 * i))
                                            .slideY(begin: 0.06, end: 0, curve: Curves.easeOutCubic)
                                        : card;
                                  },
                                ),
                              ),
          ),
        ],
      ),
      // Clean, elevated FAB sitting seamlessly above the bottom navigation bar
      floatingActionButton: (_isSelectionMode || studentsP.allStudents.isEmpty)
          ? null
          : AnimatedSlide(
              duration: const Duration(milliseconds: 250),
              offset: _isFabVisible ? Offset.zero : const Offset(0, 2),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: _isFabVisible ? 1.0 : 0.0,
                child: AppScaleButton(
                  onTap: () => _openAddStudent(context, groupsP),
                  child: IgnorePointer(
                    child: FloatingActionButton.extended(
                      onPressed: () {},
                      backgroundColor: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
                      icon: Icon(
                        Icons.person_add_rounded,
                        color: isDark ? AppColors.darkOnPrimary : const Color(0xFFF3EBD6),
                      ),
                      label: Text(
                        'طالب جديد',
                        style: GoogleFonts.changa(
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5,
                          color: isDark ? AppColors.darkOnPrimary : const Color(0xFFF3EBD6),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
      ),
    );
  }

  // ── Clear, Elegant Page Header Consistent with App ──
  Widget _buildClearHeader(
    BuildContext context,
    bool isDark,
    StudentsProvider studentsP,
    GroupsProvider groupsP,
  ) {
    final activeStudentsCount = studentsP.allStudents.length;
    final groupsCount = groupsP.groups.length + groupsP.pausedGroups.length;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    return Row(
      children: [
        Icon(
          Icons.school_rounded,
          color: isDark ? AppColors.darkPrimary : AppColors.primary,
          size: 24,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'سجل الطلاب',
                style: GoogleFonts.changa(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : AppColors.ink,
                  height: 1.15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (activeStudentsCount > 0) ...[
                const SizedBox(height: 2),
                Text(
                  '${ArabicNumbers.convert(activeStudentsCount)} طالب · ${ArabicNumbers.convert(groupsCount)} مجموعة',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        if (activeStudentsCount > 0) ...[
          const SizedBox(width: 8),

          // 1. Sort Popup Button (Unboxed, matching GroupsScreen)
          PopupMenuButton<StudentSortType>(
            tooltip: 'ترتيب الطلاب',
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: cardBorder),
            ),
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            elevation: 3,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            icon: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: Icon(
                  Icons.sort_rounded,
                  size: 20,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
              ),
            ),
            onSelected: (val) => studentsP.setSortType(val),
            itemBuilder: (_) => [
              _buildSortMenuItem(
                type: StudentSortType.alphabetical,
                title: 'أبجدي (أ - ي)',
                icon: Icons.sort_by_alpha_rounded,
                activeSort: studentsP.sortType,
                isDark: isDark,
              ),
              _buildSortMenuItem(
                type: StudentSortType.dateAdded,
                title: 'تاريخ الإضافة (الأحدث)',
                icon: Icons.access_time_rounded,
                activeSort: studentsP.sortType,
                isDark: isDark,
              ),
              _buildSortMenuItem(
                type: StudentSortType.points,
                title: 'حسب النقاط (الأعلى)',
                icon: Icons.stars_rounded,
                activeSort: studentsP.sortType,
                isDark: isDark,
              ),
            ],
          ),

          const SizedBox(width: 4),

          // 2. Selection Mode Button (Unboxed, matching GroupsScreen)
          AppScaleButton(
            onTap: _enterSelectionMode,
            child: Tooltip(
              message: 'تحديد متعدد',
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Icon(
                    Icons.checklist_rounded,
                    size: 20,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                ),
              ),
            ),
          ),
        ],

        // 3. Archive Button (Unboxed, matching GroupsScreen, auto-hide when archivedCount == 0)
        if (studentsP.archivedCount > 0) ...[
          const SizedBox(width: 4),
          AppScaleButton(
            onTap: () => _showArchivedStudentsSheet(context),
            child: Tooltip(
              message: 'الطلاب المؤرشفون',
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        Icons.archive_outlined,
                        size: 20,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                      ),
                      Positioned(
                        top: -2,
                        right: -2,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.orange,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  PopupMenuItem<StudentSortType> _buildSortMenuItem({
    required StudentSortType type,
    required String title,
    required IconData icon,
    required StudentSortType activeSort,
    required bool isDark,
  }) {
    final isSelected = type == activeSort;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    return PopupMenuItem<StudentSortType>(
      value: type,
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: isSelected ? primaryColor : (isDark ? AppColors.darkMuted : AppColors.muted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.alexandria(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? primaryColor
                    : (isDark ? AppColors.darkText : AppColors.ink),
              ),
            ),
          ),
          if (isSelected) ...[
            const SizedBox(width: 6),
            Icon(Icons.check_rounded, size: 18, color: primaryColor),
          ],
        ],
      ),
    );
  }

  // ── Unified Search & Filter Header ──
  Widget _buildSearchAndFilterHeader(
    BuildContext context,
    bool isDark,
    StudentsProvider studentsP,
    GroupsProvider groupsP,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(child: _buildSearchBar(studentsP, isDark)),
          const SizedBox(width: 8),
          _buildGroupFilterButton(context, isDark, studentsP, groupsP),
        ],
      ),
    );
  }

  // ── Search Bar (direct TextField with explicit single border, no outer Container) ──
  Widget _buildSearchBar(StudentsProvider studentsP, bool isDark) {
    final theme = Theme.of(context);
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    return SizedBox(
      height: 44,
      child: TextField(
        controller: _searchController,
        textAlignVertical: TextAlignVertical.center,
        style: GoogleFonts.alexandria(
          fontSize: 13,
          color: isDark ? AppColors.darkText : AppColors.ink,
        ),
        onChanged: (val) => studentsP.setSearchQuery(val),
        decoration: InputDecoration(
          hintText: 'ابحث باسم الطالب أو رقم الهاتف...',
          hintStyle: GoogleFonts.alexandria(
            fontSize: 12,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: primaryColor,
            size: 20,
          ),
          suffixIcon: studentsP.searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    studentsP.setSearchQuery('');
                  },
                )
              : null,
          filled: true,
          fillColor: theme.cardColor,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cardBorder, width: 1.0),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cardBorder, width: 1.0),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: primaryColor, width: 1.5),
          ),
        ),
      ),
    );
  }

  // ── Group Filter Button ──
  Widget _buildGroupFilterButton(
    BuildContext context,
    bool isDark,
    StudentsProvider studentsP,
    GroupsProvider groupsP,
  ) {
    final hasActiveFilter = studentsP.selectedGroupId != null;
    final activeGroup = hasActiveFilter ? groupsP.getGroupById(studentsP.selectedGroupId!) : null;
    final filterText = activeGroup?.name ?? 'الكل';
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    return AppScaleButton(
      onTap: () => _showGroupFilterBottomSheet(context, isDark, studentsP, groupsP),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: hasActiveFilter
              ? (isDark ? AppColors.darkGreenSoft : AppColors.chipTeal)
              : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasActiveFilter
                ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                : cardBorder,
            width: hasActiveFilter ? 1.2 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.tune_rounded,
              size: 18,
              color: hasActiveFilter
                  ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                  : (isDark ? AppColors.darkText : AppColors.ink),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                filterText,
                style: GoogleFonts.alexandria(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: hasActiveFilter
                      ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                      : (isDark ? AppColors.darkText : AppColors.ink),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Group Filter BottomSheet ──
  void _showGroupFilterBottomSheet(
    BuildContext context,
    bool isDark,
    StudentsProvider studentsP,
    GroupsProvider groupsP,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final groups = groupsP.groups;
        final totalCount = studentsP.allStudents.length;
        final selectedId = studentsP.selectedGroupId;

        return SafeArea(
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
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(Icons.tune_rounded, size: 20, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                    const SizedBox(width: 8),
                    Text(
                      'تصفية الطلاب حسب المجموعة',
                      style: GoogleFonts.changa(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.ink,
                      ),
                    ),
                    const Spacer(),
                    if (selectedId != null)
                      TextButton(
                        onPressed: () {
                          studentsP.setGroupFilter(null);
                          Navigator.pop(ctx);
                        },
                        child: Text(
                          'عرض الكل',
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      // "All Groups" option
                      _buildGroupFilterOption(
                        title: 'جميع المجموعات',
                        subtitle: 'عرض كافة الطلاب المسجلين',
                        count: totalCount,
                        isSelected: selectedId == null,
                        icon: Icons.apps_rounded,
                        isDark: isDark,
                        onTap: () {
                          studentsP.setGroupFilter(null);
                          Navigator.pop(ctx);
                        },
                      ),
                      // Group list
                      ...groups.map((group) {
                        final count = studentsP.getStudentCountForGroup(group.id);
                        final isSelected = selectedId == group.id;
                        IconData icon;
                        switch (group.type) {
                          case GroupType.online:
                            icon = Icons.videocam_rounded;
                            break;
                          case GroupType.center:
                            icon = Icons.domain_rounded;
                            break;
                          case GroupType.other:
                            icon = Icons.groups_rounded;
                            break;
                        }

                        return _buildGroupFilterOption(
                          title: group.name,
                          subtitle: group.type.label,
                          count: count,
                          isSelected: isSelected,
                          icon: icon,
                          isDark: isDark,
                          onTap: () {
                            studentsP.setGroupFilter(group.id);
                            Navigator.pop(ctx);
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGroupFilterOption({
    required String title,
    required String subtitle,
    required int count,
    required bool isSelected,
    required IconData icon,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isSelected
            ? (isDark ? AppColors.darkGreenSoft : AppColors.chipTeal)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: isSelected
            ? Border.all(
                color: isDark ? AppColors.darkPrimary : AppColors.primary,
                width: 1.2,
              )
            : null,
      ),
      child: ListTile(
        dense: true,
        leading: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.15)
                : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isSelected
                ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                : (isDark ? AppColors.darkMuted : AppColors.muted),
          ),
        ),
        title: Text(
          title,
          style: GoogleFonts.alexandria(
            fontSize: 13.5,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
            color: isSelected
                ? (isDark ? AppColors.darkText : AppColors.primary)
                : (isDark ? AppColors.darkText : AppColors.ink),
          ),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.alexandria(
            fontSize: 11,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (count > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  ArabicNumbers.convert(count),
                  style: GoogleFonts.changa(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                ),
              ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Icon(
                Icons.check_circle_rounded,
                color: isDark ? AppColors.darkPrimary : AppColors.primary,
                size: 20,
              ),
            ],
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  Color _getGroupColor(GroupModel? group, bool isDark) {
    if (group == null) {
      return isDark ? AppColors.darkPrimary : AppColors.primary;
    }
    final hash = group.id.hashCode.abs();
    return AppColors.groupPalette[hash % AppColors.groupPalette.length];
  }

  Color _getGroupAvatarTextColor(Color groupColor, bool isDark) {
    if (isDark) {
      return Color.lerp(groupColor, Colors.white, 0.45) ?? groupColor;
    }
    return groupColor;
  }

  Widget _buildStudentCard(
    BuildContext ctx,
    StudentModel student,
    int index,
    int totalCount,
    GroupsProvider groupsP,
    StudentsProvider studentsP,
    bool isDark,
  ) {
    final isSelected = _selectedStudentIds.contains(student.id);
    final group = groupsP.getGroupById(student.groupId);
    final groupName = group?.name ?? 'بدون مجموعة';
    final groupColor = _getGroupColor(group, isDark);
    final avatarTextColor = _getGroupAvatarTextColor(groupColor, isDark);
    final avatarBg = groupColor.withValues(alpha: isDark ? 0.22 : 0.14);
    final hasPhone = student.phone.isNotEmpty || student.parentPhone.isNotEmpty;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    final isFirst = index == 0;
    final isLast = index == totalCount - 1;

    final borderRadius = BorderRadius.vertical(
      top: isFirst ? const Radius.circular(16) : Radius.zero,
      bottom: isLast ? const Radius.circular(16) : Radius.zero,
    );

    final border = Border(
      top: isFirst ? BorderSide(color: cardBorder, width: 1.0) : BorderSide.none,
      bottom: isLast ? BorderSide(color: cardBorder, width: 1.0) : BorderSide.none,
      left: BorderSide(color: cardBorder, width: 1.0),
      right: BorderSide(color: cardBorder, width: 1.0),
    );

    final backgroundColor = isSelected
        ? (isDark
            ? AppColors.darkPrimary.withValues(alpha: 0.16)
            : AppColors.primary.withValues(alpha: 0.08))
        : Theme.of(context).cardColor;

    final cardContent = Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: borderRadius,
        border: border,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: () {
            if (_isSelectionMode) {
              _toggleSelection(student.id);
            } else {
              Navigator.push(
                ctx,
                MaterialPageRoute(
                  builder: (_) => StudentDetailScreen(studentId: student.id),
                ),
              ).then((_) => studentsP.loadStudents());
            }
          },
          onLongPress: () {
            if (!_isSelectionMode) {
              _enterSelectionMode(student.id);
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(
                  children: [
                    // Right (Leading): Group-Tinted Avatar
                    Hero(
                      tag: 'student_avatar_${student.id}',
                      flightShuttleBuilder: AppHeroHelper.flightShuttleBuilder,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: avatarBg,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          student.name.trim().isNotEmpty
                              ? student.name.trim().characters.first
                              : 'ط',
                          style: GoogleFonts.changa(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: avatarTextColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Center (Expanded): Strictly 2 Clean Lines
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Line 1: Student name
                          Text(
                            student.name,
                            style: GoogleFonts.alexandria(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: isDark ? AppColors.darkText : AppColors.ink,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          // Line 2: Group name ONLY with subtle tiny colored group dot
                          Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: group != null ? groupColor : (isDark ? AppColors.darkMuted : AppColors.muted),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  groupName,
                                  style: GoogleFonts.alexandria(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: isDark ? AppColors.darkMuted : AppColors.muted,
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
                    const SizedBox(width: 10),

                    // Left (Trailing): Normal actions or Multi-Select Checkbox
                    if (_isSelectionMode)
                      SizedBox(
                        width: 84,
                        height: 38,
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected
                                  ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                                  : Colors.transparent,
                              border: Border.all(
                                color: isSelected
                                    ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                                    : (isDark ? AppColors.darkMuted : Colors.grey.shade400),
                                width: 1.8,
                              ),
                            ),
                            child: isSelected
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ),
                      )
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 1. WhatsApp / Contact Button
                          TonalIconButton(
                            icon: Icons.chat_bubble_outline_rounded,
                            tooltip: hasPhone ? 'مراسلة واتساب' : 'إضافة رقم للتواصل',
                            onTap: () {
                              if (hasPhone) {
                                ContactHelper.showContactOptions(
                                  ctx,
                                  student,
                                  isWhatsApp: true,
                                  whatsappText: 'السلام عليكم، رسالة بخصوص الطالب ${student.name}${group != null ? ' في مجموعة ${group.name}' : ''}',
                                );
                              } else {
                                Navigator.push(
                                  ctx,
                                  MaterialPageRoute(builder: (_) => AddEditStudentScreen(student: student)),
                                ).then((_) {
                                  if (mounted) studentsP.loadStudents();
                                });
                              }
                            },
                            onLongPress: () {
                              if (hasPhone) {
                                ContactHelper.showWhatsAppTemplateSheet(
                                  ctx,
                                  student,
                                  groupName: groupName,
                                  dueAmount: group != null
                                      ? (group.isPerSession
                                          ? student.calculateDueAmount(group.sessionPrice)
                                          : student.calculateDueAmount(group.monthlyPrice))
                                      : null,
                                );
                              }
                            },
                          ),
                          const SizedBox(width: 8),

                          // 2. Finance Button
                          TonalIconButton(
                            icon: Icons.payments_outlined,
                            tooltip: 'كشف الحساب والماليات',
                            onTap: () => Navigator.push(
                              ctx,
                              MaterialPageRoute(
                                builder: (_) => StudentFinancialDetailsScreen(
                                  student: student,
                                  initialGroupId: student.groupId,
                                ),
                              ),
                            ).then((_) => studentsP.loadStudents()),
                          ),
                        ],
                      ),
                  ],
                ),
              ),

              // Hairline divider between contiguous rows (indented to align with text column)
              if (!isLast)
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 68, end: 14),
                  child: Divider(
                    height: 1,
                    thickness: 0.8,
                    color: cardBorder.withValues(alpha: 0.5),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    if (_isSelectionMode) {
      return cardContent;
    }

    return Dismissible(
      key: ValueKey(student.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        return await ConfirmationDialog.show(
          ctx,
          title: 'حذف الطالب',
          message: 'هل أنت متأكد من حذف الطالب (${student.name}) ونقله للأرشيف؟ تقدر ترجعه في أي وقت.',
          confirmLabel: 'حذف',
          danger: true,
        );
      },
      onDismissed: (direction) async {
        await studentsP.deleteStudent(student.id);
        if (mounted) {
          AppToast.showWarning(
            context,
            'تم حذف الطالب (${student.name}) ونقله للأرشيف',
            belowAppBar: true,
          );
        }
      },
      background: Container(
        decoration: BoxDecoration(
          color: AppColors.red,
          borderRadius: borderRadius,
        ),
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 22),
            const SizedBox(width: 6),
            Text(
              'حذف',
              style: GoogleFonts.changa(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
      child: cardContent,
    );
  }

  Future<void> _showArchivedStudentsSheet(BuildContext context) async {
    final studentsP = context.read<StudentsProvider>();
    final groupsP = context.read<GroupsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => FutureBuilder<List<StudentModel>>(
          future: studentsP.getArchivedStudents(),
          builder: (fCtx, snapshot) {
            final list = snapshot.data ?? [];
            final isLoading = snapshot.connectionState == ConnectionState.waiting;

            return Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.72,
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
                            color: Colors.grey.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: AppColors.orange.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.archive_outlined, color: AppColors.orange, size: 20),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'أرشيف الطلاب',
                            style: GoogleFonts.changa(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: isDark ? AppColors.darkText : AppColors.ink,
                            ),
                          ),
                          const Spacer(),
                          if (!isLoading && list.isNotEmpty)
                            Text(
                              '${ArabicNumbers.convert(list.length)} طالب',
                              style: GoogleFonts.alexandria(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isDark ? AppColors.darkMuted : AppColors.muted,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (isLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: CircularProgressIndicator(color: AppColors.primary),
                          ),
                        )
                      else if (list.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 36),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.inventory_2_outlined, size: 52, color: Colors.grey.shade400),
                                const SizedBox(height: 12),
                                Text(
                                  'الأرشيف فاضي',
                                  style: GoogleFonts.changa(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'الطلاب اللي بتأرشفهم بدل ما تحذفهم بيظهروا هنا.',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.alexandria(
                                    fontSize: 13,
                                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: list.length,
                            separatorBuilder: (context, index) => const Divider(height: 12),
                            itemBuilder: (_, idx) {
                              final st = list[idx];
                              final group = groupsP.groups.where((g) => g.id == st.groupId).firstOrNull;
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: isDark ? 0.25 : 0.12),
                                  child: Text(
                                    st.name.isNotEmpty ? st.name[0] : 'ط',
                                    style: GoogleFonts.changa(fontWeight: FontWeight.bold, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                                  ),
                                ),
                                title: Text(st.name, style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
                                subtitle: Text(
                                  group != null ? group.name : 'الصف ${ArabicNumbers.convert(st.level)}',
                                  style: GoogleFonts.alexandria(fontSize: 12, color: isDark ? AppColors.darkMuted : AppColors.muted),
                                ),
                                trailing: TextButton.icon(
                                  style: TextButton.styleFrom(
                                    backgroundColor: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.12),
                                    foregroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  icon: const Icon(Icons.unarchive_outlined, size: 15),
                                  label: Text(
                                    'استرجاع',
                                    style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                  onPressed: () async {
                                    await studentsP.unarchiveStudent(st.id);
                                    setSheetState(() {});
                                    if (context.mounted) {
                                      AppToast.showSuccess(
                                        context,
                                        'تم استرجاع الطالب "${st.name}" إلى القائمة النشطة',
                                        belowAppBar: true,
                                      );
                                    }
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
        ),
      ),
    );
  }

  void _openAddStudent(BuildContext ctx, GroupsProvider groupsP) {
    Navigator.push(
      ctx,
      MaterialPageRoute(builder: (_) => const AddEditStudentScreen()),
    ).then((_) {
      if (mounted) context.read<StudentsProvider>().loadStudents();
    });
  }
}

