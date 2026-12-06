import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_animations.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/activity_log_repository.dart';
import '../../data/repositories/exam_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../certificates/certificate_editor_screen.dart';
import '../settings/settings_provider.dart';

class ExamMarksScreen extends StatefulWidget {
  final ExamModel exam;

  const ExamMarksScreen({super.key, required this.exam});

  @override
  State<ExamMarksScreen> createState() => _ExamMarksScreenState();
}

class _ExamMarksScreenState extends State<ExamMarksScreen> {
  final ExamRepository _examRepo = ExamRepository();
  final StudentRepository _studentRepo = StudentRepository();
  final ActivityLogRepository _activityLogRepo = ActivityLogRepository();
  final _uuid = const Uuid();

  List<StudentModel> _students = [];
  Map<String, TextEditingController> _controllers = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadExamData();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExamData() async {
    setState(() => _loading = true);
    final students = await _studentRepo.getByGroup(widget.exam.groupId);
    final results = await _examRepo.getResults(widget.exam.id);
    final resultMap = {for (final r in results) r.studentId: r.marks};

    final controllers = <String, TextEditingController>{};
    for (final s in students) {
      final marks = resultMap[s.id];
      controllers[s.id] = TextEditingController(
        text: marks != null ? marks.toInt().toString() : '',
      );
    }

    if (mounted) {
      setState(() {
        _students = students;
        _controllers = controllers;
        _loading = false;
      });
    }
  }

  double? _parseMark(String text) {
    if (text.trim().isEmpty) return null;
    return double.tryParse(text.trim());
  }

