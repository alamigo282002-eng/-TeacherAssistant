import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../data/models/note_model.dart';
import '../groups/groups_provider.dart';
import '../students/students_provider.dart';
import 'note_colors.dart';
import 'notes_provider.dart';

class AddNoteScreen extends StatefulWidget {
  final String? initialStudentId;
  final String? initialGroupId;
  final NoteModel? editingNote;
  final NoteModel? existingNote;

  const AddNoteScreen({
    super.key,
    this.initialStudentId,
    this.initialGroupId,
    this.editingNote,
    this.existingNote,
  });

  @override
  State<AddNoteScreen> createState() => _AddNoteScreenState();
}

class _AddNoteScreenState extends State<AddNoteScreen> {
  final _contentController = TextEditingController();
  final _uuid = const Uuid();

  String _noteType = 'general'; // 'general', 'student', 'group'
  String? _selectedStudentId;
  String? _selectedGroupId;
  String _selectedColor = '#FEF3C7';
  bool _isPinned = false;
  String _selectedCategory = 'general';

  bool _saving = false;

  final List<Map<String, dynamic>> _categories = const [
    {'id': 'general', 'label': 'عام وخاطرة', 'icon': Icons.lightbulb_outline_rounded, 'color': Color(0xFFF59E0B)},
    {'id': 'urgent', 'label': 'عاجل وهام', 'icon': Icons.error_outline_rounded, 'color': Color(0xFFEF4444)},
    {'id': 'homework', 'label': 'واجب ومتابعة', 'icon': Icons.assignment_outlined, 'color': Color(0xFF3B82F6)},
    {'id': 'exam', 'label': 'اختبار', 'icon': Icons.quiz_outlined, 'color': Color(0xFF8B5CF6)},
    {'id': 'behavior', 'label': 'سلوك وانضباط', 'icon': Icons.stars_rounded, 'color': Color(0xFF10B981)},
  ];

  NoteModel? get activeNote => widget.editingNote ?? widget.existingNote;

