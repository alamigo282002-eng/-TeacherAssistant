import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/widgets/app_toast.dart';
import '../settings/settings_provider.dart';
import 'models/pdf_exam_models.dart';
import 'pdf_exam_editor_screen.dart';
import 'pdf_exam_ui.dart';
import 'pdf_exams_provider.dart';
import 'services/answers_service.dart';
import 'services/exam_builder.dart';
import 'services/gemini_pdf_client.dart';
import 'services/pdf_extraction_cache.dart';
import 'services/pdf_extraction_service.dart';
import 'services/pdf_source.dart';

enum _Stage { form, reading, selecting, solving }

/// معالج تجهيز امتحان من PDF بنموذج إدخال مبسط ومركّز.
class PdfExamWizardScreen extends StatefulWidget {
  const PdfExamWizardScreen({super.key});

  @override
  State<PdfExamWizardScreen> createState() => _PdfExamWizardScreenState();
}

class _PdfExamWizardScreenState extends State<PdfExamWizardScreen> {
  final _formKey = GlobalKey<FormState>();

  // الحقول المطلوبة فقط:
  final _titleCtrl = TextEditingController();
  final _durationCtrl = TextEditingController();
  final _customSubjectCtrl = TextEditingController();
  final _customGradeCtrl = TextEditingController();

  static const List<String> _commonSubjects = [
    'اللغة العربية',
    'اللغة الإنجليزية',
    'الرياضيات',
    'العلوم',
    'الدراسات الاجتماعية',
    'الفيزياء',
    'الكيمياء',
    'الأحياء',
    'التاريخ',
    'الجغرافيا',
    'الفلسفة والمنطق',
    'علم النفس والاجتماع',
    'التربية الدينية',
    'الحاسب الآلي',
    'أخرى',
  ];

  static const List<String> _commonGrades = [
    'الصف الأول الابتدائي',
    'الصف الثاني الابتدائي',
    'الصف الثالث الابتدائي',
    'الصف الرابع الابتدائي',
    'الصف الخامس الابتدائي',
    'الصف السادس الابتدائي',
    'الصف الأول الإعدادي',
    'الصف الثاني الإعدادي',
    'الصف الثالث الإعدادي',
    'الصف الأول الثانوي',
    'الصف الثاني الثانوي',
    'الصف الثالث الثانوي',
    'أخرى',
  ];

  String _selectedSubject = 'اللغة العربية';
  String _selectedGrade = 'الصف الأول الثانوي';

  DifficultyMode _difficulty = DifficultyMode.none;
  bool _wantAnswers = false;

  Uint8List? _pdfBytes;
  String? _pdfName;
  Uint8List? _explBytes;
  String? _explName;

  _Stage _stage = _Stage.form;
  PdfSource? _source;
  Future<PdfSource>? _sourceFuture;
  PdfExtractionService? _service;
  String? _serviceApiKey;
  CancelToken? _cancel;
  ExtractionProgress? _progress;
  PdfExamException? _error;
  bool _errorInSolving = false;

  List<ExamSection> _sections = [];
  List<String> _notes = [];
  List<SectionPlan> _plans = [];

  PdfExam? _pendingExam;
  int _solveDone = 0;
  int _solveTotal = 0;
  bool _isClassifyingDifficulty = false;

  @override
  void initState() {
    super.initState();
    _loadLastChoices();
  }

