import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/utils/contact_helper.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/confirmation_dialog.dart';
import '../../../core/widgets/shared_widgets.dart';
import '../../../data/models/exam_model.dart';
import '../../../data/models/student_model.dart';
import '../../../data/repositories/student_repository.dart';
import '../../exams/exams_provider.dart';
import '../../settings/settings_provider.dart';
import '../models/quiz_models.dart';
import '../services/cloudflare_quiz_service.dart';

/// مشاركة الكويز ومتابعة النتائج ورصد الدرجات محلياً
class QuizDetailsScreen extends StatefulWidget {
  final OnlineQuizDraft quiz;
  final List<StudentModel>? groupStudents;

  const QuizDetailsScreen({
    super.key,
    required this.quiz,
    this.groupStudents,
  });

  @override
  State<QuizDetailsScreen> createState() => _QuizDetailsScreenState();
}

class _QuizDetailsScreenState extends State<QuizDetailsScreen> {
  final CloudflareQuizService _quizService = CloudflareQuizService();
  final TextEditingController _searchCtrl = TextEditingController();

  List<QuizSubmission> _submissions = [];
  List<StudentModel> _students = [];
  bool _isLoadingResults = true;
  bool _isSavingGrades = false;
  bool _isTogglingStatus = false;
  late bool _isClosed;
  String? _errorMessage;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _isClosed = widget.quiz.isClosed;
    if (widget.groupStudents != null && widget.groupStudents!.isNotEmpty) {
      _students = widget.groupStudents!;
    }
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String get _examUrl =>
      widget.quiz.publishedUrl ?? CloudflareQuizService.getExamUrl(widget.quiz.id);

  Future<void> _loadInitialData() async {
    if (_students.isEmpty && widget.quiz.groupId.isNotEmpty) {
      try {
        final loaded = await StudentRepository().getByGroup(widget.quiz.groupId);
        if (mounted) setState(() => _students = loaded);
      } catch (e) {
        AppLogger.w('Failed to load group students for quiz', tag: 'QuizDetails', error: e);
      }
    }
    await _refreshResults();
  }