  Future<void> _sendWhatsAppResult(StudentModel student, double marks) async {
    final phone = student.parentPhone.isNotEmpty ? student.parentPhone : student.phone;
    if (phone.isEmpty) {
      AppToast.showWarning(
        context,
        'لا يوجد رقم هاتف مسجل للطالب ${student.name}',
        belowAppBar: true,
      );
      return;
    }

    final cleaned = AppValidators.cleanPhone(phone);
    final total = widget.exam.totalMarks;
    final percent = (marks / total * 100).round();
    
    final settings = context.read<SettingsProvider>();
    final template = settings.templateExam;
    final messageText = template
        .replaceAll('{student}', student.name)
        .replaceAll('{exam}', widget.exam.name)
        .replaceAll('{mark}', ArabicNumbers.convert(marks.toInt()))
        .replaceAll('{total}', ArabicNumbers.convert(total.toInt()))
        .replaceAll('{percent}', ArabicNumbers.convert(percent));

    final message = Uri.encodeComponent(messageText);
    final url = Uri.parse('https://wa.me/$cleaned?text=$message');

    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  void _fillFullMarks() {
    setState(() {
      for (final s in _students) {
        _controllers[s.id]?.text = widget.exam.totalMarks.toInt().toString();
      }
    });
    AppToast.showSuccess(
      context,
      'تم تعيين الدرجة النهائية (${ArabicNumbers.convert(widget.exam.totalMarks.toInt())}) لجميع الطلاب',
      belowAppBar: true,
    );
  }

  void _clearAllMarks() {
    setState(() {
      for (final s in _students) {
        _controllers[s.id]?.clear();
      }
    });
    AppToast.showInfo(
      context,
      'تم تفريغ حقول الدرجات',
      belowAppBar: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Calculate Stats: High, Low, Average, Pass Rate
    final marksList = <double>[];
    for (final s in _students) {
      final m = _parseMark(_controllers[s.id]?.text ?? '');
      if (m != null) marksList.add(m);
    }

    double? highest;
    double? lowest;
    double average = 0;
    double passRate = 0;

    if (marksList.isNotEmpty) {
      highest = marksList.reduce((a, b) => a > b ? a : b);
      lowest = marksList.reduce((a, b) => a < b ? a : b);
      average = marksList.reduce((a, b) => a + b) / marksList.length;
      final passCount = marksList.where((m) => (m / widget.exam.totalMarks) >= 0.5).length;
      passRate = (passCount / marksList.length) * 100;
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'رصد درجات: ${widget.exam.name}',
          style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (!_loading && _students.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              tooltip: 'إجراءات سريعة للرصد',
              onSelected: (val) {
                if (val == 'full') {
                  _fillFullMarks();
                } else if (val == 'clear') {
                  _clearAllMarks();
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem(
                  value: 'full',
                  child: Row(
                    children: [
                      const Icon(Icons.star_rounded, color: Color(0xFFD97706), size: 18),
                      const SizedBox(width: 8),
                      Text('الدرجة النهائية للجميع (${widget.exam.totalMarks.toInt()})', style: GoogleFonts.alexandria()),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'clear',
                  child: Row(
                    children: [
                      const Icon(Icons.clear_all_rounded, color: AppColors.red, size: 18),
                      const SizedBox(width: 8),
                      Text('مسح وتفريغ كل الحقول', style: GoogleFonts.alexandria(color: AppColors.red)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(
              children: [
                // Stats Summary Cards Header
                if (marksList.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      border: Border(
                        bottom: BorderSide(
                          color: isDark ? AppColors.darkBorder : AppColors.border,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        _buildMiniStat('أعلى درجة', highest != null ? ArabicNumbers.convert(highest.toInt()) : '-', AppColors.green, isDark),
                        const SizedBox(width: 8),
                        _buildMiniStat('أدنى درجة', lowest != null ? ArabicNumbers.convert(lowest.toInt()) : '-', AppColors.red, isDark),
                        const SizedBox(width: 8),
                        _buildMiniStat('المتوسط', ArabicNumbers.convert(average.toStringAsFixed(1)), isDark ? AppColors.darkPrimary : AppColors.primary, isDark),
                        const SizedBox(width: 8),
                        _buildMiniStat('نسبة النجاح', '${ArabicNumbers.convert(passRate.round())}٪', AppColors.orange, isDark),
                      ],
                    ),
                  ),
                  _buildSmartExamPerformanceBanner(marksList, highest, lowest, average, passRate, isDark),
                ],

                // Students Marks Entry List
                Expanded(
                  child: _students.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.people_outline_rounded, size: 54, color: isDark ? AppColors.darkMuted : AppColors.muted),
                                const SizedBox(height: 12),
                                Text(
                                  'لا يوجد طلاب مسجلين في هذه المجموعة',
                                  style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkMuted : AppColors.muted),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'أضف طلاباً للمجموعة أولاً لتتمكن من رصد درجات الاختبار لهم',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.alexandria(fontSize: 12.5, color: isDark ? AppColors.darkMuted : AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _students.length,
                          separatorBuilder: (_, index) => const SizedBox(height: 10),
                          itemBuilder: (context, idx) {
                            final student = _students[idx];
                            final ctrl = _controllers[student.id];
                            final currentMark = _parseMark(ctrl?.text ?? '');
                            final isOverLimit = currentMark != null && (currentMark > widget.exam.totalMarks || currentMark < 0);
                            final percent = (currentMark != null && !isOverLimit)
                                ? (currentMark / widget.exam.totalMarks * 100)
                                : null;
                            final isTop = currentMark != null && highest != null && currentMark == highest && marksList.length > 1 && currentMark > 0;
                            final isWeak = currentMark != null && !isOverLimit && (currentMark < widget.exam.totalMarks * 0.5);
                            final isExcellent = percent != null && percent >= 85 && !isTop;

                            final card = Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(context).cardColor,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isOverLimit
                                      ? AppColors.red
                                      : (isTop
                                          ? const Color(0xFFD97706)
                                          : (isWeak
                                              ? AppColors.red.withValues(alpha: 0.7)
                                              : (isDark ? AppColors.darkBorder : AppColors.border))),
                                  width: (isOverLimit || isTop || isWeak) ? 1.4 : 1.0,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Hero(
                                    tag: 'student_avatar_${student.id}',
                                    child: CircleAvatar(
                                      radius: 20,
                                      backgroundColor: isOverLimit
                                          ? AppColors.red.withValues(alpha: 0.15)
                                          : (isTop
                                              ? const Color(0xFFFEF3C7)
                                              : (isDark ? AppColors.darkNavActiveBg : AppColors.chipTeal)),
                                      child: Text(
                                        student.name.isNotEmpty ? student.name[0] : 'ط',
                                        style: GoogleFonts.changa(
                                          fontWeight: FontWeight.bold,
                                          color: isOverLimit
                                              ? AppColors.red
                                              : (isTop
                                                  ? const Color(0xFFD97706)
                                                  : (isDark ? AppColors.darkPrimary : AppColors.primary)),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                student.name,
                                                style: GoogleFonts.changa(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.bold,
                                                  color: isDark ? AppColors.darkText : AppColors.ink,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            if (isTop) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFEF3C7),
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(color: const Color(0xFFFDE68A), width: 0.8),
                                                ),
                                                child: Text(
                                                  'أعلى درجة',
                                                  style: GoogleFonts.alexandria(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: const Color(0xFF92400E),
                                                  ),
                                                ),
                                              ),
                                            ] else if (isWeak) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: isDark ? AppColors.darkRedSoft : AppColors.redSoft,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  'يحتاج دعم',
                                                  style: GoogleFonts.alexandria(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: isDark ? AppColors.darkRed : AppColors.red,
                                                  ),
                                                ),
                                              ),
                                            ] else if (isExcellent) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                                decoration: BoxDecoration(
                                                  color: isDark ? AppColors.darkGreenSoft : AppColors.chipTeal,
                                                  borderRadius: BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  'ممتاز',
                                                  style: GoogleFonts.alexandria(
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.bold,
                                                    color: isDark ? AppColors.darkPrimary : AppColors.chipTealText,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (isOverLimit)
                                          Text(
                                            'الدرجة تتجاوز ${ArabicNumbers.convert(widget.exam.totalMarks.toInt())}',
                                            style: GoogleFonts.alexandria(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.red,
                                            ),
                                          )
                                        else if (percent != null)
                                          Text(
                                            'النسبة: ${ArabicNumbers.convert(percent.round())}٪ (${percent >= 50 ? "ناجح" : "راسب"})',
                                            style: GoogleFonts.alexandria(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: percent >= 50 ? AppColors.green : AppColors.red,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),

                                  // Marks Input Field
                                  SizedBox(
                                    width: 80,
                                    height: 44,
                                    child: TextField(
                                      controller: ctrl,
                                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.changa(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                        color: isOverLimit ? AppColors.red : null,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: '/${widget.exam.totalMarks.toInt()}',
                                        contentPadding: EdgeInsets.zero,
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: BorderSide(
                                            color: isOverLimit ? AppColors.red : AppColors.border,
                                            width: isOverLimit ? 1.5 : 1.0,
                                          ),
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          borderSide: BorderSide(
                                            color: isOverLimit ? AppColors.red : (isDark ? AppColors.darkPrimary : AppColors.primary),
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                    ),
                                  ),

                                  const SizedBox(width: 8),

                                  // Actions: Certificate & WhatsApp
                                  if (currentMark != null && !isOverLimit) ...[
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFD97706), size: 20),
                                      tooltip: 'إصدار شهادة تقدير',
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => CertificateEditorScreen(
                                              initialStudent: student,
                                              initialReason: 'تقديراً لتفوقه واجتهاده في ${widget.exam.name} وحصوله على درجة (${currentMark.toInt()} من ${widget.exam.totalMarks.toInt()})',
                                              initialRank: (currentMark >= widget.exam.totalMarks * 0.9)
                                                  ? 'الدرجة النهائية / امتياز'
                                                  : 'تفوق ونجاح',
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.send_rounded, color: Color(0xFF25D366), size: 20),
                                      tooltip: 'إرسال النتيجة لولي الأمر',
                                      onPressed: () => _sendWhatsAppResult(student, currentMark),
                                    ),
                                  ],
                                ],
                              ),
                            );
                            return idx < 10 ? card.animateEntrance(index: idx) : card;
                          },
                        ),
                ),

                // Save All Marks Button
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightCard,
                    border: Border(
                      top: BorderSide(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        width: 1.0,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: AppButton(
                      label: 'حفظ جميع الدرجات',
                      icon: Icons.check_circle_rounded,
                      loading: _saving,
                      width: double.infinity,
                      onPressed: _saveResults,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(label, style: GoogleFonts.alexandria(fontSize: 10, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkMuted : AppColors.muted)),
            const SizedBox(height: 2),
            Text(value, style: GoogleFonts.changa(fontSize: 13, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _buildSmartExamPerformanceBanner(
    List<double> marksList,
    double? highest,
    double? lowest,
    double average,
    double passRate,
    bool isDark,
  ) {
    if (marksList.isEmpty) return const SizedBox.shrink();

    final excellentCount = marksList.where((m) => (m / widget.exam.totalMarks) >= 0.85).length;
    final weakCount = marksList.where((m) => (m / widget.exam.totalMarks) < 0.50).length;

    String advice;
    Color alertColor;
    IconData alertIcon;

    if (passRate >= 85) {
      advice = 'نتائج استثنائية! نسبة النجاح ${ArabicNumbers.convert(passRate.round())}٪، و($excellentCount) طلاب حققوا امتيازاً.';
      alertColor = isDark ? AppColors.darkPrimary : AppColors.primary;
      alertIcon = Icons.stars_rounded;
    } else if (passRate < 50) {
      advice = 'تنبيه: أكثر من نصف الطلاب (${ArabicNumbers.convert((100 - passRate).round())}٪) لم يجتازوا الاختبار. يُنصح بمراجعة المفاهيم الصعبة.';
      alertColor = isDark ? AppColors.darkRed : AppColors.red;
      alertIcon = Icons.warning_amber_rounded;
    } else if (weakCount > 0) {
      advice = 'يوجد ($weakCount) طلاب بحاجة لدعم إضافي في هذا الدرس، بينما حقق ($excellentCount) طلاب تقديراً ممتازاً.';
      alertColor = isDark ? AppColors.darkOrange : AppColors.orange;
      alertIcon = Icons.insights_rounded;
    } else {
      advice = 'مستوى الطلاب متقارب ومستقر بمتوسط عام ${ArabicNumbers.convert(average.toStringAsFixed(1))} من ${widget.exam.totalMarks.toInt()}.';
      alertColor = isDark ? AppColors.darkPrimary : AppColors.primary;
      alertIcon = Icons.check_circle_outline_rounded;
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: alertColor.withValues(alpha: isDark ? 0.14 : 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: alertColor.withValues(alpha: 0.35), width: 1.0),
      ),
      child: Row(
        children: [
          Icon(alertIcon, color: alertColor, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              advice,
              style: GoogleFonts.alexandria(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkText : AppColors.lightInk,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveResults() async {
    // Check for any invalid marks
    for (final s in _students) {
      final marks = _parseMark(_controllers[s.id]?.text ?? '');
      if (marks != null && (marks > widget.exam.totalMarks || marks < 0)) {
        AppToast.showError(
          context,
          'توجد درجات غير صحيحة تتجاوز الدرجة الكلية (${ArabicNumbers.convert(widget.exam.totalMarks.toInt())}) للطالب ${s.name}',
          belowAppBar: true,
        );
        return;
      }
    }

    setState(() => _saving = true);

    // Fetch existing results to compute points delta accurately
    final existingResults = await _examRepo.getResults(widget.exam.id);
    final existingMap = {for (final r in existingResults) r.studentId: r.marks};

    final results = <ExamResultModel>[];
    for (final s in _students) {
      final marks = _parseMark(_controllers[s.id]?.text ?? '');
      if (marks != null) {
        results.add(ExamResultModel(
          id: _uuid.v4(),
          examId: widget.exam.id,
          studentId: s.id,
          marks: marks,
        ));

        // Award delta points (0.5 per mark difference) to prevent duplicating points on resaving
        final oldMarks = existingMap[s.id] ?? 0.0;
        final deltaMarks = marks - oldMarks;
        final deltaPoints = (deltaMarks * 0.5).round();
        if (deltaPoints != 0) {
          await _studentRepo.addPoints(s.id, deltaPoints);
        }
      }
    }

    await _examRepo.saveResults(widget.exam.id, results);

    // Record in activity log without duplication
    await _activityLogRepo.log(
      actionType: 'exam_marks',
      title: 'رصد درجات: ${widget.exam.name}',
      description: 'تم رصد وتحديث درجات ${results.length} طالب للاختبار',
      entityId: widget.exam.id,
      entityType: 'exam',
      replaceExisting: true,
    );

    if (mounted) {
      setState(() => _saving = false);
      AppToast.showSuccess(
        context,
        'تم حفظ الدرجات وتحديث نقاط الطلاب بنجاح',
        belowAppBar: true,
      );
      Navigator.pop(context, true);
    }
  }
}