  @override
  void dispose() {
    _cancel?.cancel();
    _source?.dispose();
    _titleCtrl.dispose();
    _durationCtrl.dispose();
    _customSubjectCtrl.dispose();
    _customGradeCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // حفظ واسترجاع آخر اختيار
  // ---------------------------------------------------------------------------

  Future<void> _loadLastChoices() async {
    final s = context.read<SettingsProvider>();
    if (s.mySubjects.isNotEmpty &&
        _commonSubjects.contains(s.mySubjects.first)) {
      _selectedSubject = s.mySubjects.first;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final lastSub = prefs.getString('pref_pdf_exam_last_subject');
      final customSub = prefs.getString('pref_pdf_exam_custom_subject');
      final lastGrd = prefs.getString('pref_pdf_exam_last_grade');
      final customGrd = prefs.getString('pref_pdf_exam_custom_grade');

      if (!mounted) return;
      setState(() {
        if (lastSub != null && lastSub.isNotEmpty) {
          if (_commonSubjects.contains(lastSub) || lastSub == 'أخرى') {
            _selectedSubject = lastSub;
            if (customSub != null) _customSubjectCtrl.text = customSub;
          } else {
            _selectedSubject = 'أخرى';
            _customSubjectCtrl.text = lastSub;
          }
        }
        if (lastGrd != null && lastGrd.isNotEmpty) {
          if (_commonGrades.contains(lastGrd) || lastGrd == 'أخرى') {
            _selectedGrade = lastGrd;
            if (customGrd != null) _customGradeCtrl.text = customGrd;
          } else {
            _selectedGrade = 'أخرى';
            _customGradeCtrl.text = lastGrd;
          }
        }
      });
    } catch (_) {}
  }

  Future<void> _saveLastChoices() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('pref_pdf_exam_last_subject', _selectedSubject);
      if (_selectedSubject == 'أخرى') {
        await prefs.setString(
          'pref_pdf_exam_custom_subject',
          _customSubjectCtrl.text.trim(),
        );
      }
      await prefs.setString('pref_pdf_exam_last_grade', _selectedGrade);
      if (_selectedGrade == 'أخرى') {
        await prefs.setString(
          'pref_pdf_exam_custom_grade',
          _customGradeCtrl.text.trim(),
        );
      }
    } catch (_) {}
  }

  String _resolvedSubject() {
    if (_selectedSubject == 'أخرى') {
      final c = _customSubjectCtrl.text.trim();
      return c.isNotEmpty ? c : 'عام';
    }
    return _selectedSubject;
  }

  String _resolvedGrade() {
    if (_selectedGrade == 'أخرى') {
      final c = _customGradeCtrl.text.trim();
      return c;
    }
    return _selectedGrade;
  }

  // ---------------------------------------------------------------------------
  // فحص ترويسة الـ PDF واكتشاف المادة والصف تلقائياً (Header Hint)
  // ---------------------------------------------------------------------------

  void _detectHeaderHint(String firstPageText) {
    if (firstPageText.trim().isEmpty) return;

    String? foundSub;
    String? foundGrd;

    // 1. فحص المادة
    for (final s in _commonSubjects) {
      if (s == 'أخرى') continue;
      final keyword = s.replaceAll('اللغة ', '').trim();
      if (firstPageText.contains(s) ||
          (keyword.length >= 4 && firstPageText.contains(keyword))) {
        foundSub = s;
        break;
      }
    }

    // 2. فحص الصف
    for (final g in _commonGrades) {
      if (g == 'أخرى') continue;
      if (firstPageText.contains(g)) {
        foundGrd = g;
        break;
      }
    }

    if (foundSub != null || foundGrd != null) {
      setState(() {
        if (foundSub != null) {
          _selectedSubject = foundSub;
          _customSubjectCtrl.clear();
        }
        if (foundGrd != null) {
          _selectedGrade = foundGrd;
          _customGradeCtrl.clear();
        }
      });
      if (mounted) {
        AppToast.showSuccess(
          context,
          'تم التعرف تلقائياً على المادة والصف من ترويسة الملف',
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // اختيار الملفات
  // ---------------------------------------------------------------------------

  Future<Uint8List?> _pickPdf(String errorMsg) async {
    try {
      final r = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: true,
      );
      if (r == null || r.files.isEmpty) return null;
      final f = r.files.single;
      Uint8List? bytes = f.bytes;
      if (bytes == null && f.path != null)
        bytes = await File(f.path!).readAsBytes();
      if (bytes == null) throw Exception('empty');
      _lastPickedName = f.name;
      return bytes;
    } catch (_) {
      if (mounted) AppToast.showError(context, errorMsg);
      return null;
    }
  }

  String? _lastPickedName;

  Future<void> _pickMainPdf() async {
    HapticFeedback.lightImpact();
    final b = await _pickPdf('تعذر فتح الملف المختار');
    if (b == null) return;
    final oldSource = _source;
    _source = null;
    await oldSource?.dispose();
    _service = null;
    _serviceApiKey = null;
    setState(() {
      _pdfBytes = b;
      _pdfName = _lastPickedName;
    });

    final future = PdfSource.open(b);
    _sourceFuture = future;
    // فحص النص لاكتشاف المادة والصف تلقائياً مسبقاً والتحقق من حجم الصفحات
    try {
      final src = await future;
      if (_sourceFuture != future) {
        await src.dispose();
        return;
      }
      _source = src;
      if (src.pages.length > 35 && mounted) {
        AppToast.showWarning(
          context,
          'الملف يحتوي على ${src.pages.length} صفحة. يُفضل اختيار ملفات لا تتجاوز 35 صفحة لسرعة المعالجة واستقرار الذاكرة.',
        );
      }
      if (src.pages.isNotEmpty) {
        _detectHeaderHint(src.pages.first.text);
      }
    } catch (_) {}
  }

  Future<void> _pickExplanation() async {
    HapticFeedback.lightImpact();
    final b = await _pickPdf('تعذر فتح ملف الشرح');
    if (b == null) return;
    setState(() {
      _explBytes = b;
      _explName = _lastPickedName;
    });
  }

  // ---------------------------------------------------------------------------
  // الاستخراج
  // ---------------------------------------------------------------------------

  PdfExamException _wrap(Object e) => e is PdfExamException
      ? e
      : PdfExamException(
          PdfExamErrorKind.other,
          'حدث خطأ غير متوقع. أعد المحاولة.',
        );

  bool _needsClassification(List<ExamSection> sections) {
    for (final s in sections) {
      for (final q in s.questions) {
        if (!q.isDifficultyClassified) return true;
      }
    }
    return false;
  }

  Future<void> _classifyExistingSections({
    required String key,
    String? hash,
  }) async {
    final toClassify = <({String id, String text})>[];
    for (final s in _sections) {
      for (final q in s.questions) {
        if (!q.isDifficultyClassified) {
          final txt = q.isPassage && q.text.trim().isEmpty ? q.passage : q.text;
          toClassify.add((id: q.id, text: txt));
        }
      }
    }
    if (toClassify.isEmpty) return;

    setState(() => _isClassifyingDifficulty = true);
    final client = GeminiPdfClient(apiKey: key);
    final cancel = CancelToken();
    _cancel = cancel;

    try {
      final classification = await client.classifyDifficulty(
        questions: toClassify,
        cancel: cancel,
      );
      if (!mounted) return;

      for (final s in _sections) {
        for (final q in s.questions) {
          if (classification.containsKey(q.id)) {
            q.difficulty = Difficulty.normalize(classification[q.id]);
            q.isDifficultyClassified = true;
          }
        }
      }

      if (hash != null) {
        await PdfExtractionCache.put(hash, ExtractionResult(_sections, _notes));
      }
      if (mounted) {
        AppToast.showSuccess(context, 'تم تصنيف صعوبة الأسئلة');
      }
    } catch (e) {
      if (mounted) {
        if (e is PdfExamException &&
            (e.kind == PdfExamErrorKind.apiKey ||
                e.kind == PdfExamErrorKind.modelUnavailable ||
                e.kind == PdfExamErrorKind.noInternet)) {
          AppToast.showError(context, e.message);
        } else {
          AppToast.showWarning(
            context,
            'تعذر تصنيف بعض مستويات الصعوبة. تم المتابعة بالمستوى الافتراضي.',
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isClassifyingDifficulty = false);
      }
    }
  }

  Future<void> _onDifficultyChangedInSelecting(DifficultyMode m) async {
    setState(() => _difficulty = m);
    if (m == DifficultyMode.none) return;

    if (_needsClassification(_sections)) {
      final key = context.read<SettingsProvider>().geminiApiKey;
      final hash = _pdfBytes != null
          ? PdfExtractionCache.computeHash(_pdfBytes!)
          : null;
      await _classifyExistingSections(key: key, hash: hash);
    }
  }

  Future<void> _startExtraction() async {
    if (_pdfBytes == null) {
      AppToast.showWarning(context, 'ارفع ملف الـ PDF أولًا');
      return;
    }
    if (_stage == _Stage.form && !(_formKey.currentState?.validate() ?? false))
      return;
    FocusScope.of(context).unfocus();

    final key = context.read<SettingsProvider>().geminiApiKey;
    await _saveLastChoices();
    if (!mounted) return;

    // ضمان اكتمال فتح الـ PDF أولاً
    if (_source == null && _sourceFuture != null) {
      try {
        _source = await _sourceFuture;
      } catch (_) {}
    }
    if (_source == null && _pdfBytes != null) {
      try {
        _source = await PdfSource.open(_pdfBytes!);
      } catch (e) {
        if (mounted)
          AppToast.showError(
            context,
            'تعذر قراءة ملف الـ PDF. تأكد من سلامة الملف.',
          );
        return;
      }
    }

    // 1. حساب بصمة الملف وفحص الذاكرة المؤقتة لتوفير التوكن والوقت
    final hash = PdfExtractionCache.computeHash(_pdfBytes!);
    final cached = await PdfExtractionCache.get(hash);

    if (cached != null && cached.sections.isNotEmpty) {
      if (_source != null && _source!.pages.isNotEmpty) {
        _detectHeaderHint(_source!.pages.first.text);
      }
      setState(() {
        _sections = cached.sections;
        _notes = cached.notes;
        _plans = cached.sections.map((s) => SectionPlan(s)).toList();
        _stage = _Stage.selecting;
      });
      if (_difficulty != DifficultyMode.none &&
          _needsClassification(_sections)) {
        await _classifyExistingSections(key: key, hash: hash);
      }
      return;
    }

    final client = GeminiPdfClient(apiKey: key);
    final withDiff = _difficulty != DifficultyMode.none;

    if (_service != null) {
      if (_serviceApiKey != key) {
        _service!.updateClient(client);
        _serviceApiKey = key;
      }
      if (_service!.includeDifficulty != withDiff &&
          !_service!.hasCompletedBatches) {
        _service = PdfExtractionService(
          client: client,
          source: _source!,
          includeDifficulty: withDiff,
        );
      }
    } else {
      _service = PdfExtractionService(
        client: client,
        source: _source!,
        includeDifficulty: withDiff,
      );
      _serviceApiKey = key;
    }

    setState(() {
      _stage = _Stage.reading;
      _error = null;
      _progress = null;
    });
    final cancel = CancelToken();
    _cancel = cancel;

    try {
      if (_source != null && _source!.pages.isNotEmpty) {
        _detectHeaderHint(_source!.pages.first.text);
      }
      if (!mounted) return;
      final result = await _service!.run(
        cancel: cancel,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;

      // حفظ النتيجة محلياً ببصمة الملف
      await PdfExtractionCache.put(hash, result);

      setState(() {
        _sections = result.sections;
        _notes = result.notes;
        _plans = result.sections.map((s) => SectionPlan(s)).toList();
        _stage = _Stage.selecting;
      });
    } catch (e) {
      if (!mounted) return;
      final ex = _wrap(e);
      if (ex.kind == PdfExamErrorKind.cancelled) {
        setState(() => _stage = _Stage.form);
        return;
      }
      if (ex.kind == PdfExamErrorKind.unreadable) {
        _service = null;
      }
      setState(() {
        _error = ex;
        _errorInSolving = false;
      });
    }
  }

  // ---------------------------------------------------------------------------
  // بناء الامتحان النهائي
  // ---------------------------------------------------------------------------

  ExamHeader _header() => ExamHeader(
    orgTitle: '',
    subject: _resolvedSubject(),
    grade: _resolvedGrade(),
    teacherName: context.read<SettingsProvider>().teacherName,
    date: '',
    durationMinutes: int.tryParse(_durationCtrl.text.trim()),
    requestedTotalMarks: null,
    examTitle: _titleCtrl.text.trim(),
    footer: '',
  );

  Future<void> _buildExam() async {
    final anySelected = _plans.any((p) => p.included && p.count > 0);
    if (!anySelected) {
      AppToast.showWarning(
        context,
        'اختر قسمًا واحدًا على الأقل بعدد أسئلة أكبر من صفر',
      );
      return;
    }
    if (_difficulty != DifficultyMode.none && _needsClassification(_sections)) {
      final key = context.read<SettingsProvider>().geminiApiKey;
      final hash = _pdfBytes != null
          ? PdfExtractionCache.computeHash(_pdfBytes!)
          : null;
      await _classifyExistingSections(key: key, hash: hash);
      if (!mounted) return;
    }
    final built = ExamBuilder.build(
      id: const Uuid().v4(),
      plans: _plans,
      header: _header(),
      mode: _difficulty,
      hasAnswerSheet: _wantAnswers,
    );
    final exam = built.exam;
    if (exam.questionCount == 0) {
      AppToast.showWarning(
        context,
        'لا توجد أسئلة مطابقة للاختيار (راجع مستوى الصعوبة)',
      );
      return;
    }
    _pendingExam = exam;
    if (_wantAnswers) {
      AnswersService.applyPdfAnswers(exam);
      if (AnswersService.pending(exam).isNotEmpty) {
        await _runSolve();
        return;
      }
    }
    await _finish();
  }

  Future<void> _runSolve() async {
    final exam = _pendingExam!;
    setState(() {
      _stage = _Stage.solving;
      _error = null;
      _errorInSolving = false;
      _solveDone = 0;
      _solveTotal = AnswersService.pending(exam).length;
    });
    final cancel = CancelToken();
    _cancel = cancel;
    try {
      await AnswersService.solve(
        client: GeminiPdfClient(
          apiKey: context.read<SettingsProvider>().geminiApiKey,
        ),
        exam: exam,
        subject: exam.header.subject,
        grade: exam.header.grade,
        explanationPdf: _explBytes,
        includeExplanation: context
            .read<SettingsProvider>()
            .pdfExamIncludeExplanation,
        cancel: cancel,
        onProgress: (d, t) {
          if (mounted) {
            setState(() {
              _solveDone = d;
              _solveTotal = t;
            });
          }
        },
      );
      if (!mounted) return;
      await _finish();
    } catch (e) {
      if (!mounted) return;
      final ex = _wrap(e);
      if (ex.kind == PdfExamErrorKind.cancelled) {
        setState(() => _stage = _Stage.selecting);
        return;
      }
      setState(() {
        _error = ex;
        _errorInSolving = true;
      });
    }
  }

  Future<void> _finish() async {
    final exam = _pendingExam!;
    final nav = Navigator.of(context);
    await context.read<PdfExamsProvider>().save(exam);
    if (!mounted) return;
    nav.pushReplacement(
      MaterialPageRoute(builder: (_) => PdfExamEditorScreen(exam: exam)),
    );
  }

  // ---------------------------------------------------------------------------
  // التنقل
  // ---------------------------------------------------------------------------

  void _handleBack() {
    switch (_stage) {
      case _Stage.reading:
      case _Stage.solving:
        _cancel?.cancel();
        setState(() {
          _error = null;
          _stage = _stage == _Stage.reading ? _Stage.form : _Stage.selecting;
        });
        break;
      case _Stage.selecting:
        setState(() => _stage = _Stage.form);
        break;
      case _Stage.form:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final px = PX(context);
    return PopScope(
      canPop: _stage == _Stage.form,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: px.bg,
        appBar: px.appBar('تجهيز امتحان من PDF'),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: switch (_stage) {
            _Stage.form => _buildForm(px),
            _Stage.reading => _buildReading(px),
            _Stage.selecting => _buildSelecting(px),
            _Stage.solving => _buildSolving(px),
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // الواجهات
  // ---------------------------------------------------------------------------

  Widget _tf(
    PX px,
    TextEditingController c,
    String label, {
    String? hint,
    bool required = false,
    TextInputType? type,
    Widget? suffix,
    List<TextInputFormatter>? fmt,
  }) {
    return TextFormField(
      controller: c,
      keyboardType: type,
      inputFormatters: fmt,
      style: px.body(),
      decoration: px.field(label, hint: hint, suffix: suffix),
      validator: required
          ? (v) => (v == null || v.trim().isEmpty) ? 'مطلوب' : null
          : null,
    );
  }

  Widget _filePickerTile(
    PX px, {
    required String title,
    required String? name,
    required VoidCallback onPick,
    VoidCallback? onClear,
    required IconData icon,
  }) {
    return InkWell(
      onTap: onPick,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: px.cardDecoration(
          color: name == null ? px.card : px.primary.withValues(alpha: 0.12),
          borderColor: name == null ? px.border : px.primary,
        ),
        child: Row(
          children: [
            Icon(
              name == null ? icon : Icons.check_circle_rounded,
              color: px.primary,
              size: 28,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: px.body(weight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(
                    name ?? 'اضغط لاختيار ملف PDF',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: px.body(size: 12, color: px.muted),
                  ),
                ],
              ),
            ),
            if (name != null && onClear != null)
              IconButton(
                onPressed: onClear,
                icon: Icon(Icons.close_rounded, color: px.muted),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(PX px) {
    return Form(
      key: _formKey,
      child: ListView(
        key: const ValueKey('stage_form'),
        padding: const EdgeInsets.all(16),
        children: [
          _filePickerTile(
            px,
            title: 'ملف الامتحان / بنك الأسئلة (PDF)',
            name: _pdfName,
            icon: Icons.upload_file_rounded,
            onPick: _pickMainPdf,
          ),
          px.sectionLabel('بيانات الامتحان', icon: Icons.assignment_rounded),

          // 1. عنوان الامتحان (مطلوب)
          _tf(
            px,
            _titleCtrl,
            'عنوان الامتحان',
            hint: 'مثل: تجريبي',
            required: true,
          ),
          const SizedBox(height: 12),

          // 2. المادة (قائمة منسدلة + أخرى)
          DropdownButtonFormField<String>(
            key: ValueKey('subject_$_selectedSubject'),
            initialValue: _selectedSubject,
            decoration: px.field('المادة'),
            dropdownColor: px.card,
            items: _commonSubjects
                .map(
                  (s) => DropdownMenuItem(
                    value: s,
                    child: Text(s, style: px.body()),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() => _selectedSubject = v);
                _saveLastChoices();
              }
            },
          ),
          if (_selectedSubject == 'أخرى') ...[
            const SizedBox(height: 8),
            _tf(px, _customSubjectCtrl, 'اكتب اسم المادة', required: true),
          ],
          const SizedBox(height: 12),

          // 3. الصف (قائمة منسدلة + أخرى)
          DropdownButtonFormField<String>(
            key: ValueKey('grade_$_selectedGrade'),
            initialValue: _selectedGrade,
            decoration: px.field('الصف'),
            dropdownColor: px.card,
            items: _commonGrades
                .map(
                  (g) => DropdownMenuItem(
                    value: g,
                    child: Text(g, style: px.body()),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() => _selectedGrade = v);
                _saveLastChoices();
              }
            },
          ),
          if (_selectedGrade == 'أخرى') ...[
            const SizedBox(height: 8),
            _tf(px, _customGradeCtrl, 'اكتب اسم الصف', required: true),
          ],
          const SizedBox(height: 12),

          // 4. الزمن بالدقائق (اختياري)
          _tf(
            px,
            _durationCtrl,
            'الزمن بالدقائق (اختياري)',
            hint: 'اتركه فارغاً إن لم ترغب بظهوره',
            type: TextInputType.number,
            fmt: [FilteringTextInputFormatter.digitsOnly],
          ),

          // باقي الشاشة كما هي
          px.sectionLabel('مستوى الصعوبة', icon: Icons.speed_rounded),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: DifficultyMode.values.map((m) {
              final sel = m == _difficulty;
              return ChoiceChip(
                label: Text(
                  m == DifficultyMode.graded ? 'متدرج (30/50/20)' : m.label,
                  style: px.body(
                    size: 13,
                    weight: FontWeight.bold,
                    color: sel ? Colors.white : px.text,
                  ),
                ),
                selected: sel,
                selectedColor: px.primary,
                backgroundColor: px.card,
                showCheckmark: false,
                onSelected: (_) => setState(() => _difficulty = m),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Text(
            'تصنيف الصعوبة اجتهاد من الذكاء الاصطناعي، ويُنصح بمراجعته.',
            style: px.body(size: 12, color: px.muted),
          ),
          px.sectionLabel('ورقة الإجابة', icon: Icons.fact_check_rounded),
          Container(
            decoration: px.cardDecoration(),
            child: SwitchListTile(
              value: _wantAnswers,
              activeThumbColor: px.primary,
              onChanged: (v) => setState(() => _wantAnswers = v),
              title: Text(
                'تجهيز ورقة إجابة',
                style: px.body(weight: FontWeight.bold),
              ),
              subtitle: Text(
                'الإجابات الموجودة في الـ PDF تُنقل كما هي، والباقي يُحل بالذكاء الاصطناعي',
                style: px.body(size: 12, color: px.muted),
              ),
            ),
          ),
          if (_wantAnswers) ...[
            const SizedBox(height: 10),
            _filePickerTile(
              px,
              title: 'ملف شرح (اختياري)',
              name: _explName,
              icon: Icons.menu_book_rounded,
              onPick: _pickExplanation,
              onClear: () => setState(() {
                _explBytes = null;
                _explName = null;
              }),
            ),
          ],
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              key: const ValueKey('pdf_exam_start_btn'),
              onPressed: _startExtraction,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: Text(
                'قراءة الملف واستخراج الأسئلة',
                style: px.body(
                  size: 15,
                  weight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: px.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildReading(PX px) {
    final p = _progress;
    return Padding(
      key: const ValueKey('stage_reading'),
      padding: const EdgeInsets.all(20),
      child: Center(
        child: SingleChildScrollView(
          child: _error != null
              ? PxErrorCard(
                  message: _error!.message,
                  onRetry: _startExtraction,
                  onSecondary: () => setState(() {
                    _error = null;
                    _stage = _Stage.form;
                  }),
                )
              : Container(
                  padding: const EdgeInsets.all(22),
                  decoration: px.cardDecoration(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.document_scanner_rounded,
                        size: 46,
                        color: px.primary,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        p == null
                            ? 'جاري تجهيز الملف…'
                            : 'قرأت ${p.pagesRead} من ${p.totalPages} صفحات',
                        style: px.title(size: 16),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: (p == null || p.totalPages == 0)
                              ? null
                              : p.pagesRead / p.totalPages,
                          minHeight: 10,
                          color: px.primary,
                          backgroundColor: px.border,
                        ),
                      ),
                      const SizedBox(height: 18),
                      OutlinedButton(
                        onPressed: _handleBack,
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'إلغاء والعودة للنموذج',
                          style: px.body(weight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildSolving(PX px) {
    return Padding(
      key: const ValueKey('stage_solving'),
      padding: const EdgeInsets.all(20),
      child: Center(
        child: SingleChildScrollView(
          child: (_error != null && _errorInSolving)
              ? PxErrorCard(
                  message: _error!.message,
                  onRetry: _runSolve,
                  secondaryLabel: 'المتابعة بدون الإجابات المتبقية',
                  onSecondary: _finish,
                )
              : Container(
                  padding: const EdgeInsets.all(22),
                  decoration: px.cardDecoration(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.psychology_alt_rounded,
                        size: 46,
                        color: px.primary,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'جاري حل الأسئلة ($_solveDone من $_solveTotal)',
                        style: px.title(size: 16),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: _solveTotal == 0
                              ? null
                              : _solveDone / _solveTotal,
                          minHeight: 10,
                          color: px.primary,
                          backgroundColor: px.border,
                        ),
                      ),
                      const SizedBox(height: 18),
                      OutlinedButton(
                        onPressed: _handleBack,
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'إلغاء',
                          style: px.body(weight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildSelecting(PX px) {
    final found = _sections
        .map((s) => '${s.title} (${s.questions.length})')
        .join('، ');
    return ListView(
      key: const ValueKey('stage_selecting'),
      padding: const EdgeInsets.all(16),
      children: [
        // بطاقة ملخص المادة والصف مع إمكانية التعديل السريع
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: px.cardDecoration(),
          child: Row(
            children: [
              Icon(Icons.school_rounded, color: px.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${_resolvedSubject()} · ${_resolvedGrade().isEmpty ? "عام" : _resolvedGrade()}',
                  style: px.body(weight: FontWeight.bold),
                ),
              ),
              TextButton.icon(
                onPressed: () => _editSubjectGradeModal(px),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: Text(
                  'تعديل',
                  style: px.body(
                    size: 12,
                    color: px.primary,
                    weight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: px.cardDecoration(
            color: px.primary.withValues(alpha: 0.10),
            borderColor: px.primary.withValues(alpha: 0.5),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.search_rounded, color: px.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'لقيت: $found',
                  style: px.body(weight: FontWeight.bold, height: 1.6),
                ),
              ),
            ],
          ),
        ),
        if (_notes.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: px.cardDecoration(
              color: px.orange.withValues(alpha: 0.10),
              borderColor: px.orange.withValues(alpha: 0.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      color: px.orange,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'ملاحظات من القراءة',
                      style: px.body(weight: FontWeight.bold, color: px.orange),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (final n in _notes.take(8))
                  Text('• $n', style: px.body(size: 12.5, height: 1.5)),
              ],
            ),
          ),
        ],
        px.sectionLabel('مستوى الصعوبة', icon: Icons.speed_rounded),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: DifficultyMode.values.map((m) {
            final sel = m == _difficulty;
            return ChoiceChip(
              label: Text(
                m == DifficultyMode.graded ? 'متدرج (30/50/20)' : m.label,
                style: px.body(
                  size: 13,
                  weight: FontWeight.bold,
                  color: sel ? Colors.white : px.text,
                ),
              ),
              selected: sel,
              selectedColor: px.primary,
              backgroundColor: px.card,
              showCheckmark: false,
              onSelected: _isClassifyingDifficulty
                  ? null
                  : (_) => _onDifficultyChangedInSelecting(m),
            );
          }).toList(),
        ),
        if (_isClassifyingDifficulty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: px.primary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'جاري تصنيف صعوبة الأسئلة بالذكاء الاصطناعي…',
                style: px.body(size: 12, color: px.primary),
              ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        px.sectionLabel('حدد عدد الأسئلة من كل قسم', icon: Icons.tune_rounded),
        for (final plan in _plans) _planCard(px, plan),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            key: const ValueKey('pdf_exam_build_btn'),
            onPressed: _isClassifyingDifficulty ? null : _buildExam,
            icon: const Icon(Icons.assignment_turned_in_rounded),
            label: Text(
              'تجهيز الامتحان',
              style: px.body(
                size: 15,
                weight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: px.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  void _editSubjectGradeModal(PX px) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: px.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String modalSub = _selectedSubject;
        String modalGrd = _selectedGrade;
        final subCtrl = TextEditingController(text: _customSubjectCtrl.text);
        final grdCtrl = TextEditingController(text: _customGradeCtrl.text);

        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(modalCtx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('تعديل المادة والصف', style: px.title(size: 16)),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: ValueKey('modal_sub_$modalSub'),
                    initialValue: modalSub,
                    decoration: px.field('المادة'),
                    dropdownColor: px.card,
                    items: _commonSubjects
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(s, style: px.body()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => modalSub = v);
                    },
                  ),
                  if (modalSub == 'أخرى') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: subCtrl,
                      style: px.body(),
                      decoration: px.field('اسم المادة'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('modal_grd_$modalGrd'),
                    initialValue: modalGrd,
                    decoration: px.field('الصف'),
                    dropdownColor: px.card,
                    items: _commonGrades
                        .map(
                          (g) => DropdownMenuItem(
                            value: g,
                            child: Text(g, style: px.body()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => modalGrd = v);
                    },
                  ),
                  if (modalGrd == 'أخرى') ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: grdCtrl,
                      style: px.body(),
                      decoration: px.field('اسم الصف'),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _selectedSubject = modalSub;
                        _selectedGrade = modalGrd;
                        if (modalSub == 'أخرى')
                          _customSubjectCtrl.text = subCtrl.text.trim();
                        if (modalGrd == 'أخرى')
                          _customGradeCtrl.text = grdCtrl.text.trim();
                      });
                      _saveLastChoices();
                      Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: px.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: Text(
                      'تحديث',
                      style: px.body(
                        weight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _planCard(PX px, SectionPlan plan) {
    final s = plan.source;
    final review = s.questions.where((q) => q.needsReview).length;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: px.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Checkbox(
                value: plan.included,
                activeColor: px.primary,
                onChanged: (v) => setState(() => plan.included = v ?? true),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.title,
                      style: px.body(weight: FontWeight.bold, size: 15),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        px.chip(formatLabel(s.format), px.blueText),
                        px.chip('المتاح ${s.questions.length}', px.primary),
                        if (review > 0)
                          px.chip(
                            '$review يحتاج مراجعة',
                            px.orange,
                            icon: Icons.warning_amber_rounded,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (plan.included) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Text('العدد المطلوب:', style: px.body(size: 13)),
                const Spacer(),
                IconButton(
                  onPressed: plan.count > 0
                      ? () => setState(() => plan.count--)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline_rounded),
                  color: px.primary,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: px.cardAlt,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${plan.count}',
                    style: px.body(size: 16, weight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  onPressed: plan.count < s.questions.length
                      ? () => setState(() => plan.count++)
                      : null,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                  color: px.primary,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