  Future<void> _refreshResults() async {
    setState(() {
      _isLoadingResults = true;
      _errorMessage = null;
    });
    try {
      final results = await _quizService.fetchExamResults(widget.quiz.id);
      if (!mounted) return;
      setState(() {
        _submissions = results;
        _isLoadingResults = false;
      });
    } catch (e) {
      AppLogger.w('Failed to refresh quiz results', tag: 'QuizDetails', error: e);
      if (!mounted) return;
      setState(() {
        _isLoadingResults = false;
        _errorMessage = 'تعذر تحديث النتائج، تحقق من الاتصال بالإنترنت';
      });
    }
  }

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    if (error) {
      AppToast.showError(context, message, belowAppBar: true);
    } else {
      AppToast.showSuccess(context, message, belowAppBar: true);
    }
  }

  Future<void> _toggleStatus() async {
    final close = !_isClosed;
    setState(() => _isTogglingStatus = true);
    final ok = await _quizService.toggleExamStatus(widget.quiz.id, close);
    if (!mounted) return;

    if (!ok) {
      setState(() => _isTogglingStatus = false);
      _toast('تعذر تغيير حالة الكويز، تحقق من الاتصال', error: true);
      return;
    }

    setState(() {
      _isClosed = close;
      _isTogglingStatus = false;
    });
    await _quizService.saveDraft(widget.quiz.copyWith(isClosed: close));
    _toast(close ? 'تم إيقاف استقبال الإجابات' : 'تم استئناف استقبال الإجابات');
  }

  void _copyLink() {
    Clipboard.setData(ClipboardData(text: _examUrl));
    HapticFeedback.lightImpact();
    _toast('تم نسخ الرابط');
  }

  Future<void> _shareLink() async {
    final settings = context.read<SettingsProvider>();
    final message = ContactHelper.formatTemplate(
      settings.templateOnlineQuiz,
      quizTitle: widget.quiz.title,
      groupName: widget.quiz.groupName,
      duration: ArabicNumbers.convert(widget.quiz.durationMin),
      link: _examUrl,
      teacherName: settings.teacherName,
    );
    await SharePlus.instance.share(ShareParams(text: message, subject: widget.quiz.title));
  }

  Future<void> _preview() async {
    final uri = Uri.parse(_examUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _toast('تعذر فتح المتصفح', error: true);
    }
  }

  Future<void> _clearSubmissions() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'تصفير النتائج',
      message: 'سيتم مسح تسليمات '
          '${ArabicNumbers.convert(_submissions.length)} طالب نهائياً من السيرفر.',
      confirmLabel: 'مسح',
      danger: true,
    );
    if (confirmed != true) return;

    final ok = await _quizService.clearExamSubmissions(widget.quiz.id);
    if (!ok) {
      _toast('تعذر مسح النتائج، تحقق من الاتصال', error: true);
      return;
    }
    await _refreshResults();
    _toast('تم مسح النتائج');
  }

  Future<void> _deleteExam() async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'حذف الكويز',
      message: 'سيتم حذف "${widget.quiz.title}" من السيرفر ومن الجهاز '
          'مع كل الإجابات، ولا يمكن التراجع.',
      confirmLabel: 'حذف نهائي',
      danger: true,
    );
    if (confirmed != true) return;

    await _quizService.deleteExamFromServer(widget.quiz.id);
    await _quizService.deleteDraft(widget.quiz.id);
    if (mounted) Navigator.pop(context, true);
  }

  List<QuizSubmission> get _filteredSubmissions {
    final query = _search.trim().toLowerCase();
    final list = _submissions.where((sub) {
      if (query.isEmpty) return true;
      return sub.studentName.toLowerCase().contains(query);
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    return list;
  }

  List<StudentModel> get _pendingStudents {
    return QuizSubmissionMatcher.pendingStudents(_submissions, _students);
  }

  void _shareResultsReport() {
    if (_submissions.isEmpty) {
      _toast('لا توجد نتائج لمشاركتها');
      return;
    }

    final sorted = List<QuizSubmission>.from(_submissions)
      ..sort((a, b) => b.score.compareTo(a.score));
    final buffer = StringBuffer()
      ..writeln('تقرير نتائج: ${widget.quiz.title}')
      ..writeln('المجموعة: ${widget.quiz.groupName}')
      ..writeln('عدد التسليمات: ${_submissions.length}')
      ..writeln();

    for (var i = 0; i < sorted.length; i++) {
      final s = sorted[i];
      final flag = s.hasSuspiciousActivity ? ' (غادر الشاشة ${s.tabSwitches}x)' : '';
      buffer.writeln(
        '${i + 1}. ${s.studentName}: '
        '${s.score.toInt()}/${s.totalScore.toInt()} '
        '(${s.percentage.toInt()}%)$flag',
      );
    }
    SharePlus.instance.share(
      ShareParams(text: buffer.toString(), subject: 'نتائج ${widget.quiz.title}'),
    );
  }

  Future<void> _commitGrades() async {
    if (_submissions.isEmpty) {
      _toast('لا توجد تسليمات لرصدها');
      return;
    }

    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'رصد الدرجات',
      message: 'سيتم إنشاء سجل اختبار باسم "${widget.quiz.title}" '
          'ورصد درجات ${ArabicNumbers.convert(_submissions.length)} طالب في السجل المحلي.',
      confirmLabel: 'رصد',
    );
    if (confirmed != true) return;
    if (!mounted) return;

    setState(() => _isSavingGrades = true);
    try {
      final examsP = context.read<ExamsProvider>();
      final groupId = widget.quiz.groupId;
      final totalMarks = widget.quiz.totalPoints > 0
          ? widget.quiz.totalPoints
          : (_submissions.isNotEmpty ? _submissions.first.totalScore : 10.0);

      final existing = examsP
          .getForGroup(groupId)
          .where((e) => e.exam.id == widget.quiz.id)
          .firstOrNull;

      if (existing == null) {
        await examsP.addExam(
          ExamModel(
            id: widget.quiz.id,
            groupId: groupId,
            name: widget.quiz.title,
            totalMarks: totalMarks,
            date: DateTime.now(),
          ),
        );
      }

      final batch = <Map<String, dynamic>>[];
      final seenStudentIds = <String>{};
      int unmatchedCount = 0;

      for (final sub in _submissions) {
        final matched = QuizSubmissionMatcher.matchStudent(sub, _students);
        if (matched != null) {
          if (seenStudentIds.add(matched.id)) {
            batch.add({'student_id': matched.id, 'marks': sub.score});
          }
        } else {
          unmatchedCount++;
        }
      }

      if (batch.isNotEmpty) {
        await examsP.saveResults(widget.quiz.id, groupId, batch);
      }
      HapticFeedback.heavyImpact();
      if (batch.isEmpty && unmatchedCount > 0) {
        _toast('تعذر ربط أي تسليم بقائمة طلاب المجموعة', error: true);
      } else if (unmatchedCount > 0) {
        _toast(
          'تم رصد درجات ${ArabicNumbers.convert(batch.length)} طالب (تعذر مطابقة ${ArabicNumbers.convert(unmatchedCount)} تسليم)',
        );
      } else {
        _toast('تم رصد درجات ${ArabicNumbers.convert(batch.length)} طالب');
      }
    } catch (e) {
      AppLogger.e('Failed to commit quiz grades locally', tag: 'QuizDetails', error: e);
      _toast('تعذر رصد الدرجات: $e', error: true);
    } finally {
      if (mounted) setState(() => _isSavingGrades = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.quiz.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.changa(fontSize: 16.5, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'تحديث النتائج',
            onPressed: _isLoadingResults ? null : _refreshResults,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            onSelected: (value) {
              switch (value) {
                case 'share':
                  _shareLink();
                case 'preview':
                  _preview();
                case 'report':
                  _shareResultsReport();
                case 'clear':
                  _clearSubmissions();
                case 'delete':
                  _deleteExam();
              }
            },
            itemBuilder: (_) => [
              _menuItem('share', Icons.share_rounded, 'مشاركة الرابط'),
              _menuItem('preview', Icons.open_in_browser_rounded, 'فتح كطالب'),
              _menuItem('report', Icons.analytics_outlined, 'مشاركة النتائج'),
              _menuItem('clear', Icons.restart_alt_rounded, 'تصفير النتائج'),
              const PopupMenuDivider(),
              _menuItem('delete', Icons.delete_outline_rounded, 'حذف الكويز',
                  danger: true),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshResults,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            _buildStatusCard(isDark, primary),
            const SizedBox(height: 12),
            _buildShareCard(isDark, primary),
            const SizedBox(height: 20),
            _buildResultsHeader(isDark),
            const SizedBox(height: 10),
            _buildResultsSection(isDark, primary),
          ],
        ),
      ),
      bottomNavigationBar:
          _submissions.isEmpty ? null : _buildCommitBar(isDark, primary),
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    IconData icon,
    String label, {
    bool danger = false,
  }) {
    final color = danger ? AppColors.red : null;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: GoogleFonts.alexandria(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard(bool isDark, Color primary) {
    final color = _isClosed
        ? (isDark ? AppColors.darkRed : AppColors.red)
        : (isDark ? AppColors.darkPrimary : AppColors.green);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              _isClosed ? Icons.lock_outline_rounded : Icons.public_rounded,
              size: 20,
              color: color,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isClosed ? 'الاستقبال موقوف' : 'الكويز نشط',
                  style: GoogleFonts.changa(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkText : AppColors.lightInk,
                  ),
                ),
                Text(
                  _isClosed
                      ? 'الطلاب لا يستطيعون الدخول أو التسليم'
                      : 'يمكن للطلاب فتح الرابط والتسليم',
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _isTogglingStatus ? null : _toggleStatus,
            style: TextButton.styleFrom(
              foregroundColor: color,
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            child: _isTogglingStatus
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _isClosed ? 'استئناف' : 'إيقاف',
                    style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildShareCard(bool isDark, Color primary) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: QrImageView(
                  data: _examUrl,
                  version: QrVersions.auto,
                  size: 96,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Color(0xFF1A422F),
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF02110C),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'رابط الدخول',
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        color:
                            isDark ? AppColors.darkMuted : AppColors.lightMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _examUrl,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _copyLink,
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: Text(
                              'نسخ',
                              style: GoogleFonts.alexandria(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _shareLink,
                            icon: const Icon(Icons.share_rounded, size: 16),
                            label: Text(
                              'مشاركة',
                              style: GoogleFonts.alexandria(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: _preview,
              icon: const Icon(Icons.open_in_browser_rounded, size: 17),
              label: Text(
                'فتح الصفحة كطالب',
                style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsHeader(bool isDark) {
    return Row(
      children: [
        Text(
          'النتائج',
          style: GoogleFonts.changa(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkText : AppColors.lightInk,
          ),
        ),
        const Spacer(),
        if (_submissions.isNotEmpty)
          TextButton.icon(
            onPressed: _shareResultsReport,
            icon: const Icon(Icons.share_outlined, size: 16),
            label: Text(
              'مشاركة الكشف',
              style: GoogleFonts.alexandria(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildResultsSection(bool isDark, Color primary) {
    if (_isLoadingResults) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_errorMessage != null) {
      return SizedBox(
        height: 260,
        child: AppErrorState(
          message: _errorMessage!,
          subtitle: 'تعذر جلب التسليمات من السيرفر',
          onRetry: _refreshResults,
        ),
      );
    }

    final sorted = _filteredSubmissions;
    final pending = _pendingStudents;
    final average = _submissions.isEmpty
        ? 0
        : (_submissions.fold(0.0, (s, e) => s + e.percentage) /
                _submissions.length)
            .round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _statTile(
              'تم التسليم',
              '${ArabicNumbers.convert(_submissions.length)} / ${ArabicNumbers.convert(_students.length)}',
              isDark ? AppColors.darkPrimary : AppColors.green,
              isDark,
            ),
            const SizedBox(width: 8),
            _statTile(
              'لم يسلموا',
              ArabicNumbers.convert(pending.length),
              isDark ? AppColors.darkOrange : AppColors.orange,
              isDark,
            ),
            const SizedBox(width: 8),
            _statTile(
              'المتوسط',
              '${ArabicNumbers.convert(average)}%',
              primary,
              isDark,
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_submissions.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.hourglass_empty_rounded,
                  size: 34,
                  color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                ),
                const SizedBox(height: 8),
                Text(
                  'في انتظار تسليمات الطلاب',
                  style: GoogleFonts.alexandria(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark ? AppColors.darkText : AppColors.lightInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'شارك الرابط ثم اضغط تحديث',
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                  ),
                ),
              ],
            ),
          )
        else ...[
          _buildTopThree(isDark),
          const SizedBox(height: 10),
          Container(
            height: 40,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: TextField(
              controller: _searchCtrl,
              textDirection: TextDirection.rtl,
              style: GoogleFonts.alexandria(
                fontSize: 12.5,
                color: isDark ? AppColors.darkText : AppColors.lightInk,
              ),
              onChanged: (val) => setState(() => _search = val),
              decoration: InputDecoration(
                hintText: 'بحث باسم الطالب...',
                hintStyle: GoogleFonts.alexandria(
                  fontSize: 11.5,
                  color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                ),
                suffixIcon: _search.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _search = '');
                        },
                      ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < sorted.length; i++) ...[
            _buildSubmissionRow(sorted[i], i, isDark, primary),
            if (i < sorted.length - 1) const SizedBox(height: 6),
          ],
        ],
        if (pending.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'لم يسلموا (${ArabicNumbers.convert(pending.length)})',
            style: GoogleFonts.alexandria(
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkOrange : AppColors.orange,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final student in pending)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    student.name,
                    style: GoogleFonts.alexandria(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkOrange : AppColors.orange,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _statTile(String label, String value, Color color, bool isDark) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.changa(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.alexandria(
                fontSize: 10.5,
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopThree(bool isDark) {
    final sorted = List<QuizSubmission>.from(_submissions)
      ..sort((a, b) => b.score.compareTo(a.score));
    final top = sorted.take(3).toList();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.orange.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.emoji_events_outlined,
                size: 18,
                color: isDark ? AppColors.darkOrange : AppColors.orange,
              ),
              const SizedBox(width: 6),
              Text(
                'الأوائل',
                style: GoogleFonts.alexandria(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkOrange : AppColors.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < top.length; i++) ...[
            Row(
              children: [
                Text(
                  ArabicNumbers.convert(i + 1),
                  style: GoogleFonts.changa(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkOrange : AppColors.orange,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    top[i].studentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.alexandria(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkText : AppColors.lightInk,
                    ),
                  ),
                ),
                Text(
                  '${ArabicNumbers.convert(top[i].percentage.toInt())}%',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkPrimary : AppColors.green,
                  ),
                ),
              ],
            ),
            if (i < top.length - 1) const SizedBox(height: 5),
          ],
        ],
      ),
    );
  }

  Widget _buildSubmissionRow(
    QuizSubmission sub,
    int index,
    bool isDark,
    Color primary,
  ) {
    final color = sub.percentage >= 80
        ? (isDark ? AppColors.darkPrimary : AppColors.green)
        : (sub.percentage >= 50
            ? primary
            : (isDark ? AppColors.darkRed : AppColors.red));

    return Material(
      color: isDark ? AppColors.darkCard : AppColors.lightCard,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _showStudentSheet(sub),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  ArabicNumbers.convert(index + 1),
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sub.studentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.alexandria(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                    ),
                    if (sub.hasSuspiciousActivity)
                      Text(
                        'غادر الشاشة ${ArabicNumbers.convert(sub.tabSwitches)} مرة',
                        style: GoogleFonts.alexandria(
                          fontSize: 10.5,
                          color: isDark ? AppColors.darkRed : AppColors.red,
                        ),
                      ),
                  ],
                ),
              ),
              if (sub.hasSuspiciousActivity)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: isDark ? AppColors.darkRed : AppColors.red,
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${ArabicNumbers.convert(sub.score.toInt())} / ${ArabicNumbers.convert(sub.totalScore.toInt())}',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommitBar(bool isDark, Color primary) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isSavingGrades ? null : _commitGrades,
            icon: _isSavingGrades
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.task_alt_rounded, size: 18),
            label: Text(
              'رصد الدرجات في السجل',
              style: GoogleFonts.changa(
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showStudentSheet(QuizSubmission sub) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sub.studentName,
                            style: GoogleFonts.changa(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? AppColors.darkText
                                  : AppColors.lightInk,
                            ),
                          ),
                          if (sub.submittedAt.isNotEmpty)
                            Text(
                              sub.submittedAt,
                              style: GoogleFonts.alexandria(
                                fontSize: 11.5,
                                color: isDark
                                    ? AppColors.darkMuted
                                    : AppColors.lightMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      '${ArabicNumbers.convert(sub.score.toInt())} / ${ArabicNumbers.convert(sub.totalScore.toInt())}',
                      style: GoogleFonts.changa(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkPrimary : AppColors.green,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (sub.hasSuspiciousActivity)
                  Text(
                    'غادر شاشة الاختبار ${ArabicNumbers.convert(sub.tabSwitches)} مرة',
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.darkRed : AppColors.red,
                    ),
                  ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      final message = 'نتيجة الطالب ${sub.studentName} '
                          'في اختبار ${widget.quiz.title}: '
                          '${sub.score.toInt()} من ${sub.totalScore.toInt()} '
                          '(${sub.percentage.toInt()}%).';
                      SharePlus.instance.share(
                        ShareParams(
                          text: message,
                          subject: 'نتيجة ${sub.studentName}',
                        ),
                      );
                    },
                    icon: const Icon(Icons.share_rounded, size: 18),
                    label: Text(
                      'إرسال النتيجة لولي الأمر',
                      style: GoogleFonts.alexandria(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isDark ? AppColors.darkPrimary : AppColors.primary,
                      foregroundColor: isDark ? AppColors.darkOnPrimary : Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
