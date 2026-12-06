import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/finance_pdf_service.dart';
import '../../core/widgets/pdf_viewer_screen.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_helper.dart';
import '../../core/widgets/app_animations.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_shimmer.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/group_model.dart';
import '../../data/models/payment_model.dart';
import '../../data/models/student_model.dart';
import '../attendance/attendance_screen.dart';
import '../exams/exams_screen.dart';
import '../finance/subscriptions_screen.dart';
import 'add_edit_group_screen.dart';
import 'group_profile_screen.dart';
import 'groups_provider.dart';
import 'widgets/add_whatsapp_link_dialog.dart';
import 'widgets/cancel_session_sheet.dart';

class GroupsScreen extends StatefulWidget {
  final ValueChanged<bool>? onSelectionModeChanged;

  const GroupsScreen({super.key, this.onSelectionModeChanged});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen>
    with AutomaticKeepAliveClientMixin {
  String _selectedFilter = 'الكل';
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isFabVisible = true;
  bool _isPausedExpanded = false;
  bool _isScrolled = false;

  // Multi-selection state
  bool _isSelectionMode = false;
  final Set<String> _selectedGroupIds = {};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GroupsProvider>().loadGroups();
    });
  }

  void _handleScroll() {
    if (_scrollController.hasClients) {
      final scrolled = _scrollController.offset > 2;
      if (scrolled != _isScrolled) {
        setState(() => _isScrolled = scrolled);
      }
    }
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

  void _enterSelectionMode([String? initialGroupId]) {
    setState(() {
      _isSelectionMode = true;
      if (initialGroupId != null) {
        _selectedGroupIds.add(initialGroupId);
      }
    });
    widget.onSelectionModeChanged?.call(true);
  }

  void _exitSelectionMode() {
    setState(() {
      _selectedGroupIds.clear();
      _isSelectionMode = false;
    });
    widget.onSelectionModeChanged?.call(false);
  }

  void _toggleSelection(String groupId) {
    setState(() {
      if (_selectedGroupIds.contains(groupId)) {
        _selectedGroupIds.remove(groupId);
      } else {
        _selectedGroupIds.add(groupId);
      }
    });
  }

  void _selectAll(List<GroupModel> all) {
    setState(() {
      if (_selectedGroupIds.length == all.length) {
        _selectedGroupIds.clear();
      } else {
        _selectedGroupIds.clear();
        _selectedGroupIds.addAll(all.map((g) => g.id));
      }
    });
  }

  String _formatSelectedCount(int count) {
    if (count == 0) return 'اختر المجموعات';
    final countStr = ArabicNumbers.convert(count);
    if (count == 1) return 'تم تحديد ١ مجموعة';
    if (count >= 2 && count <= 10) return 'تم تحديد $countStr مجموعات';
    return 'تم تحديد $countStr مجموعة';
  }

  Future<void> _bulkPause(GroupsProvider provider) async {
    if (_selectedGroupIds.isEmpty) return;
    await provider.pauseBulkGroups(_selectedGroupIds.toList());
    _exitSelectionMode();
    if (mounted) {
      AppToast.showWarning(
        context,
        'تم إيقاف المجموعات المحددة',
        belowAppBar: true,
      );
    }
  }

  Future<void> _bulkDelete(GroupsProvider provider) async {
    if (_selectedGroupIds.isEmpty) return;

    final count = _selectedGroupIds.length;
    final countStr = ArabicNumbers.convert(count);
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'حذف المجموعات المحددة',
      message: 'هل أنت متأكد من حذف ($countStr) مجموعة؟ (المجموعات التي تحتوي على طلاب لن تُحذف حتى يتم نقلهم)',
      confirmLabel: 'حذف المحدد ($countStr)',
      danger: true,
    );

    if (confirmed == true && mounted) {
      final deleted = await provider.deleteBulkGroups(_selectedGroupIds.toList());
      final deletedStr = ArabicNumbers.convert(deleted);
      _exitSelectionMode();
      if (mounted) {
        final msg = deleted == count
            ? 'تم حذف ($deletedStr) مجموعة بنجاح'
            : 'تم حذف ($deletedStr) مجموعة فارغة، وتخطي الباقي لاحتوائه على طلاب';
        if (deleted > 0 && deleted == count) {
          AppToast.showSuccess(context, msg, belowAppBar: true);
        } else {
          AppToast.showWarning(context, msg, belowAppBar: true);
        }
      }
    }
  }

  List<GroupModel> _filterByQuery(List<GroupModel> list) {
    if (_searchQuery.trim().isEmpty) return list;
    final query = _searchQuery.trim().toLowerCase();
    return list.where((g) {
      final nameMatches = g.name.toLowerCase().contains(query);
      final subjectMatches = (g.subject ?? '').toLowerCase().contains(query);
      final typeMatches = g.type.label.toLowerCase().contains(query);
      final daysMatches = g.days.any((d) => d.day.toLowerCase().contains(query));
      return nameMatches || subjectMatches || typeMatches || daysMatches;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<GroupsProvider>();
    final allGroups = provider.getByType(_selectedFilter);
    final allPausedGroups = provider.getPausedByType(_selectedFilter);

    final groups = _filterByQuery(allGroups);
    final pausedGroups = _filterByQuery(allPausedGroups);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final combinedGroups = [...groups, ...pausedGroups];
    final totalGroupsCount = provider.groups.length + provider.pausedGroups.length;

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
                _formatSelectedCount(_selectedGroupIds.length),
                style: GoogleFonts.changa(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : const Color(0xFFF3EBD6),
                ),
              ),
              actions: [
                IconButton(
                  icon: Icon(
                    _selectedGroupIds.length == combinedGroups.length && combinedGroups.isNotEmpty
                        ? Icons.deselect_rounded
                        : Icons.select_all_rounded,
                    color: isDark ? AppColors.darkText : const Color(0xFFF3EBD6),
                  ),
                  tooltip: _selectedGroupIds.length == combinedGroups.length && combinedGroups.isNotEmpty
                      ? 'إلغاء تحديد الكل'
                      : 'تحديد الكل',
                  onPressed: () => _selectAll(combinedGroups),
                ),
                IconButton(
                  icon: Opacity(
                    opacity: _selectedGroupIds.isNotEmpty ? 1.0 : 0.35,
                    child: const Icon(Icons.pause_circle_outline_rounded, color: Color(0xFFF59E0B)),
                  ),
                  tooltip: _selectedGroupIds.isNotEmpty ? 'إيقاف المجموعات المحددة' : null,
                  onPressed: _selectedGroupIds.isNotEmpty ? () => _bulkPause(provider) : null,
                ),
                IconButton(
                  icon: Opacity(
                    opacity: _selectedGroupIds.isNotEmpty ? 1.0 : 0.35,
                    child: const Icon(Icons.delete_sweep_rounded, color: Color(0xFFEF4444)),
                  ),
                  tooltip: _selectedGroupIds.isNotEmpty ? 'حذف المجموعات المحددة' : null,
                  onPressed: _selectedGroupIds.isNotEmpty ? () => _bulkDelete(provider) : null,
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
              title: _buildClearHeader(context, isDark, provider, combinedGroups, totalGroupsCount),
            ),
      body: provider.loading
          ? const AppSkeletonList(itemCount: 5, cardHeight: 100)
          : provider.error != null
              ? AppErrorState(
                  message: provider.error!,
                  subtitle: 'تعذر جلب قائمة المجموعات، يرجى المحاولة مرة أخرى',
                  onRetry: () => provider.loadGroups(),
                )
              : Column(
                  children: [
                    // Search Bar + Filter Button (hidden in Empty State & Multi-Select Mode)
                    if (!_isSelectionMode && totalGroupsCount > 0)
                      _buildSearchAndFilterHeader(context, isDark, provider, combinedGroups),

                    // Groups List / Empty State
                    Expanded(
                      child: totalGroupsCount == 0
                          ? EmptyState(
                              icon: Icons.groups_rounded,
                              message: 'لسه معندكش مجموعات',
                              subtitle: 'أنشئ أول مجموعة وحدد مواعيدها عشان تبدأ تتابع حضور طلابك.',
                              actionLabel: 'إنشاء أول مجموعة',
                              onAction: () => _openAddGroup(context),
                            )
                          : combinedGroups.isEmpty
                              ? EmptyState(
                                  icon: Icons.search_off_rounded,
                                  message: 'مفيش نتائج مطابقة',
                                  subtitle: _searchQuery.isNotEmpty
                                      ? 'تأكد من كتابة الاسم أو المادة بشكل صحيح، أو امسح البحث.'
                                      : 'لا توجد مجموعات تطابق نوع التصفية المحدد.',
                                  action: TextButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _searchQuery = '';
                                        _searchController.clear();
                                        _selectedFilter = 'الكل';
                                      });
                                    },
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                    label: Text(
                                      'عرض كل المجموعات',
                                      style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                )
                              : RefreshIndicator(
                                  onRefresh: () => provider.loadGroups(),
                                  color: Theme.of(context).primaryColor,
                                  child: ListView(
                                    controller: _scrollController,
                                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                                    children: [

                              // Active groups
                              ...groups.indexed.map((entry) {
                                final card = _buildDismissibleGroupCard(context, entry.$2, provider, isDark);
                                return entry.$1 < 10
                                    ? card
                                        .animate()
                                        .fadeIn(duration: 250.ms, delay: Duration(milliseconds: 25 * entry.$1))
                                        .slideY(begin: 0.05, end: 0, curve: Curves.easeOutCubic)
                                    : card;
                              }),

                              // Paused groups section (collapsible, collapsed by default)
                              if (pausedGroups.isNotEmpty) ...[
                                () {
                                  final isExpanded = _isPausedExpanded ||
                                      (_searchQuery.trim().isNotEmpty && groups.isEmpty && pausedGroups.isNotEmpty);
                                  return Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      const SizedBox(height: 16),
                                      InkWell(
                                        onTap: () {
                                          setState(() {
                                            _isPausedExpanded = !isExpanded;
                                          });
                                        },
                                        borderRadius: BorderRadius.circular(10),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.pause_circle_outline_rounded,
                                                size: 16,
                                                color: AppColors.orange,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'المجموعات المتوقفة (${ArabicNumbers.convert(pausedGroups.length)})',
                                                style: GoogleFonts.changa(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.orange,
                                                ),
                                              ),
                                              const Spacer(),
                                              AnimatedRotation(
                                                turns: isExpanded ? 0.5 : 0.0,
                                                duration: const Duration(milliseconds: 200),
                                                child: Icon(
                                                  Icons.keyboard_arrow_down_rounded,
                                                  size: 20,
                                                  color: AppColors.orange,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      AnimatedCrossFade(
                                        firstChild: const SizedBox.shrink(),
                                        secondChild: Column(
                                          children: [
                                            const SizedBox(height: 6),
                                            ...pausedGroups.indexed.map((entry) {
                                              final card = _buildDismissibleGroupCard(
                                                context,
                                                entry.$2,
                                                provider,
                                                isDark,
                                                isPaused: true,
                                              );
                                              return entry.$1 < 10
                                                  ? card
                                                      .animate()
                                                      .fadeIn(duration: 250.ms, delay: Duration(milliseconds: 25 * entry.$1))
                                                      .slideY(begin: 0.05, end: 0, curve: Curves.easeOutCubic)
                                                  : card;
                                            }),
                                          ],
                                        ),
                                        crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                                        duration: const Duration(milliseconds: 250),
                                      ),
                                    ],
                                  );
                                }(),
                              ],
                            ],
                          ),
                        ),
                ),
              ],
            ),
      // Clean, elevated FAB sitting seamlessly above the bottom navigation bar
      floatingActionButton: (_isSelectionMode || totalGroupsCount == 0)
          ? null
          : AnimatedSlide(
              duration: const Duration(milliseconds: 250),
              offset: _isFabVisible ? Offset.zero : const Offset(0, 2),
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: _isFabVisible ? 1.0 : 0.0,
                child: AppScaleButton(
                  onTap: () => _openAddGroup(context),
                  child: IgnorePointer(
                    child: FloatingActionButton.extended(
                      onPressed: () {},
                      backgroundColor: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
                      icon: Icon(
                        Icons.add_rounded,
                        color: isDark ? AppColors.darkOnPrimary : const Color(0xFFF3EBD6),
                      ),
                      label: Text(
                        'مجموعة جديدة',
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

  String _formatHeaderSubtitle(int groupsCount, int studentsCount) {
    final groupsPart = ArabicNumbers.formatGroupsCount(groupsCount);
    final studentsPart = studentsCount == 0 ? 'بدون طلاب' : ArabicNumbers.formatStudentsCount(studentsCount);
    return '$groupsPart · $studentsPart';
  }

  // ── Clear, Elegant Page Header Consistent with App ──
  Widget _buildClearHeader(
    BuildContext context,
    bool isDark,
    GroupsProvider provider,
    List<GroupModel> combinedGroups,
    int totalGroupsCount,
  ) {
    return Row(
      children: [
        Icon(
          Icons.groups_rounded,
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
                'إدارة المجموعات',
                style: GoogleFonts.changa(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : AppColors.ink,
                  height: 1.15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (totalGroupsCount > 0) ...[
                const SizedBox(height: 2),
                Text(
                  _formatHeaderSubtitle(totalGroupsCount, provider.totalStudentsCount),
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
        if (combinedGroups.isNotEmpty) ...[
          const SizedBox(width: 8),

          // 1. Sort Popup Button (Unboxed, clean borderless icon button)
          PopupMenuButton<GroupSortType>(
            tooltip: 'ترتيب المجموعات',
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                color: isDark ? AppColors.darkBorder : context.customColors.cardBorder,
              ),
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
            onSelected: (val) => provider.setSortType(val),
            itemBuilder: (_) => [
              _buildSortMenuItem(
                type: GroupSortType.byDate,
                title: 'حسب التاريخ',
                icon: Icons.access_time_rounded,
                activeSort: provider.sortType,
                isDark: isDark,
              ),
              _buildSortMenuItem(
                type: GroupSortType.byName,
                title: 'حسب الاسم',
                icon: Icons.sort_by_alpha_rounded,
                activeSort: provider.sortType,
                isDark: isDark,
              ),
              _buildSortMenuItem(
                type: GroupSortType.byStudentCount,
                title: 'حسب عدد الطلاب',
                icon: Icons.people_outline_rounded,
                activeSort: provider.sortType,
                isDark: isDark,
              ),
            ],
          ),

          const SizedBox(width: 4),

          // 2. Selection Mode Button (Unboxed, clean borderless icon button)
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
      ],
    );
  }

  PopupMenuItem<GroupSortType> _buildSortMenuItem({
    required GroupSortType type,
    required String title,
    required IconData icon,
    required GroupSortType activeSort,
    required bool isDark,
  }) {
    final isSelected = activeSort == type;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;

    return PopupMenuItem<GroupSortType>(
      value: type,
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: isSelected
                ? primaryColor
                : (isDark ? AppColors.darkMuted : AppColors.muted),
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
            const SizedBox(width: 8),
            Icon(
              Icons.check_rounded,
              size: 18,
              color: primaryColor,
            ),
          ],
        ],
      ),
    );
  }

  // ── Search & Filter Header ──
  Widget _buildSearchAndFilterHeader(
    BuildContext context,
    bool isDark,
    GroupsProvider provider,
    List<GroupModel> combinedGroups,
  ) {
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          bottom: BorderSide(
            color: _isScrolled
                ? cardBorder.withValues(alpha: 0.5)
                : Colors.transparent,
            width: 1.0,
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Row(
        children: [
          Expanded(child: _buildSearchBar(isDark)),
          const SizedBox(width: 8),
          _buildFilterButton(context, isDark, provider, combinedGroups),
        ],
      ),
    );
  }

  // ── Search Bar (direct TextField with explicit single border, no outer Container) ──
  Widget _buildSearchBar(bool isDark) {
    final theme = Theme.of(context);
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    return SizedBox(
      height: 44,
      child: TextField(
        controller: _searchController,
        textAlignVertical: TextAlignVertical.center,
        style: GoogleFonts.alexandria(
          fontSize: 13.5,
          color: isDark ? AppColors.darkText : AppColors.ink,
        ),
        onChanged: (val) {
          setState(() => _searchQuery = val);
        },
        decoration: InputDecoration(
          hintText: 'ابحث عن مجموعة، مادة، أو يوم...',
          hintStyle: GoogleFonts.alexandria(
            fontSize: 12,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            color: primaryColor,
            size: 20,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const AnimatedStateIcon(icon: Icons.clear_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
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

  // ── Filter Button (shows active filter and opens bottom sheet) ──
  Widget _buildFilterButton(
    BuildContext context,
    bool isDark,
    GroupsProvider provider,
    List<GroupModel> combinedGroups,
  ) {
    final hasActiveFilter = _selectedFilter != 'الكل';
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    return AppScaleButton(
      onTap: () => _showFilterBottomSheet(context, isDark, provider, combinedGroups),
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
            Text(
              _selectedFilter,
              style: GoogleFonts.alexandria(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: hasActiveFilter
                    ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                    : (isDark ? AppColors.darkText : AppColors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Filter BottomSheet ──
  void _showFilterBottomSheet(
    BuildContext context,
    bool isDark,
    GroupsProvider provider,
    List<GroupModel> combinedGroups,
  ) {
    final allCount = provider.groups.length + provider.pausedGroups.length;
    final allList = [...provider.groups, ...provider.pausedGroups];

    final options = [
      {'label': 'الكل', 'icon': Icons.apps_rounded, 'count': allCount},
      {'label': 'سنتر', 'icon': Icons.domain_rounded, 'count': allList.where((g) => g.type == GroupType.center).length},
      {'label': 'أونلاين', 'icon': Icons.videocam_rounded, 'count': allList.where((g) => g.type == GroupType.online).length},
      {'label': 'أخرى', 'icon': Icons.more_horiz_rounded, 'count': allList.where((g) => g.type == GroupType.other).length},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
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
                    Icon(
                      Icons.tune_rounded,
                      size: 20,
                      color: isDark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'تصفية نوع المجموعات',
                      style: GoogleFonts.changa(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.ink,
                      ),
                    ),
                    const Spacer(),
                    if (_selectedFilter != 'الكل')
                      TextButton(
                        onPressed: () {
                          setState(() => _selectedFilter = 'الكل');
                          Navigator.pop(ctx);
                        },
                        child: Text(
                          'إعادة تعيين',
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
                ...options.map((opt) {
                  final label = opt['label'] as String;
                  final icon = opt['icon'] as IconData;
                  final count = opt['count'] as int;
                  final isSelected = _selectedFilter == label;
                  final primaryColor = isDark ? AppColors.darkPrimary : AppColors.primary;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? (isDark ? AppColors.darkGreenSoft : AppColors.chipTeal)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: isSelected
                          ? Border.all(color: primaryColor, width: 1.2)
                          : null,
                    ),
                    child: ListTile(
                      dense: true,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? primaryColor.withValues(alpha: 0.15)
                              : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          icon,
                          size: 18,
                          color: isSelected
                              ? primaryColor
                              : (isDark ? AppColors.darkMuted : AppColors.muted),
                        ),
                      ),
                      title: Text(
                        label,
                        style: GoogleFonts.alexandria(
                          fontSize: 13.5,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected
                              ? primaryColor
                              : (isDark ? AppColors.darkText : AppColors.ink),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (count > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.black.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                ArabicNumbers.convert(count),
                                style: GoogleFonts.alexandria(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected
                                      ? primaryColor
                                      : (isDark ? AppColors.darkMuted : AppColors.muted),
                                ),
                              ),
                            ),
                          if (isSelected) ...[
                            if (count > 0) const SizedBox(width: 8),
                            Icon(
                              Icons.check_circle_rounded,
                              color: primaryColor,
                              size: 20,
                            ),
                          ],
                        ],
                      ),
                      onTap: () {
                        setState(() => _selectedFilter = label);
                        Navigator.pop(ctx);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Group Card (Swipe gestures removed per user request) ──
  Widget _buildDismissibleGroupCard(BuildContext ctx, GroupModel group,
      GroupsProvider provider, bool isDark, {bool isPaused = false}) {
    return _buildModernCompactGroupCard(ctx, group, provider, isDark, isPaused: isPaused);
  }

  String _formatGroupDays(List<GroupDay> days) {
    if (days.isEmpty) return 'بدون مواعيد';
    final names = days.map((d) => d.day.trim()).where((s) => s.isNotEmpty).toList();
    if (names.isEmpty) return 'بدون مواعيد';
    if (names.length == 1) return names.first;
    if (names.length == 2) return '${names[0]} و${names[1]}';
    return '${names.sublist(0, names.length - 1).join("، ")} و${names.last}';
  }

  // ── Modern Spacious Group Card (Clean 3-Line Hierarchy & Direct Actions) ──
  Widget _buildModernCompactGroupCard(
    BuildContext ctx,
    GroupModel group,
    GroupsProvider provider,
    bool isDark, {
    bool isPaused = false,
  }) {
    final studentsCount = provider.getStudentCount(group.id);
    final isSelected = _selectedGroupIds.contains(group.id);
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final primaryColor = Theme.of(ctx).colorScheme.primary;

    final todayArabic = AppDateUtils.arabicDayName(DateTime.now());
    final hasSessionToday = group.days.any((d) => d.day.trim() == todayArabic.trim());
    final todaySessionDay = hasSessionToday
        ? group.days.firstWhere((d) => d.day.trim() == todayArabic.trim())
        : null;

    // Borderless quiet inline status indicator next to the group name
    Widget? statusBadge;
    if (isPaused) {
      final amberColor = isDark ? AppColors.darkOrange : AppColors.orange;
      statusBadge = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: amberColor,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'متوقفة',
            style: GoogleFonts.alexandria(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: amberColor,
            ),
          ),
        ],
      );
    } else if (hasSessionToday) {
      final timeStr = todaySessionDay?.time.trim() ?? '';
      final timeLabel = timeStr.isNotEmpty
          ? 'النهاردة ${ArabicNumbers.formatTime12(timeStr)}'
          : 'النهاردة';
      statusBadge = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: primaryColor,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            timeLabel,
            style: GoogleFonts.alexandria(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: primaryColor,
            ),
          ),
        ],
      );
    }

    // Row 2: Subject, Location & Price
    final metaParts = <String>[];
    if (group.subject != null && group.subject!.trim().isNotEmpty) {
      metaParts.add(group.subject!.trim());
    }
    metaParts.add(group.type.label);
    final price = group.isPerSession ? group.sessionPrice : group.monthlyPrice;
    if (price > 0) {
      final period = group.isPerSession ? 'حصة' : 'شهر';
      metaParts.add('${ArabicNumbers.formatCurrency(price)}/$period');
    }
    final metaText = metaParts.join(' · ');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? (isDark ? AppColors.darkPrimary : AppColors.primary)
              : (isPaused ? AppColors.orange.withValues(alpha: 0.35) : cardBorder),
          width: isSelected ? 2.0 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isSelected
                ? (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.15)
                : Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onLongPress: () {
            if (!_isSelectionMode) {
              _enterSelectionMode(group.id);
            }
          },
          onTap: () {
            if (_isSelectionMode) {
              _toggleSelection(group.id);
            } else {
              Navigator.push(
                ctx,
                MaterialPageRoute(
                  builder: (_) => GroupProfileScreen(group: group),
                ),
              ).then((_) {
                if (mounted) provider.loadGroups();
              });
            }
          },
          child: Opacity(
            opacity: isPaused ? 0.9 : 1.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Row 1: Group Name + Single Status Badge + Menu / Selection ──
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                group.name,
                                style: GoogleFonts.changa(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  color: isPaused
                                      ? (isDark ? AppColors.darkMuted : AppColors.muted)
                                      : (isDark ? AppColors.darkText : AppColors.ink),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (statusBadge != null) ...[
                              const SizedBox(width: 8),
                              statusBadge,
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_isSelectionMode)
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                          child: Icon(
                            isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                            key: ValueKey<bool>(isSelected),
                            color: isSelected
                                ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                                : (isDark ? AppColors.darkMuted : Colors.grey.shade400),
                            size: 24,
                          ),
                        )
                      else
                        _buildGroupPopupMenu(ctx, group, provider, isDark, isPaused),
                    ],
                  ),

                  // ── Row 2: Subject, Location & Price (Calm muted line, no pills) ──
                  if (metaText.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      metaText,
                      style: GoogleFonts.alexandria(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],

                  // ── Row 3: Schedule & Students Count ──
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        size: 14,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          _formatGroupDays(group.days),
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isDark ? AppColors.darkMuted : AppColors.muted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Icon(
                        Icons.people_outline_rounded,
                        size: 14,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        studentsCount == 0 ? 'بدون طلاب' : ArabicNumbers.formatStudentsCount(studentsCount),
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.darkMuted : AppColors.muted,
                        ),
                      ),
                    ],
                  ),

                  // ── Footer: Slimmer Action Bar ──
                  if (!_isSelectionMode) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: (isDark ? AppColors.darkBorder : context.customColors.cardBorder).withValues(alpha: 0.5),
                      ),
                    ),
                    if (!isPaused) ...[
                      () {
                        final Color attendanceBg;
                        final Color attendanceFg;
                        final double attendanceOpacity;
                        final FontWeight attendanceWeight;

                        if (studentsCount == 0) {
                          attendanceBg = isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.black.withValues(alpha: 0.035);
                          attendanceFg = isDark ? AppColors.darkMuted : AppColors.muted;
                          attendanceOpacity = 0.55;
                          attendanceWeight = FontWeight.w600;
                        } else if (hasSessionToday) {
                          attendanceBg = primaryColor.withValues(alpha: isDark ? 0.14 : 0.10);
                          attendanceFg = primaryColor;
                          attendanceOpacity = 1.0;
                          attendanceWeight = FontWeight.w700;
                        } else {
                          attendanceBg = isDark
                              ? Colors.white.withValues(alpha: 0.07)
                              : Colors.black.withValues(alpha: 0.045);
                          attendanceFg = isDark ? AppColors.darkText : AppColors.ink;
                          attendanceOpacity = 1.0;
                          attendanceWeight = FontWeight.w700;
                        }

                        return Row(
                          children: [
                            // Quick Attendance Button
                            Expanded(
                              flex: 3,
                              child: Opacity(
                                opacity: attendanceOpacity,
                                child: AppScaleButton(
                                  onTap: () {
                                    Navigator.push(
                                      ctx,
                                      MaterialPageRoute(
                                        builder: (_) => AttendanceScreen(
                                          groupId: group.id,
                                          groupName: group.name,
                                        ),
                                      ),
                                    ).then((_) {
                                      if (mounted) provider.loadGroups();
                                    });
                                  },
                                  child: Container(
                                    height: 38.0,
                                    decoration: BoxDecoration(
                                      color: attendanceBg,
                                      borderRadius: BorderRadius.circular(10.0),
                                    ),
                                    alignment: Alignment.center,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.how_to_reg_rounded,
                                          size: 18,
                                          color: attendanceFg,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'تحضير',
                                          style: GoogleFonts.changa(
                                            fontSize: 12.5,
                                            fontWeight: attendanceWeight,
                                            color: attendanceFg,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Direct WhatsApp Button (Lightweight borderless tonal action)
                            TonalIconButton(
                              icon: Icons.chat_bubble_outline_rounded,
                              tooltip: group.hasWhatsAppLink ? 'جروب واتساب' : 'إضافة رابط واتساب',
                              color: isDark ? AppColors.darkMuted : AppColors.muted,
                              backgroundColor: isDark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.black.withValues(alpha: 0.035),
                              onTap: () => GroupWhatsAppHelper.openOrAddWhatsAppGroup(
                                ctx,
                                group,
                                onUpdated: () => provider.loadGroups(),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Direct Finances Button (Lightweight borderless tonal action)
                            TonalIconButton(
                              icon: Icons.payments_outlined,
                              tooltip: 'ماليات المجموعة',
                              color: isDark ? AppColors.darkMuted : AppColors.muted,
                              backgroundColor: isDark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.black.withValues(alpha: 0.035),
                              onTap: () {
                                Navigator.push(
                                  ctx,
                                  MaterialPageRoute(
                                    builder: (_) => SubscriptionsScreen(
                                      initialGroupId: group.id,
                                      groupName: group.name,
                                    ),
                                  ),
                                ).then((_) {
                                  if (mounted) provider.loadGroups();
                                });
                              },
                            ),
                          ],
                        );
                      }(),
                    ]
                    else
                      // Reactivate Button for Paused Groups
                      AppScaleButton(
                        onTap: () async {
                          await provider.restoreGroup(group.id);
                          if (ctx.mounted) {
                            AppToast.showSuccess(
                              ctx,
                              'تمت إعادة تفعيل مجموعة ${group.name}',
                              belowAppBar: true,
                            );
                          }
                        },
                        child: Container(
                          height: 38.0,
                          decoration: BoxDecoration(
                            color: (isDark ? AppColors.darkOrange : AppColors.orange).withValues(alpha: isDark ? 0.16 : 0.12),
                            borderRadius: BorderRadius.circular(10.0),
                          ),
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.play_arrow_rounded,
                                size: 19,
                                color: isDark ? AppColors.darkOrange : AppColors.orange,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'إعادة تفعيل',
                                style: GoogleFonts.changa(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? AppColors.darkOrange : AppColors.orange,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupPopupMenu(
    BuildContext ctx,
    GroupModel group,
    GroupsProvider provider,
    bool isDark,
    bool isPaused,
  ) {
    return PopupMenuButton<String>(
      icon: Icon(
        Icons.more_vert_rounded,
        size: 20,
        color: isDark ? AppColors.darkMuted : AppColors.muted,
      ),
      tooltip: 'خيارات المجموعة',
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (action) async {
        switch (action) {
          case 'profile':
            Navigator.push(
              ctx,
              MaterialPageRoute(
                builder: (_) => GroupProfileScreen(group: group),
              ),
            ).then((_) {
              if (mounted) provider.loadGroups();
            });
            break;
          case 'attendance':
            Navigator.push(
              ctx,
              MaterialPageRoute(
                builder: (_) => AttendanceScreen(
                  groupId: group.id,
                  groupName: group.name,
                ),
              ),
            ).then((_) {
              if (mounted) provider.loadGroups();
            });
            break;
          case 'edit':
            _openEditGroup(ctx, group);
            break;
          case 'exams':
            Navigator.push(
              ctx,
              MaterialPageRoute(
                builder: (_) => ExamsScreen(
                  groupId: group.id,
                  groupName: group.name,
                ),
              ),
            );
            break;
          case 'cancel_session':
            CancelSessionSheet.show(ctx, group: group);
            break;
          case 'pdf':
            _exportGroupToPdf(group);
            break;
          case 'whatsapp':
            GroupWhatsAppHelper.openOrAddWhatsAppGroup(
              ctx,
              group,
              onUpdated: () => provider.loadGroups(),
            );
            break;
          case 'share_whatsapp':
            if (group.hasWhatsAppLink) {
              SharePlus.instance.share(
                ShareParams(
                  text: 'رابط الانضمام لجروب ${group.name} على واتساب:\n${group.whatsappLink}',
                  subject: 'جروب واتساب ${group.name}',
                ),
              );
            }
            break;
          case 'toggle_pause':
            if (isPaused) {
              await provider.restoreGroup(group.id);
              if (ctx.mounted) {
                AppToast.showSuccess(
                  ctx,
                  'تمت إعادة تفعيل مجموعة ${group.name}',
                  belowAppBar: true,
                );
              }
            } else {
              await provider.pauseGroup(group.id);
              if (ctx.mounted) {
                AppToast.showWarning(
                  ctx,
                  'تم إيقاف مجموعة ${group.name} مؤقتاً',
                  belowAppBar: true,
                );
              }
            }
            break;
          case 'delete':
            await _confirmDeleteWithOptions(ctx, group, provider);
            break;
        }
      },
      itemBuilder: (_) => [
        _menuItem('profile', 'بروفايل المجموعة', Icons.account_box_outlined, AppColors.primary),
        _menuItem('attendance', 'تسجيل الحضور', Icons.how_to_reg_rounded, AppColors.green),
        _menuItem('edit', 'تعديل المجموعة', Icons.edit_outlined, AppColors.primary),
        _menuItem('exams', 'الاختبارات والدرجات', Icons.quiz_outlined, AppColors.info),
        if (!isPaused)
          _menuItem('cancel_session', 'إلغاء حصة ومراسلة', Icons.event_busy_rounded, AppColors.orange),
        _menuItem('pdf', 'تصدير تقرير PDF', Icons.picture_as_pdf_outlined, const Color(0xFF1E7E34)),
        _menuItem(
          'whatsapp',
          group.hasWhatsAppLink ? 'فتح جروب الواتساب' : 'إضافة رابط واتساب',
          Icons.chat_bubble_outline_rounded,
          const Color(0xFF25D366),
        ),
        if (group.hasWhatsAppLink)
          _menuItem('share_whatsapp', 'مشاركة رابط الجروب', Icons.share_outlined, AppColors.primary),
        const PopupMenuDivider(),
        _menuItem(
          'toggle_pause',
          isPaused ? 'إعادة تفعيل' : 'إيقاف مؤقت',
          isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
          isPaused ? AppColors.green : AppColors.orange,
        ),
        _menuItem('delete', 'حذف المجموعة', Icons.delete_outline_rounded, AppColors.error),
      ],
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    String label,
    IconData icon,
    Color color,
  ) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Text(
            label,
            style: GoogleFonts.alexandria(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color == AppColors.error ? AppColors.error : null,
            ),
          ),
        ],
      ),
    );
  }

  void _openAddGroup(BuildContext ctx) {
    Navigator.push(
      ctx,
      MaterialPageRoute(builder: (_) => const AddEditGroupScreen()),
    ).then((_) {
      if (mounted) context.read<GroupsProvider>().loadGroups();
    });
  }

  void _openEditGroup(BuildContext ctx, GroupModel group) {
    Navigator.push(
      ctx,
      MaterialPageRoute(builder: (_) => AddEditGroupScreen(group: group)),
    ).then((_) {
      if (mounted) context.read<GroupsProvider>().loadGroups();
    });
  }

  Future<void> _exportGroupToPdf(GroupModel group) async {
    try {
      AppToast.showInfo(context, 'جاري التصدير إلى PDF...', belowAppBar: true);

      final db = DatabaseHelper();
      final studentsData = await db.query(AppConstants.tableStudents, where: 'group_id = ?', whereArgs: [group.id]);
      final students = studentsData.map((s) => StudentModel.fromMap(s)).toList();

      final attendanceData = await db.query(AppConstants.tableAttendance, where: 'group_id = ?', whereArgs: [group.id]);
      final attendance = attendanceData.map((a) => AttendanceModel.fromMap(a)).toList();

      final examsData = await db.query(AppConstants.tableExams, where: 'group_id = ?', whereArgs: [group.id]);
      final exams = examsData.map((e) => ExamModel.fromMap(e)).toList();

      final List<ExamResultModel> examResults = [];
      for (final exam in exams) {
        final resultsData = await db.query(AppConstants.tableExamResults, where: 'exam_id = ?', whereArgs: [exam.id]);
        examResults.addAll(resultsData.map((r) => ExamResultModel.fromMap(r)));
      }

      final paymentsData = await db.query(AppConstants.tablePayments, where: 'group_id = ?', whereArgs: [group.id]);
      final payments = paymentsData.map((p) => PaymentModel.fromMap(p)).toList();

      final file = await FinancePdfService().exportGroupToPdf(
        group: group,
        students: students,
        attendanceRecords: attendance,
        exams: exams,
        examResults: examResults,
        payments: payments,
      );

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PdfViewerScreen(
              file: file,
              title: 'تقرير مجموعة: ${group.name}',
              defaultFileName: 'group_${group.name}.pdf',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'فشل التصدير: $e', belowAppBar: true);
      }
    }
  }

  Future<bool> _confirmDeleteWithOptions(
      BuildContext ctx, GroupModel group, GroupsProvider provider) async {
    final studentsCount = provider.getStudentCount(group.id);

    if (studentsCount > 0) {
      final action = await showDialog<String>(
        context: ctx,
        builder: (dCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.warning_amber_rounded, color: AppColors.orange, size: 24),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'حذف مجموعة "${group.name}"',
                  style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).brightness == Brightness.dark
                      ? const Color(0xFF1B2721)
                      : const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.orange.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.people_alt_rounded, color: AppColors.orange, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'هذه المجموعة تحتوي على ${ArabicNumbers.convert(studentsCount)} طالب.\nماذا تريد أن تفعل بالطلاب؟',
                        style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Option 1: Transfer students then delete
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(dCtx, 'transfer'),
                icon: const Icon(Icons.swap_horiz_rounded, color: Color(0xFF2563EB), size: 20),
                label: Text(
                  'نقل الطلاب لمجموعة أخرى ثم الحذف',
                  style: GoogleFonts.alexandria(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF2563EB),
                    fontSize: 13,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                  side: const BorderSide(color: Color(0xFF2563EB), width: 1.2),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              // Option 2: Delete group with students
              ElevatedButton.icon(
                onPressed: () => Navigator.pop(dCtx, 'delete_all'),
                icon: const Icon(Icons.delete_forever_rounded, size: 20),
                label: Text(
                  'حذف المجموعة مع جميع الطلاب',
                  style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx, 'cancel'),
              child: Text('إلغاء', style: GoogleFonts.alexandria(color: Colors.grey)),
            ),
          ],
        ),
      );

      if (action == 'transfer') {
        if (!ctx.mounted) return false;
        await _showTransferAndConfirmDeleteDialog(ctx, group, studentsCount, provider);
      } else if (action == 'delete_all') {
        if (!ctx.mounted) return false;
        final confirmDeleteAll = await ConfirmationDialog.show(
          ctx,
          title: 'تأكيد الحذف مع الطلاب',
          message:
              'هل أنت متأكد من حذف مجموعة "${group.name}" وجميع طلابها (${ArabicNumbers.convert(studentsCount)} طالب)؟ ستُنقل البيانات إلى سلة المحذوفات.',
          confirmLabel: 'حذف المجموعة والطلاب',
          danger: true,
        );
        if (confirmDeleteAll == true) {
          await provider.deleteGroupWithStudents(group.id);
          if (ctx.mounted) {
            AppToast.showWarning(
              ctx,
              'تم حذف المجموعة وطلابها ونقلهم لسلة المحذوفات',
              belowAppBar: true,
            );
          }
          return true;
        }
      }
      return false;
    }

    final confirmed = await ConfirmationDialog.show(
      ctx,
      title: 'حذف المجموعة',
      message:
          'هل أنت متأكد من حذف مجموعة "${group.name}"؟ ستُنقل إلى سلة المحذوفات.',
      confirmLabel: 'حذف نهائي',
      danger: true,
    );
    if (confirmed == true) {
      await provider.deleteGroup(group.id);
      if (ctx.mounted) {
        AppToast.showWarning(
          ctx,
          'تم نقل المجموعة إلى سلة المحذوفات',
          belowAppBar: true,
        );
      }
      return true;
    }
    return false;
  }

  Future<void> _showTransferAndConfirmDeleteDialog(
    BuildContext ctx,
    GroupModel sourceGroup,
    int studentsCount,
    GroupsProvider provider,
  ) async {
    final otherGroups = provider.groups.where((g) => g.id != sourceGroup.id).toList();
    if (otherGroups.isEmpty) {
      if (ctx.mounted) {
        AppToast.showWarning(
          ctx,
          'لا توجد مجموعات أخرى لنقل الطلاب إليها. أنشئ مجموعة أخرى أولاً.',
          belowAppBar: true,
        );
      }
      return;
    }

    String? selectedTargetGroupId = otherGroups.first.id;

    final confirmed = await showDialog<bool>(
      context: ctx,
      builder: (tCtx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'اختر المجموعة البديلة',
              style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'سيتم نقل (${ArabicNumbers.convert(studentsCount)}) طالب من "${sourceGroup.name}" إلى المجموعة المحددة أدناه ثم حذف المجموعة:',
                  style: GoogleFonts.alexandria(fontSize: 13),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                Container(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: SingleChildScrollView(
                    child: Column(
                      children: otherGroups.map((target) {
                        final isSelected = selectedTargetGroupId == target.id;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? (Theme.of(dialogCtx).brightness == Brightness.dark
                                    ? AppColors.darkSecondaryContainer
                                    : AppColors.chipTeal)
                                : Theme.of(dialogCtx).cardColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected ? AppColors.primary : Colors.grey.withValues(alpha: 0.3),
                              width: isSelected ? 1.5 : 0.8,
                            ),
                          ),
                          child: InkWell(
                            onTap: () {
                              setDialogState(() {
                                selectedTargetGroupId = target.id;
                              });
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              child: Row(
                                children: [
                                  Icon(
                                    isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                    color: isSelected ? AppColors.primary : Colors.grey,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          target.name,
                                          style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold),
                                        ),
                                        Text(
                                          '${target.subject ?? ""} · ${ArabicNumbers.convert(provider.getStudentCount(target.id))} طالب حالياً',
                                          style: GoogleFonts.alexandria(fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(tCtx, false),
                child: Text('إلغاء', style: GoogleFonts.alexandria()),
              ),
              ElevatedButton.icon(
                onPressed: selectedTargetGroupId != null
                    ? () => Navigator.pop(tCtx, true)
                    : null,
                icon: const Icon(Icons.check_rounded, size: 18),
                label: Text('تأكيد النقل والحذف', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true && selectedTargetGroupId != null) {
      final targetGroup = otherGroups.firstWhere((g) => g.id == selectedTargetGroupId);
      await provider.transferStudentsAndDeleteGroup(
        fromGroupId: sourceGroup.id,
        toGroupId: selectedTargetGroupId!,
      );
      if (ctx.mounted) {
        AppToast.showSuccess(
          ctx,
          'تم نقل الطلاب إلى "${targetGroup.name}" وحذف مجموعة "${sourceGroup.name}"',
          belowAppBar: true,
        );
      }
    }
  }
}