  @override
  void initState() {
    super.initState();
    final note = activeNote;
    if (note != null) {
      _contentController.text = note.content;
      _noteType = note.type;
      _selectedColor = note.color;
      _isPinned = note.isPinned;
      _selectedCategory = note.category;

      if (note.type == 'student') {
        _selectedStudentId = note.targetId;
      } else if (note.type == 'group') {
        _selectedGroupId = note.targetId;
      }
    } else {
      if (widget.initialStudentId != null) {
        _noteType = 'student';
        _selectedStudentId = widget.initialStudentId;
      } else if (widget.initialGroupId != null) {
        _noteType = 'group';
        _selectedGroupId = widget.initialGroupId;
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<StudentsProvider>().loadStudents();
      context.read<GroupsProvider>().loadGroups();
    });
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  bool _isDirty() {
    final originalContent = activeNote?.content ?? '';
    final originalCategory = activeNote?.category ?? 'general';
    final originalColor = activeNote?.color ?? '#FEF3C7';
    final originalPinned = activeNote?.isPinned ?? false;

    if (_contentController.text.trim() != originalContent.trim()) return true;
    if (_selectedCategory != originalCategory) return true;
    if (_selectedColor != originalColor) return true;
    if (_isPinned != originalPinned) return true;

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final studentsP = context.watch<StudentsProvider>();
    final groupsP = context.watch<GroupsProvider>();

    final students = studentsP.allStudents;
    final groups = groupsP.groups;

    final noteBgColor = NotePalette.getBgColor(_selectedColor, isDark);
    final noteBorderColor = NotePalette.getBorderColor(_selectedColor, isDark, isPinned: _isPinned);
    final noteTextColor = NotePalette.getTextColor(_selectedColor, isDark);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (!_isDirty()) {
          Navigator.of(context).pop();
          return;
        }
        final shouldLeave = await ConfirmationDialog.show(
          context,
          title: 'تجاهل التغييرات؟',
          message: 'لديك ملاحظة لم تحفظها بعد. هل تريد بالتأكيد الخروج دون حفظ؟',
          confirmLabel: 'تجاهل والرجوع',
          danger: true,
        );
        if (shouldLeave == true && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
        appBar: AppBar(
        title: Text(
          activeNote != null ? 'تعديل الملاحظة' : 'تدوين ملاحظة',
          style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              color: _isPinned
                  ? const Color(0xFFF59E0B)
                  : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
            ),
            tooltip: _isPinned ? 'إلغاء التثبيت' : 'تثبيت في الأعلى',
            onPressed: () => setState(() => _isPinned = !_isPinned),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: _saving
                ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF3EBD6)),
                    ),
                  )
                : TextButton(
                    onPressed: _saveNote,
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFF3EBD6),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    ),
                    child: Text(
                      'حفظ',
                      style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Note Type Selector (Minimalist 3 Segments)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  _buildTypeTab('general', 'عامة وخواطر', isDark),
                  _buildTypeTab('student', 'طالب', isDark),
                  _buildTypeTab('group', 'مجموعة', isDark),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 2. Conditional Target Selector (Student / Group)
            if (_noteType == 'student') ...[
              _buildTargetSelector(
                isDark: isDark,
                title: 'الطالب المعني بالملاحظة',
                icon: Icons.person_rounded,
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                    value: _selectedStudentId,
                    hint: Text(
                      'اختر الطالب...',
                      style: GoogleFonts.alexandria(
                        fontSize: 13.5,
                        color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                      ),
                    ),
                    items: students.map((s) {
                      return DropdownMenuItem<String>(
                        value: s.id,
                        child: Text(
                          s.name,
                          style: GoogleFonts.alexandria(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkText : AppColors.lightInk,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedStudentId = val),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ] else if (_noteType == 'group') ...[
              _buildTargetSelector(
                isDark: isDark,
                title: 'المجموعة المعنية بالملاحظة',
                icon: Icons.groups_rounded,
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                    value: _selectedGroupId,
                    hint: Text(
                      'اختر المجموعة...',
                      style: GoogleFonts.alexandria(
                        fontSize: 13.5,
                        color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                      ),
                    ),
                    items: groups.map((g) {
                      return DropdownMenuItem<String>(
                        value: g.id,
                        child: Text(
                          g.name + (g.subject != null ? ' - ${g.subject}' : ''),
                          style: GoogleFonts.alexandria(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkText : AppColors.lightInk,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (val) => setState(() => _selectedGroupId = val),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // 3. Category Selector Chips (Minimalist Solid Chips)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: _categories.map((cat) {
                  final isSelected = _selectedCategory == cat['id'];
                  final Color catColor = cat['color'] as Color;
                  return Padding(
                    padding: const EdgeInsets.only(left: 6, bottom: 8),
                    child: GestureDetector(
                      onTap: () => setState(() => _selectedCategory = cat['id']!),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? (isDark ? const Color(0xFF133224) : AppColors.lightBg)
                              : (isDark ? AppColors.darkCard : AppColors.lightCard),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? catColor
                                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              cat['icon'] as IconData,
                              size: 14,
                              color: isSelected ? catColor : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              cat['label'] as String,
                              style: GoogleFonts.alexandria(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: isSelected
                                    ? (isDark ? AppColors.darkText : AppColors.lightInk)
                                    : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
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
            const SizedBox(height: 4),

            // 4. Note Content Writing Box (Solid colored card with generous padding)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: noteBgColor,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: noteBorderColor,
                  width: _isPinned ? 1.8 : 1.2,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isPinned)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          const Icon(Icons.push_pin_rounded, size: 14, color: Color(0xFFF59E0B)),
                          const SizedBox(width: 4),
                          Text(
                            'ملاحظة مثبتة في الأعلى',
                            style: GoogleFonts.alexandria(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFF59E0B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  TextField(
                    controller: _contentController,
                    maxLines: 7,
                    minLines: 5,
                    style: GoogleFonts.alexandria(
                      fontSize: 14.5,
                      height: 1.6,
                      color: noteTextColor,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'اكتب نص الملاحظة هنا...\n(مثال: متابعة مستوى الطالب في الواجبات، أو أفكار لتطوير الحصة القادمة)',
                      hintStyle: GoogleFonts.alexandria(
                        color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        fontSize: 13.5,
                      ),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 5. Solid Color Swatches (Minimalist Dots)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'لون بطاقة الملاحظة',
                        style: GoogleFonts.alexandria(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkText : AppColors.lightInk,
                        ),
                      ),
                      Text(
                        NotePalette.getItem(_selectedColor).name,
                        style: GoogleFonts.alexandria(
                          fontSize: 11.5,
                          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: NotePalette.items.map((item) {
                      final isSelected = _selectedColor.toUpperCase() == item.hex.toUpperCase();
                      return GestureDetector(
                        onTap: () => setState(() => _selectedColor = item.hex),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: isDark ? item.darkBg : item.lightBg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? (isDark ? AppColors.darkText : AppColors.lightPrimary)
                                  : (isDark ? item.darkBorder : item.lightBorder),
                              width: isSelected ? 2.5 : 1.2,
                            ),
                          ),
                          child: isSelected
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: isDark ? AppColors.darkText : AppColors.lightPrimary,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 6. Pin Toggle Card
            Container(
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1,
                ),
              ),
              child: SwitchListTile(
                value: _isPinned,
                onChanged: (val) => setState(() => _isPinned = val),
                activeThumbColor: const Color(0xFFF59E0B),
                title: Text(
                  'تثبيت الملاحظة في الأعلى',
                  style: GoogleFonts.alexandria(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkText : AppColors.lightInk,
                  ),
                ),
                subtitle: Text(
                  'تظهر الملاحظة المثبتة في القسم الأول للرجوع إليها سريعاً',
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                  ),
                ),
                secondary: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _isPinned
                        ? (isDark ? const Color(0xFF3B270F) : const Color(0xFFFEF3C7))
                        : (isDark ? const Color(0xFF133224) : const Color(0x201A422F)),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.push_pin_rounded,
                    size: 18,
                    color: _isPinned
                        ? const Color(0xFFF59E0B)
                        : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // 7. Save Action Button
            ElevatedButton(
              onPressed: _saving ? null : _saveNote,
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
                foregroundColor: isDark ? AppColors.darkOnPrimary : const Color(0xFFF3EBD6),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_outline_rounded, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    activeNote != null ? 'حفظ التعديلات' : 'حفظ الملاحظة',
                    style: GoogleFonts.changa(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildTypeTab(String id, String label, bool isDark) {
    final isSelected = _noteType == id;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _noteType = id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? AppColors.darkPrimary : AppColors.lightPrimary)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.alexandria(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected
                    ? const Color(0xFFF3EBD6)
                    : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTargetSelector({
    required bool isDark,
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: isDark ? AppColors.darkPrimary : AppColors.lightPrimary),
          const SizedBox(width: 10),
          Expanded(child: child),
        ],
      ),
    );
  }

  Future<void> _saveNote() async {
    final content = _contentController.text.trim();
    if (content.isEmpty) {
      AppToast.showWarning(
        context,
        'يرجى كتابة نص الملاحظة أولاً',
        belowAppBar: true,
      );
      return;
    }

    String? targetId;
    if (_noteType == 'student') {
      targetId = _selectedStudentId;
    } else if (_noteType == 'group') {
      targetId = _selectedGroupId;
    }

    setState(() => _saving = true);

    final note = NoteModel(
      id: activeNote?.id ?? _uuid.v4(),
      type: _noteType,
      targetId: targetId,
      content: content,
      color: _selectedColor,
      isPinned: _isPinned,
      category: _selectedCategory,
      createdAt: activeNote?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    bool success;
    if (activeNote != null) {
      success = await context.read<NotesProvider>().updateNote(note);
    } else {
      success = await context.read<NotesProvider>().addNote(note);
    }

    if (mounted) {
      setState(() => _saving = false);
      if (success) {
        Navigator.pop(context, true);
      }
    }
  }
}
