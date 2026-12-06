import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../data/models/group_model.dart';
import '../../../data/repositories/student_repository.dart';
import '../../groups/groups_provider.dart';
import '../../settings/settings_provider.dart';
import '../models/quiz_models.dart';
import '../services/cloudflare_quiz_service.dart';
import '../services/pdf_mcq_extractor_service.dart';
import 'quiz_details_screen.dart';

/// إنشاء أو تعديل كويز أونلاين (مسودة محلية ثم نشر على Cloudflare)
class CreateOnlineQuizScreen extends StatefulWidget {
  final String? initialGroupId;
  final OnlineQuizDraft? existingDraft;

  const CreateOnlineQuizScreen({
    super.key,
    this.initialGroupId,
    this.existingDraft,
  });

  @override
  State<CreateOnlineQuizScreen> createState() => _CreateOnlineQuizScreenState();
}

class _CreateOnlineQuizScreenState extends State<CreateOnlineQuizScreen> {
  final _titleController = TextEditingController();
  final _durationController = TextEditingController(text: '15');
  final _uuid = const Uuid();

  String? _selectedGroupId;
  List<QuizQuestion> _questions = [];
  bool _isPublishing = false;
  bool _isExtractingPdf = false;
  bool _shuffleQuestions = false;

  @override
  void initState() {
    super.initState();
    _selectedGroupId = widget.initialGroupId;

    final draft = widget.existingDraft;
    if (draft != null) {
      _selectedGroupId = draft.groupId;
      _titleController.text = draft.title;
      _durationController.text = draft.durationMin.toString();
      _questions = List.from(draft.questions);
      _shuffleQuestions = draft.shuffleQuestions;
    } else {
      _titleController.text = 'كويز تفاعلي سريع';
      _questions.add(_emptyQuestion());
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final groups = context.read<GroupsProvider>().groups;
      if (_selectedGroupId == null && groups.isNotEmpty) {
        setState(() => _selectedGroupId = groups.first.id);
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  QuizQuestion _emptyQuestion() => QuizQuestion(
        id: _uuid.v4(),
        text: '',
        options: ['', '', '', ''],
        correctOption: 0,
        points: 1.0,
      );

  int get _totalMarks =>
      _questions.fold(0.0, (sum, q) => sum + q.points).toInt();

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    if (error) {
      AppToast.showError(context, message, belowAppBar: true);
    } else {
      AppToast.showInfo(context, message, belowAppBar: true);
    }
  }

  void _addQuestion() {
    HapticFeedback.selectionClick();
    setState(() => _questions.add(_emptyQuestion()));
  }

  void _removeQuestion(int index) {
    if (index < 0 || index >= _questions.length) return;
    HapticFeedback.mediumImpact();

    if (_questions.length == 1) {
      setState(() => _questions[0] = _emptyQuestion());
      _toast('تم تفريغ السؤال');
      return;
    }

    final removed = _questions.removeAt(index);
    setState(() {});
    AppSnackBar.show(
      context,
      message: 'تم حذف السؤال ${ArabicNumbers.convert(index + 1)}',
      textStyle: GoogleFonts.alexandria(),
      action: SnackBarAction(
        label: 'تراجع',
        onPressed: () => setState(() => _questions.insert(index, removed)),
      ),
    );
  }

  Future<void> _importFromPdf() async {
    final settings = context.read<SettingsProvider>();
    final extractor = PdfMcqExtractorService();

    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final file = result.files.first;
    Uint8List? bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await File(file.path!).readAsBytes();
    }
    if (bytes == null || bytes.isEmpty) {
      _toast('تعذر قراءة ملف الـ PDF', error: true);
      return;
    }
    if (!mounted) return;

    setState(() => _isExtractingPdf = true);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _PdfLoadingDialog(),
    );

    try {
      final extracted = await extractor.extractFromBytes(
        bytes,
        geminiApiKey: settings.geminiApiKey,
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      if (extracted.isEmpty) {
        _toast('لم يتم العثور على أسئلة اختيار من متعدد في الملف', error: true);
        return;
      }

      setState(() {
        if (_questions.length == 1 && _questions.first.text.trim().isEmpty) {
          _questions = extracted;
        } else {
          _questions.addAll(extracted);
        }
      });
      HapticFeedback.lightImpact();
      _toast(
        'تم استخراج ${ArabicNumbers.convert(extracted.length)} سؤال من الـ PDF',
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      _toast('تعذر استخراج الأسئلة: $e', error: true);
    } finally {
      if (mounted) setState(() => _isExtractingPdf = false);
    }
  }

  OnlineQuizDraft _buildDraft({bool published = false, String? examId}) {
    final groups = context.read<GroupsProvider>().groups;
    final group = groups.where((g) => g.id == _selectedGroupId).firstOrNull;
    final title = _titleController.text.trim();

    return OnlineQuizDraft(
      id: examId ??
          widget.existingDraft?.id ??
          'draft_${DateTime.now().millisecondsSinceEpoch}',
      groupId: _selectedGroupId ?? '',
      groupName: group?.name ?? 'مجموعة عامة',
      title: title.isNotEmpty ? title : 'كويز بدون عنوان',
      durationMin: int.tryParse(_durationController.text) ?? 15,
      questions: _questions,
      createdAt: widget.existingDraft?.createdAt ?? DateTime.now(),
      isPublished: published,
      publishedUrl:
          published && examId != null ? CloudflareQuizService.getExamUrl(examId) : null,
      shuffleQuestions: _shuffleQuestions,
    );
  }

  Future<void> _saveDraft() async {
    final draft = _buildDraft();
    await CloudflareQuizService().saveDraft(draft);
    _toast('تم حفظ المسودة على الجهاز');
  }

  String? _validate() {
    if (_selectedGroupId == null || _selectedGroupId!.isEmpty) {
      return 'اختر المجموعة المستهدفة أولاً';
    }
    if (_titleController.text.trim().isEmpty) {
      return 'اكتب عنوان الكويز';
    }
    for (var i = 0; i < _questions.length; i++) {
      final q = _questions[i];
      if (q.text.trim().isEmpty) {
        return 'السؤال ${ArabicNumbers.convert(i + 1)} فارغ';
      }
      for (var opt = 0; opt < 4; opt++) {
        if (q.options.length <= opt || q.options[opt].trim().isEmpty) {
          return 'أكمل الاختيارات الأربعة للسؤال ${ArabicNumbers.convert(i + 1)}';
        }
      }
    }
    return null;
  }

  Future<void> _publish() async {
    final error = _validate();
    if (error != null) {
      _toast(error, error: true);
      return;
    }

    setState(() => _isPublishing = true);
    try {
      final students = await StudentRepository().getByGroup(_selectedGroupId!);
      if (!mounted) return;
      if (students.isEmpty) {
        _toast('المجموعة لا تحتوي على طلاب مسجلين', error: true);
        return;
      }

      final examId =
          'EX-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()}';

      final result = await CloudflareQuizService().createOnlineExam(
        examId: examId,
        teacherId: 'teacher_${AppConstants.appVersion}',
        title: _titleController.text.trim(),
        durationMin: int.tryParse(_durationController.text) ?? 15,
        questions: _questions,
        students: students.map((s) => {'id': s.id, 'name': s.name}).toList(),
        shuffleQuestions: _shuffleQuestions,
      );

      if (!mounted) return;
      if (result['success'] != true) {
        _toast(result['error']?.toString() ?? 'فشل نشر الكويز', error: true);
        return;
      }

      final draft = _buildDraft(published: true, examId: examId).copyWith(
        publishedUrl: result['url']?.toString(),
      );
      await CloudflareQuizService().saveDraft(draft);
      HapticFeedback.heavyImpact();

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => QuizDetailsScreen(quiz: draft, groupStudents: students),
        ),
      );
    } catch (e) {
      _toast('حدث خطأ غير متوقع: $e', error: true);
    } finally {
      if (mounted) setState(() => _isPublishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final groups = context.watch<GroupsProvider>().groups;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          widget.existingDraft != null ? 'تعديل الكويز' : 'كويز جديد',
          style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.save_outlined),
            tooltip: 'حفظ كمسودة',
            onPressed: _isPublishing ? null : _saveDraft,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          _buildSettingsCard(isDark, primary, groups),
          const SizedBox(height: 16),
          _buildQuestionsHeader(isDark),
          const SizedBox(height: 10),
          for (var i = 0; i < _questions.length; i++) ...[
            _buildQuestionCard(i, isDark, primary),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _addQuestion,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(
                    'سؤال جديد',
                    style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    side: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isExtractingPdf ? null : _importFromPdf,
                  icon: _isExtractingPdf
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: Text(
                    'من PDF',
                    style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    side: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      bottomSheet: _buildPublishBar(isDark, primary),
    );
  }

  Widget _buildSettingsCard(
    bool isDark,
    Color primary,
    List<GroupModel> groups,
  ) {
    final fieldColor = isDark ? const Color(0xFF133224) : Colors.white;
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(
        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
      ),
    );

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('المجموعة', isDark),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: fieldColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: groups.any((g) => g.id == _selectedGroupId)
                    ? _selectedGroupId
                    : null,
                isExpanded: true,
                hint: Text(
                  groups.isEmpty ? 'لا توجد مجموعات' : 'اختر المجموعة',
                  style: GoogleFonts.alexandria(
                    fontSize: 13,
                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                  ),
                ),
                dropdownColor: isDark ? AppColors.darkCard : AppColors.lightCard,
                items: [
                  for (final g in groups)
                    DropdownMenuItem<String>(
                      value: g.id,
                      child: Text(
                        g.name,
                        style: GoogleFonts.alexandria(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
                onChanged: (val) => setState(() => _selectedGroupId = val),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _label('العنوان', isDark),
          const SizedBox(height: 6),
          TextFormField(
            controller: _titleController,
            style: GoogleFonts.alexandria(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
            decoration: InputDecoration(
              hintText: 'مثال: مراجعة الوحدة الأولى',
              hintStyle: GoogleFonts.alexandria(fontSize: 12),
              filled: true,
              fillColor: fieldColor,
              border: inputBorder,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
            ),
          ),
          const SizedBox(height: 12),
          _label('المدة', isDark),
          const SizedBox(height: 6),
          Row(
            children: [
              SizedBox(
                width: 92,
                child: TextFormField(
                  controller: _durationController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  style: GoogleFonts.alexandria(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    suffixText: 'د',
                    filled: true,
                    fillColor: fieldColor,
                    border: inputBorder,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              for (final mins in [10, 15, 20, 30]) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _durationController.text = mins.toString();
                      setState(() {});
                    },
                    child: Container(
                      margin: const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder,
                        ),
                      ),
                      child: Text(
                        ArabicNumbers.convert(mins),
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AppColors.darkText
                              : AppColors.lightInk,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _shuffleQuestions,
            activeTrackColor: primary,
            title: Text(
              'خلط الأسئلة والخيارات',
              style: GoogleFonts.alexandria(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.darkText : AppColors.lightInk,
              ),
            ),
            subtitle: Text(
              'ترتيب مختلف لكل طالب',
              style: GoogleFonts.alexandria(
                fontSize: 11,
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
              ),
            ),
            onChanged: (val) => setState(() => _shuffleQuestions = val),
          ),
        ],
      ),
    );
  }

  Widget _label(String text, bool isDark) => Text(
        text,
        style: GoogleFonts.alexandria(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
        ),
      );

  Widget _buildQuestionsHeader(bool isDark) {
    return Row(
      children: [
        Text(
          'الأسئلة (${ArabicNumbers.convert(_questions.length)})',
          style: GoogleFonts.changa(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkText : AppColors.lightInk,
          ),
        ),
        const Spacer(),
        Text(
          'الإجمالي ${ArabicNumbers.convert(_totalMarks)} درجة',
          style: GoogleFonts.alexandria(
            fontSize: 12,
            color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildQuestionCard(int index, bool isDark, Color primary) {
    final q = _questions[index];
    final fieldColor = isDark ? const Color(0xFF133224) : Colors.white;

    return Container(
      key: ValueKey('question_card_${q.id}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  ArabicNumbers.convert(index + 1),
                  style: GoogleFonts.alexandria(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: primary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'السؤال ${ArabicNumbers.convert(index + 1)}',
                  style: GoogleFonts.alexandria(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark ? AppColors.darkText : AppColors.lightInk,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: isDark ? AppColors.darkRed : AppColors.red,
                ),
                onPressed: () => _removeQuestion(index),
              ),
            ],
          ),
          TextFormField(
            key: ValueKey('q_text_${q.id}'),
            initialValue: q.text,
            maxLines: 2,
            style: GoogleFonts.alexandria(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'نص السؤال',
              hintStyle: GoogleFonts.alexandria(fontSize: 12.5),
              filled: true,
              fillColor: fieldColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              contentPadding: const EdgeInsets.all(11),
            ),
            onChanged: (val) => q.text = val,
          ),
          const SizedBox(height: 8),
          Text(
            'اختر الإجابة الصحيحة بالحرف',
            style: GoogleFonts.alexandria(
              fontSize: 11,
              color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
            ),
          ),
          const SizedBox(height: 6),
          for (var opt = 0; opt < 4; opt++) ...[
            _buildOptionRow(q, opt, isDark, primary, fieldColor),
            if (opt < 3) const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _buildOptionRow(
    QuizQuestion q,
    int optIndex,
    bool isDark,
    Color primary,
    Color fieldColor,
  ) {
    while (q.options.length <= optIndex) {
      q.options.add('');
    }
    final correct = q.correctOption == optIndex;
    final letter = ['أ', 'ب', 'ج', 'د'][optIndex];

    return Row(
      children: [
        GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => q.correctOption = optIndex);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: correct
                  ? primary
                  : (isDark ? const Color(0xFF1B2721) : AppColors.lightBg),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              letter,
              style: GoogleFonts.alexandria(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: correct
                    ? Colors.white
                    : (isDark ? AppColors.darkText : AppColors.lightInk),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextFormField(
            key: ValueKey('q_opt_${q.id}_$optIndex'),
            initialValue: q.options[optIndex],
            style: GoogleFonts.alexandria(
              fontSize: 12.5,
              fontWeight: correct ? FontWeight.w600 : FontWeight.normal,
            ),
            decoration: InputDecoration(
              hintText: 'الاختيار $letter',
              hintStyle: GoogleFonts.alexandria(fontSize: 12),
              filled: true,
              fillColor: fieldColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: BorderSide(
                  color: correct
                      ? primary
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 9,
              ),
            ),
            onChanged: (val) => q.options[optIndex] = val,
          ),
        ),
      ],
    );
  }

  Widget _buildPublishBar(bool isDark, Color primary) {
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
            onPressed: _isPublishing ? null : _publish,
            icon: _isPublishing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.cloud_upload_outlined, size: 19),
            label: Text(
              _isPublishing ? 'جاري النشر...' : 'نشر الكويز',
              style: GoogleFonts.changa(
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PdfLoadingDialog extends StatelessWidget {
  const _PdfLoadingDialog();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        content: Row(
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                'جاري استخراج الأسئلة من الملف...',
                style: GoogleFonts.alexandria(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.darkText : AppColors.lightInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
