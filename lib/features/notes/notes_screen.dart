import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/models/note_model.dart';
import '../groups/groups_provider.dart';
import '../students/students_provider.dart';
import 'add_note_screen.dart';
import 'note_colors.dart';
import 'notes_provider.dart';

class NotesScreen extends StatefulWidget {
  final String? initialStudentId;
  final String? initialGroupId;

  const NotesScreen({
    super.key,
    this.initialStudentId,
    this.initialGroupId,
  });

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notesP = context.read<NotesProvider>();
      if (widget.initialStudentId != null) {
        notesP.setFilterStudent(widget.initialStudentId);
      } else if (widget.initialGroupId != null) {
        notesP.setFilterGroup(widget.initialGroupId);
      }
      notesP.loadNotes();
      context.read<StudentsProvider>().loadStudents();
      context.read<GroupsProvider>().loadGroups();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notesP = context.watch<NotesProvider>();
    final studentsP = context.watch<StudentsProvider>();
    final groupsP = context.watch<GroupsProvider>();

    final studentMap = {for (final s in studentsP.allStudents) s.id: s.name};
    final groupMap = {for (final g in groupsP.groups) g.id: g.name};

    final pinnedNotes = notesP.pinnedNotes;
    final unpinnedNotes = notesP.unpinnedNotes;
    final hasPinned = pinnedNotes.isNotEmpty && notesP.activeCategory != 'pinned';

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      appBar: AppBar(
        title: Text(
          'دفتر الملاحظات',
          style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'تصفية حسب طالب أو مجموعة',
            icon: Icon(
              (notesP.selectedStudentId != null || notesP.selectedGroupId != null)
                  ? Icons.filter_alt_rounded
                  : Icons.filter_alt_outlined,
              color: (notesP.selectedStudentId != null || notesP.selectedGroupId != null)
                  ? (isDark ? AppColors.darkPrimary : AppColors.lightPrimary)
                  : (isDark ? AppColors.darkMuted : AppColors.muted),
            ),
            onPressed: () => _showFilterSheet(context, notesP, studentsP, groupsP, isDark),
          ),
        ],
      ),
      floatingActionButton: AppScaleButton(
        onTap: () => _navigateAndRefresh(
          AddNoteScreen(
            initialStudentId: widget.initialStudentId ?? notesP.selectedStudentId,
            initialGroupId: widget.initialGroupId ?? notesP.selectedGroupId,
          ),
        ),
        child: IgnorePointer(
          child: FloatingActionButton.extended(
            onPressed: () {},
            backgroundColor: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
            foregroundColor: isDark ? AppColors.darkOnPrimary : const Color(0xFFF3EBD6),
            elevation: 2,
            icon: Icon(
              Icons.edit_note_rounded,
              size: 22,
              color: isDark ? AppColors.darkOnPrimary : const Color(0xFFF3EBD6),
            ),
            label: Text(
              'تدوين ملاحظة',
              style: GoogleFonts.changa(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
                color: isDark ? AppColors.darkOnPrimary : const Color(0xFFF3EBD6),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // 1. Search & Filter Bar (Minimalist Aesthetic)
          _buildSearchAndFilters(notesP, studentMap, groupMap, isDark),

          // 2. Notes Stream
          Expanded(
            child: notesP.loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : notesP.error != null
                    ? AppErrorState(
                        message: notesP.error!,
                        subtitle: 'تعذر جلب الملاحظات، يرجى المحاولة مرة أخرى',
                        onRetry: () => notesP.loadNotes(),
                      )
                    : notesP.filteredNotes.isEmpty
                        ? _buildEmptyState(notesP, isDark)
                        : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
                        children: [
                          // A. Pinned Notes Section (When applicable)
                          if (hasPinned) ...[
                            _buildSectionHeader(
                              title: 'ملاحظات مثبتة',
                              icon: Icons.push_pin_rounded,
                              iconColor: const Color(0xFFF59E0B),
                              count: pinnedNotes.length,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 8),
                            ...pinnedNotes.map((note) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _buildNoteCard(note, studentMap, groupMap, isDark),
                                )),
                            const SizedBox(height: 12),
                            _buildSectionHeader(
                              title: 'كافة الملاحظات',
                              icon: Icons.notes_rounded,
                              iconColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                              count: unpinnedNotes.length,
                              isDark: isDark,
                            ),
                            const SizedBox(height: 8),
                            ...unpinnedNotes.map((note) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _buildNoteCard(note, studentMap, groupMap, isDark),
                                )),
                          ] else ...[
                            // Standard stream
                            ...notesP.filteredNotes.map((note) => Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _buildNoteCard(note, studentMap, groupMap, isDark),
                                )),
                          ],
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  // Search & Filter Header
  Widget _buildSearchAndFilters(
    NotesProvider notesP,
    Map<String, String> studentMap,
    Map<String, String> groupMap,
    bool isDark,
  ) {
    final activeFilters = <Widget>[];

    if (notesP.selectedStudentId != null) {
      final name = studentMap[notesP.selectedStudentId] ?? 'طالب';
      activeFilters.add(_buildActiveTargetChip(
        label: 'طالب: $name',
        icon: Icons.person_rounded,
        onClear: () => notesP.setFilterStudent(null),
        isDark: isDark,
      ));
    }

    if (notesP.selectedGroupId != null) {
      final name = groupMap[notesP.selectedGroupId] ?? 'مجموعة';
      activeFilters.add(_buildActiveTargetChip(
        label: 'مجموعة: $name',
        icon: Icons.groups_rounded,
        onClear: () => notesP.setFilterGroup(null),
        isDark: isDark,
      ));
    }

    if (notesP.selectedTag != null && notesP.selectedTag != 'all') {
      final tagLabel = _getTagLabel(notesP.selectedTag!);
      activeFilters.add(_buildActiveTargetChip(
        label: tagLabel,
        icon: Icons.label_rounded,
        onClear: () => notesP.setFilterTag(null),
        isDark: isDark,
      ));
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          // Search Input
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF133224) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (val) => notesP.setSearchQuery(val),
                style: GoogleFonts.alexandria(
                  fontSize: 13.5,
                  color: isDark ? AppColors.darkText : AppColors.ink,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: 'ابحث في نصوص الملاحظات والتدوينات...',
                  hintStyle: GoogleFonts.alexandria(
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                    fontSize: 13,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 18),
                          color: isDark ? AppColors.darkMuted : AppColors.muted,
                          onPressed: () {
                            _searchController.clear();
                            notesP.setSearchQuery('');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),

          // Main Category Filter Chips (الكل، المثبتة، الطلاب، المجموعات، عامة)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                _buildCategoryTab(
                  id: 'all',
                  label: 'الكل',
                  count: notesP.allNotesCount,
                  isSelected: notesP.activeCategory == 'all',
                  icon: Icons.all_inclusive_rounded,
                  onTap: () => notesP.setCategory('all'),
                  isDark: isDark,
                ),
                const SizedBox(width: 6),
                _buildCategoryTab(
                  id: 'pinned',
                  label: 'المثبتة',
                  count: notesP.pinnedNotesCount,
                  isSelected: notesP.activeCategory == 'pinned',
                  icon: Icons.push_pin_rounded,
                  onTap: () => notesP.setCategory('pinned'),
                  isDark: isDark,
                ),
                const SizedBox(width: 6),
                _buildCategoryTab(
                  id: 'student',
                  label: 'الطلاب',
                  count: notesP.studentNotesCount,
                  isSelected: notesP.activeCategory == 'student',
                  icon: Icons.person_rounded,
                  onTap: () => notesP.setCategory('student'),
                  isDark: isDark,
                ),
                const SizedBox(width: 6),
                _buildCategoryTab(
                  id: 'group',
                  label: 'المجموعات',
                  count: notesP.groupNotesCount,
                  isSelected: notesP.activeCategory == 'group',
                  icon: Icons.groups_rounded,
                  onTap: () => notesP.setCategory('group'),
                  isDark: isDark,
                ),
                const SizedBox(width: 6),
                _buildCategoryTab(
                  id: 'general',
                  label: 'عامة',
                  count: notesP.generalNotesCount,
                  isSelected: notesP.activeCategory == 'general',
                  icon: Icons.lightbulb_outline_rounded,
                  onTap: () => notesP.setCategory('general'),
                  isDark: isDark,
                ),
              ],
            ),
          ),

          // Active specific target chips (Student / Group / Tag)
          if (activeFilters.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: activeFilters),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => notesP.resetFilters(),
                    icon: const Icon(Icons.clear_all_rounded, size: 16, color: AppColors.red),
                    label: Text(
                      'إلغاء الفلترة',
                      style: GoogleFonts.alexandria(fontSize: 11, color: AppColors.red),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryTab({
    required String id,
    required String label,
    required int count,
    required bool isSelected,
    required IconData icon,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return AppScaleButton(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? AppColors.darkPrimary : AppColors.lightPrimary)
              : (isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? (isDark ? AppColors.darkPrimary : AppColors.lightPrimary)
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isSelected
                  ? const Color(0xFFF3EBD6)
                  : (isDark ? AppColors.darkMuted : AppColors.muted),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: GoogleFonts.alexandria(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected
                    ? const Color(0xFFF3EBD6)
                    : (isDark ? AppColors.darkText : AppColors.ink),
              ),
            ),
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: isSelected
                    ? (isDark ? const Color(0xFF1A422F) : const Color(0xFF2F6B4D))
                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                ArabicNumbers.convert(count),
                style: GoogleFonts.changa(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: isSelected
                      ? const Color(0xFFF3EBD6)
                      : (isDark ? AppColors.darkMuted : AppColors.muted),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTargetChip({
    required String label,
    required IconData icon,
    required VoidCallback onClear,
    required bool isDark,
  }) {
    return Container(
      margin: const EdgeInsetsDirectional.only(end: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF16324F) : const Color(0xFFDBEAFE),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? const Color(0xFF2563EB) : const Color(0xFF93C5FD),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF2563EB)),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.alexandria(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: isDark ? const Color(0xFF93C5FD) : const Color(0xFF1E40AF),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onClear,
            child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFF2563EB)),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required IconData icon,
    required Color iconColor,
    required int count,
    required bool isDark,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: iconColor),
        const SizedBox(width: 6),
        Text(
          title,
          style: GoogleFonts.changa(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkText : AppColors.ink,
          ),
        ),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF133224) : AppColors.lightBorder,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            ArabicNumbers.convert(count),
            style: GoogleFonts.changa(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkMuted : AppColors.muted,
            ),
          ),
        ),
        const Spacer(),
      ],
    );
  }

  // Note Card: 100% Solid colors, Minimalist design
  Widget _buildNoteCard(
    NoteModel note,
    Map<String, String> studentMap,
    Map<String, String> groupMap,
    bool isDark,
  ) {
    final noteBgColor = NotePalette.getBgColor(note.color, isDark);
    final noteBorderColor = NotePalette.getBorderColor(note.color, isDark, isPinned: note.isPinned);
    final noteTextColor = NotePalette.getTextColor(note.color, isDark);
    final noteAccent = NotePalette.getAccentColor(note.color, isDark);

    String targetLabel = 'عام وخاطرة';
    IconData targetIcon = Icons.lightbulb_outline_rounded;
    Color targetBadgeBg = isDark ? const Color(0xFF2D2311) : const Color(0xFFFEF3C7);
    Color targetBadgeText = const Color(0xFFD97706);

    final isDaily = (note.targetId != null && note.targetId!.startsWith('today_')) || note.category == 'daily';
    if (isDaily) {
      targetLabel = 'ملاحظة يومية';
      targetIcon = Icons.today_rounded;
      targetBadgeBg = isDark ? const Color(0xFF2D2311) : const Color(0xFFFEF3C7);
      targetBadgeText = const Color(0xFFD97706);
    } else if (note.type == 'student') {
      targetLabel = 'طالب: ${studentMap[note.targetId] ?? "طالب"}';
      targetIcon = Icons.person_rounded;
      targetBadgeBg = isDark ? const Color(0xFF122C1D) : const Color(0xFFDCFCE7);
      targetBadgeText = const Color(0xFF16A34A);
    } else if (note.type == 'group') {
      targetLabel = 'مجموعة: ${groupMap[note.targetId] ?? "مجموعة"}';
      targetIcon = Icons.groups_rounded;
      targetBadgeBg = isDark ? const Color(0xFF132338) : const Color(0xFFDBEAFE);
      targetBadgeText = const Color(0xFF2563EB);
    }

    final dateStr =
        '${ArabicNumbers.convert(DateFormat('yyyy/MM/dd').format(note.createdAt))} - ${ArabicNumbers.formatTime(note.createdAt)}';

    return InkWell(
      onTap: () => _navigateAndRefresh(AddNoteScreen(editingNote: note)),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: noteBgColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: noteBorderColor,
            width: note.isPinned ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Badges & Actions
            Row(
              children: [
                // Target Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: targetBadgeBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(targetIcon, size: 12, color: targetBadgeText),
                      const SizedBox(width: 4),
                      Text(
                        targetLabel,
                        style: GoogleFonts.alexandria(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: targetBadgeText,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),

                // Category Tag Badge (if not general and not daily since targetLabel already says daily)
                if (note.category.isNotEmpty && note.category != 'general' && note.category != 'daily') ...[
                  _buildTagBadge(note.category, isDark),
                  const SizedBox(width: 6),
                ],

                // Pinned Indicator Badge
                if (note.isPinned) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF3B270F) : const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFF59E0B), width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.push_pin_rounded, size: 11, color: Color(0xFFF59E0B)),
                        const SizedBox(width: 3),
                        Text(
                          'مثبتة',
                          style: GoogleFonts.alexandria(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFF59E0B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const Spacer(),

                // Pin Button
                AppScaleButton(
                  onTap: () => context.read<NotesProvider>().togglePin(note.id),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      note.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                      size: 18,
                      color: note.isPinned
                          ? const Color(0xFFF59E0B)
                          : (isDark ? AppColors.darkMuted : AppColors.muted),
                    ),
                  ),
                ),

                // Context Menu
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 18,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                  color: isDark ? AppColors.darkCard : AppColors.lightCard,
                  surfaceTintColor: Colors.transparent,
                  elevation: 4,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  onSelected: (val) {
                    if (val == 'edit') {
                      _navigateAndRefresh(AddNoteScreen(editingNote: note));
                    } else if (val == 'share') {
                      SharePlus.instance.share(
                        ShareParams(
                          text: note.content,
                          subject: 'ملاحظة من Tutorly',
                        ),
                      );
                    } else if (val == 'copy') {
                      Clipboard.setData(ClipboardData(text: note.content));
                      AppToast.showSuccess(
                        context,
                        'تم نسخ الملاحظة',
                        belowAppBar: true,
                      );
                    } else if (val == 'delete') {
                      _confirmDeleteNote(context, note.id);
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          const Icon(Icons.edit_outlined, size: 16, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Text('تعديل الملاحظة', style: GoogleFonts.alexandria(fontSize: 13)),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'share',
                      child: Row(
                        children: [
                          const Icon(Icons.share_outlined, size: 16, color: Color(0xFF2563EB)),
                          const SizedBox(width: 8),
                          Text('مشاركة الملاحظة', style: GoogleFonts.alexandria(fontSize: 13)),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'copy',
                      child: Row(
                        children: [
                          const Icon(Icons.copy_rounded, size: 16, color: Color(0xFF16A34A)),
                          const SizedBox(width: 8),
                          Text('نسخ النص', style: GoogleFonts.alexandria(fontSize: 13)),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          const Icon(Icons.delete_outline_rounded, size: 16, color: AppColors.red),
                          const SizedBox(width: 8),
                          Text(
                            'حذف الملاحظة',
                            style: GoogleFonts.alexandria(fontSize: 13, color: AppColors.red, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Note Content (Clear typography, comfortable line-height)
            Text(
              note.content,
              style: GoogleFonts.alexandria(
                fontSize: 14.5,
                height: 1.6,
                color: noteTextColor,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 12),

            // Card Footer: Date & Quick Actions
            Row(
              children: [
                Icon(
                  Icons.access_time_rounded,
                  size: 13,
                  color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  ArabicNumbers.convert(dateStr),
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                  ),
                ),
                const Spacer(),
                // Quick Copy
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: note.content));
                    AppToast.showSuccess(
                      context,
                      'تم نسخ الملاحظة',
                      duration: const Duration(seconds: 1),
                      belowAppBar: true,
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF133224) : AppColors.lightCard,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.copy_rounded, size: 12, color: noteAccent),
                        const SizedBox(width: 3),
                        Text(
                          'نسخ',
                          style: GoogleFonts.alexandria(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: noteAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                // Quick Share
                GestureDetector(
                  onTap: () {
                    SharePlus.instance.share(
                      ShareParams(
                        text: note.content,
                        subject: 'ملاحظة من Tutorly',
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF133224) : AppColors.lightCard,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.share_outlined, size: 12, color: noteAccent),
                        const SizedBox(width: 3),
                        Text(
                          'مشاركة',
                          style: GoogleFonts.alexandria(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: noteAccent,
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
    );
  }

  Widget _buildTagBadge(String category, bool isDark) {
    Color badgeColor;
    String badgeText;

    switch (category) {
      case 'urgent':
        badgeColor = const Color(0xFFEF4444);
        badgeText = 'عاجل';
        break;
      case 'homework':
        badgeColor = const Color(0xFF3B82F6);
        badgeText = 'واجب';
        break;
      case 'exam':
        badgeColor = const Color(0xFF8B5CF6);
        badgeText = 'اختبار';
        break;
      case 'behavior':
        badgeColor = const Color(0xFF10B981);
        badgeText = 'سلوك';
        break;
      case 'daily':
        badgeColor = const Color(0xFFD97706);
        badgeText = 'ملاحظة يومية';
        break;
      default:
        badgeColor = const Color(0xFFF59E0B);
        badgeText = 'عام';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF133224) : AppColors.lightCard,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: badgeColor, width: 0.8),
      ),
      child: Text(
        badgeText,
        style: GoogleFonts.alexandria(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          color: badgeColor,
        ),
      ),
    );
  }

  String _getTagLabel(String tag) {
    switch (tag) {
      case 'urgent':
        return 'تصنيف: عاجل';
      case 'homework':
        return 'تصنيف: واجب';
      case 'exam':
        return 'تصنيف: اختبار';
      case 'behavior':
        return 'تصنيف: سلوك';
      default:
        return 'تصنيف: $tag';
    }
  }

  Widget _buildEmptyState(NotesProvider notesP, bool isDark) {
    final isFiltered = notesP.hasActiveFilters;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA),
                shape: BoxShape.circle,
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              child: Icon(
                isFiltered ? Icons.search_off_rounded : Icons.note_alt_outlined,
                size: 36,
                color: isDark ? AppColors.darkMuted : AppColors.muted,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isFiltered ? 'لا توجد ملاحظات تطابق بحثك' : 'لا توجد ملاحظات مسجلة حتى الآن',
              style: GoogleFonts.changa(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isFiltered
                  ? 'جرّب إلغاء بعض معايير البحث أو الفلترة لعرض نتائج أكثر'
                  : 'اضغط على زر تدوين ملاحظة بالأسفل لكتابة أول ملاحظة',
              style: GoogleFonts.alexandria(
                fontSize: 13,
                color: isDark ? AppColors.darkMuted : AppColors.muted,
              ),
              textAlign: TextAlign.center,
            ),
            if (isFiltered) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                onPressed: () {
                  _searchController.clear();
                  notesP.resetFilters();
                },
                icon: const Icon(Icons.clear_all_rounded, size: 16),
                label: Text('مسح الفلاتر والبحث', style: GoogleFonts.alexandria()),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Filter Sheet by Student or Group
  void _showFilterSheet(
    BuildContext context,
    NotesProvider notesP,
    StudentsProvider studentsP,
    GroupsProvider groupsP,
    bool isDark,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (bCtx) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.85,
        minChildSize: 0.4,
        expand: false,
        builder: (sCtx, scrollController) => Column(
          children: [
            // Handle bar
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Text(
                    'تصفية الملاحظات',
                    style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  if (notesP.selectedStudentId != null || notesP.selectedGroupId != null)
                    TextButton(
                      onPressed: () {
                        notesP.setFilterStudent(null);
                        notesP.setFilterGroup(null);
                        Navigator.pop(bCtx);
                      },
                      child: Text(
                        'إلغاء التحديد',
                        style: GoogleFonts.alexandria(color: AppColors.red, fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                children: [
                  // Filter by Group
                  Text(
                    'المجموعات الدراسية',
                    style: GoogleFonts.changa(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkText : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: groupsP.groups.map((g) {
                      final isSelected = notesP.selectedGroupId == g.id;
                      return ChoiceChip(
                        label: Text(g.name, style: GoogleFonts.alexandria(fontSize: 12)),
                        selected: isSelected,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(color: isSelected ? Colors.white : null),
                        onSelected: (val) {
                          notesP.setFilterGroup(val ? g.id : null);
                          Navigator.pop(bCtx);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // Filter by Student
                  Text(
                    'الطلاب',
                    style: GoogleFonts.changa(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkText : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: studentsP.allStudents.map((s) {
                      final isSelected = notesP.selectedStudentId == s.id;
                      return ChoiceChip(
                        label: Text(s.name, style: GoogleFonts.alexandria(fontSize: 12)),
                        selected: isSelected,
                        selectedColor: AppColors.primary,
                        labelStyle: TextStyle(color: isSelected ? Colors.white : null),
                        onSelected: (val) {
                          notesP.setFilterStudent(val ? s.id : null);
                          Navigator.pop(bCtx);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteNote(BuildContext ctx, String id) async {
    final confirmed = await ConfirmationDialog.show(
      ctx,
      title: 'حذف الملاحظة',
      message: 'هل أنت متأكد من حذف هذه الملاحظة نهائياً من الدفتر؟',
      confirmLabel: 'حذف الملاحظة',
      danger: true,
    );

    if (confirmed == true && mounted) {
      await context.read<NotesProvider>().deleteNote(id);
    }
  }

  Future<void> _navigateAndRefresh(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (!mounted) return;
    context.read<NotesProvider>().loadNotes();
  }
}
