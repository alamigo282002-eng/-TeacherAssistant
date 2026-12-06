import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_helper.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../groups/groups_provider.dart';
import '../students/students_provider.dart';
import 'exam_marks_screen.dart';
import 'exams_provider.dart';
import '../pdf_exam/pdf_exams_list_screen.dart';
import '../online_quiz/screens/create_online_quiz_screen.dart';
import '../online_quiz/screens/online_quizzes_list_screen.dart';

class ExamsScreen extends StatefulWidget {
  final String? groupId;
  final String? groupName;
  final String? initialStudentId;

  const ExamsScreen({
    super.key,
    this.groupId,
    this.groupName,
    this.initialStudentId,
  });

  @override
  State<ExamsScreen> createState() => _ExamsScreenState();
}

class _ExamsScreenState extends State<ExamsScreen> with SingleTickerProviderStateMixin {
  // Group Mode State
  String? _selectedGroupId;
  String? _selectedGroupName;
  final _examSearchCtrl = TextEditingController();
  String _examSearchQuery = '';

  // Selected Student for direct exams
  StudentModel? _selectedStudent;

  @override
  void initState() {
    super.initState();
    _selectedGroupId = widget.groupId;
    _selectedGroupName = widget.groupName;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final groupsP = context.read<GroupsProvider>();
      if (groupsP.groups.isEmpty) {
        await groupsP.loadGroups();
      }
      if (!mounted) return;

      final studentsP = context.read<StudentsProvider>();
      if (studentsP.students.isEmpty) {
        await studentsP.loadStudents();
      }
      if (!mounted) return;

      if (_selectedGroupId == null && groupsP.groups.isNotEmpty) {
        setState(() {
          _selectedGroupId = groupsP.groups.first.id;
          _selectedGroupName = groupsP.groups.first.name;
        });
      }

      if (_selectedGroupId != null && mounted) {
        context.read<ExamsProvider>().loadForGroup(_selectedGroupId!);
      }

      // Check if an initial student was specified
      if (widget.initialStudentId != null) {
        final found = studentsP.students.where((s) => s.id == widget.initialStudentId).firstOrNull;
        if (found != null && mounted) {
          setState(() {
            _selectedStudent = found;
          });
          context.read<ExamsProvider>().loadStudentExamHistory(found.id);
        }
      } else if (studentsP.students.isNotEmpty) {
        // Default to first student in group if available
        final groupStudents = studentsP.students.where((s) => s.groupId == _selectedGroupId).toList();
        if (groupStudents.isNotEmpty && mounted) {
          setState(() => _selectedStudent = groupStudents.first);
        }
      }
    });
  }

  @override
  void dispose() {
    _examSearchCtrl.dispose();
    super.dispose();
  }

  void _onGroupSelected(GroupModel group) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedGroupId = group.id;
      _selectedGroupName = group.name;
    });
    context.read<ExamsProvider>().loadForGroup(group.id);

    final studentsP = context.read<StudentsProvider>();
    final groupStudents = studentsP.students.where((s) => s.groupId == group.id).toList();
    if (groupStudents.isNotEmpty) {
      setState(() => _selectedStudent = groupStudents.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryCol = Theme.of(context).colorScheme.primary;
    final groupsP = context.watch<GroupsProvider>();
    final examsP = context.watch<ExamsProvider>();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          _selectedGroupName != null ? 'اختبارات $_selectedGroupName' : 'سجل الاختبارات والتقييم',
          style: GoogleFonts.changa(
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.cloud_upload_rounded),
            tooltip: 'كويز أونلاين Cloudflare',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OnlineQuizzesListScreen(
                    initialGroupId: _selectedGroupId,
                  ),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_rounded),
            tooltip: 'تجهيز امتحان من PDF',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PdfExamsListScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث البيانات',
            onPressed: () {
              if (_selectedGroupId != null) {
                examsP.loadForGroup(_selectedGroupId!);
              }
              if (_selectedStudent != null) {
                examsP.loadStudentExamHistory(_selectedStudent!.id);
              }
            },
          ),
        ],
      ),
      body: _buildGroupExamsView(context, isDark, primaryCol, groupsP, examsP),
      floatingActionButton: _buildUnifiedFloatingActionButton(context, isDark, primaryCol, examsP, groupsP),
    );
  }


  // ═════════════════════════════════════════════════════════════════════════
  // MODE 0: اختبار مجموعة (GROUP EXAMS VIEW)
  // ═════════════════════════════════════════════════════════════════════════
  Widget _buildGroupExamsView(
    BuildContext context,
    bool isDark,
    Color primaryCol,
    GroupsProvider groupsP,
    ExamsProvider examsP,
  ) {
    final groups = groupsP.groups;
    final allExams = _selectedGroupId != null ? examsP.getForGroup(_selectedGroupId!) : <ExamWithResults>[];

    // Filter by search
    final filteredExams = allExams.where((e) {
      if (_examSearchQuery.isEmpty) return true;
      return e.exam.name.toLowerCase().contains(_examSearchQuery.toLowerCase());
    }).toList();

    // Summary calculation
    final totalExams = allExams.length;
    double? highestOverall;
    double? lowestOverall;
    double totalAverages = 0;
    int averagesCount = 0;

    for (final e in allExams) {
      if (e.highest != null) {
        if (highestOverall == null || e.highest! > highestOverall) highestOverall = e.highest;
      }
      if (e.lowest != null) {
        if (lowestOverall == null || e.lowest! < lowestOverall) lowestOverall = e.lowest;
      }
      if (e.average != null) {
        totalAverages += e.average!;
        averagesCount++;
      }
    }
    final overallAverage = averagesCount > 0 ? (totalAverages / averagesCount) : null;

    return RefreshIndicator(
      onRefresh: () async {
        if (_selectedGroupId != null) {
          await examsP.loadForGroup(_selectedGroupId!);
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          // Group Selector Horizontal Strip
          if (groups.isNotEmpty)
            SliverToBoxAdapter(
              child: Container(
                height: 44,
                margin: const EdgeInsets.only(top: 4, bottom: 4),
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: groups.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final g = groups[i];
                    final isSelected = g.id == _selectedGroupId;
                    return AppScaleButton(
                      onTap: () => _onGroupSelected(g),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? (isDark ? const Color(0xFF2F6B4D) : primaryCol)
                              : (isDark ? const Color(0xFF133224) : AppColors.lightBg),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? (isDark ? const Color(0xFF2F6B4D) : primaryCol)
                                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                            width: 1.0,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          g.name,
                          style: GoogleFonts.alexandria(
                            fontSize: 12.5,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                            color: isSelected
                                ? const Color(0xFFF3EBD6)
                                : (isDark ? AppColors.darkMuted : AppColors.lightInk),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

          // Search & Summary Stats Card
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkCard : AppColors.lightCard,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    width: 1.0,
                  ),
                ),
                child: Column(
                  children: [
                    // Search Input
                    Container(
                      height: 38,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          width: 1.0,
                        ),
                      ),
                      child: TextField(
                        controller: _examSearchCtrl,
                        textDirection: TextDirection.rtl,
                        style: GoogleFonts.alexandria(fontSize: 12.5, color: isDark ? AppColors.darkText : AppColors.lightInk),
                        onChanged: (val) => setState(() => _examSearchQuery = val.trim()),
                        decoration: InputDecoration(
                          hintText: 'بحث في اختبارات المجموعة...',
                          hintStyle: GoogleFonts.alexandria(
                            fontSize: 11.5,
                            color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 18,
                            color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                          ),
                          suffixIcon: _examSearchQuery.isNotEmpty
                              ? IconButton(
                                  icon: Icon(Icons.close_rounded, size: 16, color: isDark ? AppColors.darkMuted : AppColors.lightMuted),
                                  onPressed: () {
                                    _examSearchCtrl.clear();
                                    setState(() => _examSearchQuery = '');
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                      ),
                    ),

                    if (totalExams > 0) ...[
                      const SizedBox(height: 10),
                      // Mini Stats Row
                      Row(
                        children: [
                          _buildGroupStatPill('الاختبارات', ArabicNumbers.convert(totalExams), primaryCol, isDark),
                          const SizedBox(width: 6),
                          _buildGroupStatPill(
                            'المتوسط',
                            overallAverage != null ? ArabicNumbers.convert(overallAverage.toStringAsFixed(1)) : '-',
                            AppColors.forestGreen,
                            isDark,
                          ),
                          const SizedBox(width: 6),
                          _buildGroupStatPill(
                            'أعلى درجة',
                            highestOverall != null ? ArabicNumbers.convert(highestOverall.toInt()) : '-',
                            AppColors.green,
                            isDark,
                          ),
                          const SizedBox(width: 6),
                          _buildGroupStatPill(
                            'أدنى درجة',
                            lowestOverall != null ? ArabicNumbers.convert(lowestOverall.toInt()) : '-',
                            AppColors.orange,
                            isDark,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Exams List
          if (examsP.loading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (examsP.errorMessage != null)
            SliverFillRemaining(
              hasScrollBody: false,
              child: AppErrorState(
                message: examsP.errorMessage!,
                subtitle: 'تعذر جلب درجات واختبارات المجموعة، يرجى المحاولة مرة أخرى',
                onRetry: () {
                  if (_selectedGroupId != null) {
                    examsP.loadForGroup(_selectedGroupId!);
                  }
                },
              ),
            )
          else if (filteredExams.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.quiz_outlined,
                        size: 56,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _examSearchQuery.isNotEmpty
                            ? 'لا توجد اختبارات مطابقة لبحثك'
                            : 'لا توجد اختبارات مسجلة لهذه المجموعة',
                        style: GoogleFonts.changa(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white70 : AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'اضغط على زر (اختبار جديد) بالأسفل لإنشاء أول اختبار وسيظهر فوراً',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          color: isDark ? AppColors.darkMuted : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final data = filteredExams[index];
                    return _buildGroupExamCard(context, data, isDark, primaryCol, examsP);
                  },
                  childCount: filteredExams.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGroupStatPill(String label, String value, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: GoogleFonts.alexandria(
                fontSize: 10,
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 1),
            Text(
              value,
              style: GoogleFonts.changa(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupExamCard(
    BuildContext context,
    ExamWithResults data,
    bool isDark,
    Color primaryCol,
    ExamsProvider provider,
  ) {
    final exam = data.exam;
    final totalStudents = data.students.length;
    final enteredCount = data.results.where((r) => r.marks != null).length;
    final progress = totalStudents > 0 ? (enteredCount / totalStudents) : 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Card Header: Title, Date, Total Marks Badge
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: primaryCol.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.assignment_rounded, color: primaryCol, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exam.name,
                        style: GoogleFonts.changa(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkText : AppColors.lightInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${AppDateUtils.formatArabicDate(exam.date)} • الدرجة الكلية: ${ArabicNumbers.convert(exam.totalMarks.toInt())}',
                        style: GoogleFonts.alexandria(
                          fontSize: 11.5,
                          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: primaryCol.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${ArabicNumbers.convert(exam.totalMarks.toInt())} د',
                    style: GoogleFonts.changa(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: primaryCol,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Grade entry progress bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'رُصدت درجات: ${ArabicNumbers.convert(enteredCount)} من ${ArabicNumbers.convert(totalStudents)} طالب',
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.darkMuted : AppColors.lightInk,
                      ),
                    ),
                    Text(
                      '${ArabicNumbers.convert((progress * 100).round())}٪',
                      style: GoogleFonts.changa(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: progress == 1.0 ? AppColors.green : primaryCol,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: isDark ? const Color(0xFF133224) : const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      progress == 1.0 ? AppColors.green : primaryCol,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Mini statistics if results exist
          if (data.highest != null) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  _buildExamMiniStat('أعلى', '${data.highest!.toInt()}', AppColors.green, isDark),
                  const SizedBox(width: 6),
                  _buildExamMiniStat('أدنى', '${data.lowest!.toInt()}', AppColors.orange, isDark),
                  const SizedBox(width: 6),
                  _buildExamMiniStat('متوسط', '${data.average!.toInt()}', primaryCol, isDark),
                  const SizedBox(width: 6),
                  _buildExamMiniStat('نجاح', '${(data.passRate * 100).round()}٪', AppColors.forestGreen, isDark),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _buildExamSmartInsightPill(data, isDark),
            ),
          ],

          const SizedBox(height: 12),

          // Actions Divider & Buttons
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  width: 1.0,
                ),
              ),
            ),
            child: Row(
              children: [
                // رصد الدرجات
                Expanded(
                  child: AppScaleButton(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => ExamMarksScreen(exam: exam)),
                      ).then((_) {
                        if (_selectedGroupId != null) {
                          provider.loadForGroup(_selectedGroupId!);
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.edit_note_rounded, size: 18, color: primaryCol),
                          const SizedBox(width: 6),
                          Text(
                            'رصد وتعديل الدرجات',
                            style: GoogleFonts.alexandria(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: primaryCol,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 24,
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
                // حذف الاختبار
                AppScaleButton(
                  onTap: () async {
                    final ok = await ConfirmationDialog.show(
                      context,
                      title: 'حذف الاختبار',
                      message: 'هل أنت متأكد من حذف "${exam.name}" وجميع درجات الطلاب المرتبطة به؟',
                      confirmLabel: 'حذف نهائي',
                      danger: true,
                    );
                    if (ok == true && _selectedGroupId != null) {
                      await provider.deleteExam(exam.id, _selectedGroupId!);
                      if (context.mounted) {
                        AppToast.showSuccess(
                          context,
                          'تم حذف الاختبار بنجاح',
                          belowAppBar: true,
                        );
                      }
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                    child: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.red),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExamMiniStat(String label, String value, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: GoogleFonts.alexandria(fontSize: 9.5, color: color, fontWeight: FontWeight.w600),
            ),
            Text(
              value,
              style: GoogleFonts.changa(fontSize: 11.5, color: color, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExamSmartInsightPill(ExamWithResults data, bool isDark) {
    final passRate = data.passRate;
    final totalStudents = data.students.length;
    final enteredCount = data.results.where((r) => r.marks != null).length;

    String text;
    IconData icon;
    Color color;

    if (passRate < 0.60 && enteredCount > 0) {
      text = 'نسبة النجاح ${ArabicNumbers.convert((passRate * 100).round())}٪ - يوصى بمراجعة المفاهيم الصعبة';
      icon = Icons.warning_amber_rounded;
      color = isDark ? AppColors.darkRed : AppColors.red;
    } else if (passRate >= 0.90 && enteredCount >= 3) {
      text = 'أداء متميز للمجموعة! نسبة النجاح ${ArabicNumbers.convert((passRate * 100).round())}٪';
      icon = Icons.auto_awesome_rounded;
      color = isDark ? AppColors.darkPrimary : AppColors.primary;
    } else if (enteredCount < totalStudents && enteredCount > 0) {
      text = 'رُصدت درجات ${ArabicNumbers.convert(enteredCount)} من ${ArabicNumbers.convert(totalStudents)} (متبقي ${ArabicNumbers.convert(totalStudents - enteredCount)} طلاب)';
      icon = Icons.pending_actions_rounded;
      color = isDark ? AppColors.darkOrange : AppColors.orange;
    } else {
      text = 'متوسط درجات المجموعة ${ArabicNumbers.convert(data.average?.toInt() ?? 0)} من ${ArabicNumbers.convert(data.exam.totalMarks.toInt())} د';
      icon = Icons.analytics_outlined;
      color = isDark ? AppColors.darkPrimary : AppColors.primary;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 0.8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.alexandria(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // UNIFIED FLOATING ACTION BUTTON
  // ═════════════════════════════════════════════════════════════════════════
  Widget? _buildUnifiedFloatingActionButton(
    BuildContext context,
    bool isDark,
    Color primaryCol,
    ExamsProvider examsP,
    GroupsProvider groupsP,
  ) {
    return AppScaleButton(
      onTap: () => _showUnifiedAddExamSheet(context, examsP, groupsP),
      child: IgnorePointer(
        child: FloatingActionButton.extended(
          onPressed: () {},
          backgroundColor: primaryCol,
          icon: Icon(
            Icons.add_task_rounded,
            color: isDark ? AppColors.darkOnPrimary : Colors.white,
          ),
          label: Text(
            'إضافة اختبار جديد',
            style: GoogleFonts.changa(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkOnPrimary : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // UNIFIED RAISED BOTTOM SHEET: مع سلايد طالب أو مجموعة في الداخل
  // ═════════════════════════════════════════════════════════════════════════
  void _showUnifiedAddExamSheet(
    BuildContext context,
    ExamsProvider provider,
    GroupsProvider groupsP,
  ) {
    final formKey = GlobalKey<FormState>();
    final groupNameCtrl = TextEditingController();
    final groupMarksCtrl = TextEditingController(text: '20');

    final studentTitleCtrl = TextEditingController(text: 'اختبار شفوي سريع');
    final studentTotalCtrl = TextEditingController(text: '20');
    final studentScoreCtrl = TextEditingController();

    DateTime selectedDate = DateTime.now();
    final uuid = const Uuid();

    // Default to currently selected group or first available
    String? currentGroupId = _selectedGroupId ?? (groupsP.groups.isNotEmpty ? groupsP.groups.first.id : null);

    final studentsP = context.read<StudentsProvider>();
    StudentModel? currentStudent = _selectedStudent;
    if (currentStudent == null && studentsP.students.isNotEmpty) {
      final matches = studentsP.students.where((s) => s.groupId == currentGroupId).toList();
      currentStudent = matches.isNotEmpty ? matches.first : studentsP.students.first;
    }

    // 0 = مجموعة (Group), 1 = طالب (Student)
    int sheetMode = (widget.initialStudentId != null) ? 1 : 0;

    final groupSuggestions = ['امتحان شهري', 'اختبار منتصف الفصل', 'تقييم الوحدة', 'امتحان شامل', 'اختبار سريع'];
    final studentSuggestions = ['اختبار شفوي سريع', 'تسميع قرآن', 'امتحان الشهر', 'إعادة اختبار', 'تقييم شامل'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final primaryCol = Theme.of(context).colorScheme.primary;
          final groups = groupsP.groups;

          // Students in currently selected group
          final groupStudents = studentsP.students.where((s) => s.groupId == currentGroupId).toList();
          if (currentStudent != null && currentStudent!.groupId != currentGroupId) {
            currentStudent = groupStudents.isNotEmpty ? groupStudents.first : null;
          } else if (currentStudent == null && groupStudents.isNotEmpty) {
            currentStudent = groupStudents.first;
          }

          // Calculate student percentage preview
          final parsedScore = double.tryParse(studentScoreCtrl.text);
          final parsedTotal = double.tryParse(studentTotalCtrl.text) ?? 20.0;
          final previewPercent = (parsedScore != null && parsedTotal > 0)
              ? (parsedScore / parsedTotal * 100).round()
              : null;

          // Calculate safe bottom padding taking into account phone navigation buttons and keyboard
          final bottomSystemPadding = MediaQuery.of(sheetCtx).padding.bottom;
          final bottomViewPadding = MediaQuery.of(sheetCtx).viewPadding.bottom;
          final navBarHeight = bottomSystemPadding > bottomViewPadding ? bottomSystemPadding : bottomViewPadding;
          final keyboardHeight = MediaQuery.of(sheetCtx).viewInsets.bottom;
          final safeBottomPadding = keyboardHeight > 0
              ? (keyboardHeight + 20.0)
              : (navBarHeight > 0 ? (navBarHeight + 28.0) : 36.0);

          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.90,
            ),
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 14,
              bottom: safeBottomPadding,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Drag Handle
                    Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Sheet Header Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'إضافة اختبار جديد',
                          style: GoogleFonts.changa(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : AppColors.ink,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(sheetCtx),
                        ),
                      ],
                    ),

                    // ── كارت الوصول السريع: كويز أونلاين Cloudflare ──
                    InkWell(
                      onTap: () {
                        Navigator.pop(sheetCtx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CreateOnlineQuizScreen(
                              initialGroupId: currentGroupId,
                            ),
                          ),
                        );
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        margin: const EdgeInsets.only(top: 4, bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFF10B981).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.quiz_rounded, color: Color(0xFF10B981), size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'أو أنشئ كويز أونلاين بـ QR كود ورابط سحابي 🚀',
                                    style: GoogleFonts.cairo(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? const Color(0xFF81C784) : const Color(0xFF047857),
                                    ),
                                  ),
                                  Text(
                                    'يصحح نفسه إلكترونياً ويرصد الدرجات في التطبيق',
                                    style: GoogleFonts.cairo(
                                      fontSize: 11,
                                      color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Color(0xFF10B981)),
                          ],
                        ),
                      ),
                    ),

                    // ── السلايد المطلوب: اختيار الطالب أو المجموعة داخل البوتم شيت ──
                    Container(
                      height: 48,
                      margin: const EdgeInsets.symmetric(vertical: 10),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                          width: 1.0,
                        ),
                      ),
                      child: Stack(
                        children: [
                          AnimatedAlign(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            alignment: sheetMode == 0 ? Alignment.centerRight : Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: 0.5,
                              heightFactor: 1.0,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: primaryCol,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: primaryCol.withValues(alpha: 0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Row(
                            children: [
                              // خيار 1: اختبار مجموعة
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    if (sheetMode != 0) {
                                      HapticFeedback.selectionClick();
                                      setSheetState(() => sheetMode = 0);
                                    }
                                  },
                                  child: Center(
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.groups_rounded,
                                          size: 18,
                                          color: sheetMode == 0 ? Colors.white : (isDark ? Colors.white70 : AppColors.ink),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'اختبار مجموعة',
                                          style: GoogleFonts.changa(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.bold,
                                            color: sheetMode == 0 ? Colors.white : (isDark ? Colors.white70 : AppColors.ink),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              // خيار 2: اختبار طالب
                              Expanded(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    if (sheetMode != 1) {
                                      HapticFeedback.selectionClick();
                                      setSheetState(() => sheetMode = 1);
                                    }
                                  },
                                  child: Center(
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.person_rounded,
                                          size: 18,
                                          color: sheetMode == 1 ? Colors.white : (isDark ? Colors.white70 : AppColors.ink),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'اختبار طالب',
                                          style: GoogleFonts.changa(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.bold,
                                            color: sheetMode == 1 ? Colors.white : (isDark ? Colors.white70 : AppColors.ink),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // ── Group Selector Strip (مشترك للجهتين لتحديد المجموعة) ──
                    if (groups.isNotEmpty) ...[
                      Text(
                        'المجموعة التابع لها الاختبار:',
                        style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkMuted : AppColors.muted),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: groups.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 6),
                          itemBuilder: (_, i) {
                            final g = groups[i];
                            final isSel = g.id == currentGroupId;
                            return AppScaleButton(
                              onTap: () {
                                setSheetState(() {
                                  currentGroupId = g.id;
                                  final st = studentsP.students.where((s) => s.groupId == g.id).toList();
                                  currentStudent = st.isNotEmpty ? st.first : null;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  color: isSel ? (isDark ? const Color(0xFF2F6B4D) : primaryCol) : (isDark ? const Color(0xFF133224) : AppColors.lightBg),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSel ? (isDark ? const Color(0xFF2F6B4D) : primaryCol) : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  g.name,
                                  style: GoogleFonts.alexandria(
                                    fontSize: 12,
                                    fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                                    color: isSel ? const Color(0xFFF3EBD6) : (isDark ? AppColors.darkMuted : AppColors.lightInk),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // ══════════════════════════════════════════════════════════
                    // محتوى السلايد 0: اختبار مجموعة
                    // ══════════════════════════════════════════════════════════
                    if (sheetMode == 0) ...[
                      // اقتراحات الأسماء
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: groupSuggestions.map((s) {
                          return AppScaleButton(
                            onTap: () => setSheetState(() => groupNameCtrl.text = s),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                              ),
                              child: Text(
                                s,
                                style: GoogleFonts.alexandria(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppColors.darkMuted : AppColors.lightInk,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),

                      // اسم الاختبار
                      TextFormField(
                        controller: groupNameCtrl,
                        textDirection: TextDirection.rtl,
                        style: GoogleFonts.alexandria(fontSize: 13.5),
                        decoration: const InputDecoration(
                          labelText: 'عنوان أو اسم الاختبار للمجموعة *',
                          hintText: 'مثال: امتحان شهر أكتوبر',
                          prefixIcon: Icon(Icons.title_rounded),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى إدخال اسم الاختبار' : null,
                      ),
                      const SizedBox(height: 12),

                      // الدرجة الكلية
                      TextFormField(
                        controller: groupMarksCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                        style: GoogleFonts.changa(fontSize: 14),
                        decoration: const InputDecoration(
                          labelText: 'الدرجة الكلية للاختبار *',
                          prefixIcon: Icon(Icons.grade_rounded),
                        ),
                        validator: (v) => AppValidators.positiveNumber(v, 'الدرجة الكلية'),
                      ),
                      const SizedBox(height: 8),

                      // Quick Marks Chips
                      Row(
                        children: [10, 20, 30, 50, 100].map((m) {
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              child: AppScaleButton(
                                onTap: () => setSheetState(() => groupMarksCtrl.text = m.toString()),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF1B2821) : const Color(0xFFEDF3EF),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    ArabicNumbers.convert(m),
                                    style: GoogleFonts.changa(fontSize: 11.5, fontWeight: FontWeight.bold, color: primaryCol),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      // تاريخ الاختبار
                      GestureDetector(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2030),
                          );
                          if (picked != null) {
                            setSheetState(() => selectedDate = picked);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.calendar_month_rounded, color: primaryCol, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'تاريخ الاختبار: ${AppDateUtils.formatArabicDate(selectedDate)}',
                                  style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Icon(Icons.arrow_forward_ios_rounded, size: 14, color: isDark ? AppColors.darkMuted : AppColors.muted),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // زر حفظ الاختبار للمجموعة
                      AppScaleButton(
                        onTap: () async {
                          if (!formKey.currentState!.validate()) return;
                          if (currentGroupId == null) return;

                          final exam = ExamModel(
                            id: uuid.v4(),
                            groupId: currentGroupId!,
                            name: groupNameCtrl.text.trim(),
                            totalMarks: double.tryParse(groupMarksCtrl.text) ?? 20.0,
                            date: selectedDate,
                          );

                          await provider.addExam(exam);

                          if (sheetCtx.mounted) {
                            Navigator.pop(sheetCtx);
                          }

                          if (context.mounted) {
                            AppToast.showSuccess(
                              context,
                              'تم إنشاء اختبار "${exam.name}" بنجاح',
                              belowAppBar: true,
                            );
                          }
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: primaryCol,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(color: primaryCol.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 3)),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'حفظ وإنشاء الاختبار الآن',
                            style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ]

                    // ══════════════════════════════════════════════════════════
                    // محتوى السلايد 1: اختبار طالب
                    // ══════════════════════════════════════════════════════════
                    else ...[
                      // اختيار الطالب
                      Text(
                        'اختر الطالب المستهدف:',
                        style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkMuted : AppColors.muted),
                      ),
                      const SizedBox(height: 6),
                      if (groupStudents.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1B2821) : const Color(0xFFEDF3EF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Text('لا يوجد طلاب في هذه المجموعة', style: GoogleFonts.alexandria(fontSize: 12, color: isDark ? AppColors.darkMuted : AppColors.muted)),
                        )
                      else
                        SizedBox(
                          height: 46,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: groupStudents.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final st = groupStudents[i];
                              final isSel = st.id == currentStudent?.id;
                              return AppScaleButton(
                                onTap: () => setSheetState(() => currentStudent = st),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isSel ? (isDark ? const Color(0xFF2F6B4D) : primaryCol) : (isDark ? const Color(0xFF133224) : AppColors.lightBg),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSel ? (isDark ? const Color(0xFF2F6B4D) : primaryCol) : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                                      width: isSel ? 1.5 : 1.0,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundColor: isSel ? Colors.white24 : primaryCol.withValues(alpha: 0.15),
                                        child: Text(
                                          st.name.isNotEmpty ? st.name[0] : 'ط',
                                          style: GoogleFonts.changa(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: isSel ? const Color(0xFFF3EBD6) : primaryCol,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        st.name,
                                        style: GoogleFonts.alexandria(
                                          fontSize: 12,
                                          fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
                                          color: isSel ? const Color(0xFFF3EBD6) : (isDark ? AppColors.darkMuted : AppColors.lightInk),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 12),

                      // اقتراحات سريعة لنوع الامتحان
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: studentSuggestions.map((s) {
                          return AppScaleButton(
                            onTap: () => setSheetState(() => studentTitleCtrl.text = s),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                              ),
                              child: Text(
                                s,
                                style: GoogleFonts.alexandria(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppColors.darkMuted : AppColors.lightInk,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),

                      // عنوان أو نوع الامتحان
                      TextFormField(
                        controller: studentTitleCtrl,
                        textDirection: TextDirection.rtl,
                        style: GoogleFonts.alexandria(fontSize: 13.5),
                        decoration: const InputDecoration(
                          labelText: 'عنوان أو نوع الامتحان *',
                          prefixIcon: Icon(Icons.quiz_rounded),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى إدخال اسم الاختبار' : null,
                      ),
                      const SizedBox(height: 12),

                      // درجة الطالب + الدرجة الكلية في صف واحد مع مؤشر النسبة
                      Row(
                        children: [
                          // درجة الطالب
                          Expanded(
                            child: TextFormField(
                              controller: studentScoreCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                              style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold),
                              onChanged: (_) => setSheetState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'درجة الطالب *',
                                hintText: 'مثال: 18',
                                prefixIcon: Icon(Icons.check_circle_outline_rounded),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'الدرجة مطلوبة';
                                final parsed = double.tryParse(v.trim());
                                if (parsed == null || parsed < 0) return 'لا يمكن أن تكون الدرجة سالبة';
                                final total = double.tryParse(studentTotalCtrl.text.trim()) ?? 20.0;
                                if (parsed > total) return 'الدرجة لا يمكن أن تتجاوز الدرجة الكلية';
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),

                          // الدرجة الكلية
                          Expanded(
                            child: TextFormField(
                              controller: studentTotalCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                              style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold),
                              onChanged: (_) => setSheetState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'الدرجة الكلية *',
                                prefixIcon: Icon(Icons.grade_rounded),
                              ),
                              validator: (v) => AppValidators.positiveNumber(v, 'الدرجة الكلية'),
                            ),
                          ),
                        ],
                      ),

                      // Live preview pill
                      if (previewPercent != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: isDark
                                ? (previewPercent >= 50 ? AppColors.darkGreenSoft : AppColors.darkRedSoft)
                                : (previewPercent >= 50 ? AppColors.greenSoft : AppColors.redSoft),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                previewPercent >= 50 ? Icons.verified_rounded : Icons.info_outline_rounded,
                                size: 16,
                                color: previewPercent >= 50
                                    ? (isDark ? const Color(0xFF4ADE80) : AppColors.green)
                                    : (isDark ? AppColors.darkRed : AppColors.red),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'النسبة: ${ArabicNumbers.convert(previewPercent)}٪ - ${previewPercent >= 85 ? "ممتاز " : previewPercent >= 50 ? "ناجح " : "يحتاج متابعة "}',
                                style: GoogleFonts.changa(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: previewPercent >= 50
                                      ? (isDark ? const Color(0xFF4ADE80) : AppColors.green)
                                      : (isDark ? AppColors.darkRed : AppColors.red),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 14),

                      // تاريخ الامتحان
                      GestureDetector(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2030),
                          );
                          if (picked != null) {
                            setSheetState(() => selectedDate = picked);
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1B2821) : const Color(0xFFEDF3EF),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isDark ? const Color(0xFF2C4035) : const Color(0xFFC7D7CE)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.calendar_month_rounded, color: primaryCol, size: 18),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'تاريخ الامتحان: ${AppDateUtils.formatArabicDate(selectedDate)}',
                                  style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Icon(Icons.arrow_forward_ios_rounded, size: 14, color: isDark ? AppColors.darkMuted : AppColors.muted),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // زر حفظ النتيجة للطالب
                      AppScaleButton(
                        onTap: () async {
                          if (!formKey.currentState!.validate()) return;
                          if (currentStudent == null || currentGroupId == null) {
                            AppToast.showWarning(
                              context,
                              'يرجى اختيار طالب أولاً',
                              belowAppBar: true,
                            );
                            return;
                          }

                          final marks = double.parse(studentScoreCtrl.text);
                          final totalMarks = double.parse(studentTotalCtrl.text);
                          final studentId = currentStudent!.id;
                          final groupId = currentGroupId!;

                          await provider.addStudentExam(
                            studentId: studentId,
                            groupId: groupId,
                            examName: studentTitleCtrl.text.trim(),
                            marks: marks,
                            totalMarks: totalMarks,
                            date: selectedDate,
                          );

                          if (sheetCtx.mounted) {
                            Navigator.pop(sheetCtx);
                          }

                          if (context.mounted) {
                            AppToast.showSuccess(
                              context,
                              'تم تسجيل امتحان "${studentTitleCtrl.text.trim()}" للطالب ${currentStudent!.name} بنجاح (${ArabicNumbers.convert(marks.toInt())}/${ArabicNumbers.convert(totalMarks.toInt())})',
                              belowAppBar: true,
                            );
                          }
                        },
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: primaryCol,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(color: primaryCol.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 3)),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'تسجيل وحفظ النتيجة',
                            style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
