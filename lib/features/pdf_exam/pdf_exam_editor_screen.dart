import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/pdf/generation/pdf_exporter.dart';
import '../../core/pdf/generation/pdf_theme.dart';
import '../../core/utils/app_logger.dart';
import '../../core/widgets/app_toast.dart';
import '../settings/settings_provider.dart';
import 'models/pdf_exam_models.dart';
import 'pdf_exam_question_editor.dart';
import 'pdf_exam_ui.dart';
import 'pdf_exams_provider.dart';
import 'services/answers_service.dart';
import 'services/exam_pdf_builder.dart';
import 'services/gemini_pdf_client.dart';

enum _ExportAction { view, share, print, save }

/// شاشة المعاينة والتعديل: كل تعديل يعيد الترقيم والدرجة الكلية فورًا ويُحفظ تلقائيًا.
class PdfExamEditorScreen extends StatefulWidget {
  final PdfExam exam;
  const PdfExamEditorScreen({super.key, required this.exam});

  @override
  State<PdfExamEditorScreen> createState() => _PdfExamEditorScreenState();
}

class _PdfExamEditorScreenState extends State<PdfExamEditorScreen> {
  late final PdfExam _exam = widget.exam;
  late final PdfExamsProvider _provider;
  bool _showAnswers = false;
  bool _busy = false;
  CancelToken? _cancel;

  final Map<String, TextEditingController> _sectionMarksCtrls = {};

  TextEditingController _getSecCtrl(ExamSection s) {
    return _sectionMarksCtrls.putIfAbsent(
      s.id,
      () => TextEditingController(text: fmtMarks(s.currentPerQuestionMarks)),
    );
  }

  @override
  void initState() {
    super.initState();
    _provider = context.read<PdfExamsProvider>();
    _showAnswers = _exam.hasAnswerSheet;
    for (final s in _exam.sections) {
      _sectionMarksCtrls[s.id] = TextEditingController(text: fmtMarks(s.currentPerQuestionMarks));
    }
  }

  @override
  void dispose() {
    _cancel?.cancel();
    for (final c in _sectionMarksCtrls.values) {
      c.dispose();
    }
    _provider.flush();
    super.dispose();
  }

  void _changed() {
    setState(() {});
    _provider.scheduleSave(_exam);
  }

  void _updateSectionMarks(ExamSection s, double val) {
    s.perQuestionMarks = val;
    for (final q in s.questions) {
      if (q.subQuestions.isNotEmpty) {
        for (final sq in q.subQuestions) {
          sq.marks = val;
        }
        q.marks = val * q.subQuestions.length;
      } else {
        q.marks = val;
      }
    }
    _changed();
  }

  Future<void> _editSingleQuestionMark(ExamQuestion q) async {
    final ctrl = TextEditingController(text: fmtMarks(q.marks));
    final res = await showDialog<double>(
      context: context,
      builder: (ctx) {
        final px = PX(ctx);
        return AlertDialog(
          backgroundColor: px.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('تعديل درجة السؤال', style: px.title(size: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('أدخل درجة هذا السؤال:', style: px.body(size: 13, color: px.muted)),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: px.body(size: 16, weight: FontWeight.bold),
                decoration: px.field('الدرجة'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('إلغاء', style: px.body()),
            ),
            ElevatedButton(
              onPressed: () {
                final v = double.tryParse(ctrl.text.trim());
                if (v != null && v >= 0) Navigator.pop(ctx, v);
              },
              style: ElevatedButton.styleFrom(backgroundColor: px.primary, foregroundColor: Colors.white),
              child: Text('تطبيق', style: px.body(color: Colors.white, weight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
    if (res != null) {
      q.marks = res;
      _changed();
    }
  }

  // ---------------------------------------------------------------------------
  // التعديلات
  // ---------------------------------------------------------------------------

  Future<void> _editHeader() async {
    final h = await showModalBottomSheet<ExamHeader>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: PX(context).bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _HeaderEditor(header: _exam.header.clone()),
    );
    if (h != null) {
      _exam.header = h;
      _changed();
    }
  }

  Future<void> _editQuestion(ExamSection s, ExamQuestion q) async {
    final res = await showQuestionEditor(context, question: q.clone(), format: s.format);
    if (res != null) {
      final i = s.questions.indexWhere((x) => x.id == q.id);
      if (i != -1) s.questions[i] = res;
      _changed();
    }
  }

  Future<void> _addQuestion(ExamSection s) async {
    final fresh = ExamQuestion(
      id: '${s.id}-m${const Uuid().v4().substring(0, 6)}',
      manual: true,
      difficulty: Difficulty.medium,
      marks: s.currentPerQuestionMarks,
    );
    final res = await showQuestionEditor(context, question: fresh, format: s.format, isNew: true);
    if (res != null) {
      s.questions.add(res);
      _changed();
    }
  }

  void _deleteQuestion(ExamSection s, int index) {
    final removed = s.questions.removeAt(index);
    _changed();
    AppSnackBar.show(
      context,
      message: 'تم حذف السؤال',
      textStyle: PX(context).body(color: Colors.white),
      action: SnackBarAction(
        label: 'تراجع',
        onPressed: () {
          s.questions.insert(index.clamp(0, s.questions.length).toInt(), removed);
          _changed();
        },
      ),
    );
  }

  void _reorder(ExamSection s, int oldI, int newI) {
    if (newI > oldI) newI--;
    final q = s.questions.removeAt(oldI);
    s.questions.insert(newI, q);
    _changed();
  }

  // ---------------------------------------------------------------------------
  // الإجابات
  // ---------------------------------------------------------------------------

  Future<void> _solveRemaining() async {
    if (_busy) return;
    final key = context.read<SettingsProvider>().geminiApiKey;
    _exam.hasAnswerSheet = true;
    AnswersService.applyPdfAnswers(_exam);
    _changed();
    if (AnswersService.pending(_exam).isEmpty) {
      setState(() => _showAnswers = true);
      return;
    }
    setState(() {
      _busy = true;
      _showAnswers = true;
    });
    final cancel = CancelToken();
    _cancel = cancel;
    try {
      await AnswersService.solve(
        client: GeminiPdfClient(apiKey: key),
        exam: _exam,
        subject: _exam.header.subject,
        grade: _exam.header.grade,
        includeExplanation: context.read<SettingsProvider>().pdfExamIncludeExplanation,
        cancel: cancel,
      );
      if (mounted) AppToast.showSuccess(context, 'تم تجهيز الإجابات');
    } catch (e) {
      if (mounted && !(e is PdfExamException && e.kind == PdfExamErrorKind.cancelled)) {
        final msg = e is PdfExamException ? e.message : 'حدث خطأ غير متوقع. أعد المحاولة.';
        AppSnackBar.show(
          context,
          duration: const Duration(seconds: 10),
          message: msg,
          textStyle: PX(context).body(color: Colors.white),
          action: SnackBarAction(label: 'إعادة المحاولة', onPressed: _solveRemaining),
        );
      }
    }
    if (mounted) {
      setState(() => _busy = false);
      _provider.scheduleSave(_exam);
    }
  }

  // ---------------------------------------------------------------------------
  // التصدير
  // ---------------------------------------------------------------------------

  Future<void> _export(bool answers, _ExportAction action) async {
    if (_busy) return;
    if (answers) {
      if (!_exam.hasAnswerSheet || AnswersService.pending(_exam).length == _exam.questionCount && _exam.questionCount > 0) {
        AppToast.showWarning(context, 'لا توجد إجابات بعد. اضغط "تجهيز الإجابات" أولًا');
        return;
      }
      final flagged = _exam.answersNeedingReviewCount;
      if (flagged > 0) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) {
            final px = PX(ctx);
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              icon: Icon(Icons.warning_amber_rounded, color: px.orange, size: 36),
              title: Text('راجع الإجابات المعلّمة قبل الطباعة', style: px.title(), textAlign: TextAlign.center),
              content: Text('يوجد $flagged إجابة معلّمة (برتقالي/أحمر) لم تُراجع بعد.', style: px.body(), textAlign: TextAlign.center),
              actionsAlignment: MainAxisAlignment.center,
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('رجوع للمراجعة', style: px.body(weight: FontWeight.bold))),
                TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('متابعة التصدير', style: px.body(weight: FontWeight.bold, color: px.red))),
              ],
            );
          },
        );
        if (ok != true || !mounted) return;
      }
    }

    setState(() => _busy = true);
    try {
      final theme = PdfTheme.withPrimary(context.read<SettingsProvider>().pdfPrimaryColor);
      final bytes = answers
          ? await ExamPdfBuilder.buildAnswerSheet(_exam, theme: theme)
          : await ExamPdfBuilder.buildExam(_exam, theme: theme);
      if (!mounted) return;
      final base = _exam.header.examTitle.trim().isEmpty ? 'exam' : _exam.header.examTitle.trim().replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
      final name = answers ? '${base}_answers.pdf' : '$base.pdf';
      switch (action) {
        case _ExportAction.view:
          await PdfExporter.view(
            context,
            bytes: bytes,
            title: answers ? 'ورقة الإجابة' : 'ورقة الامتحان',
            defaultFileName: name,
          );
          break;
        case _ExportAction.share:
          await PdfExporter.share(bytes, fileName: name);
          break;
        case _ExportAction.print:
          await PdfExporter.printPdf(bytes, name: name);
          break;
        case _ExportAction.save:
          final file = await PdfExporter.saveToDevice(bytes, fileName: name);
          if (mounted) {
            if (file != null) {
              AppToast.showSuccess(context, 'تم حفظ المستند في:\n${file.path}');
            } else {
              AppToast.showError(context, 'تعذر حفظ المستند في الجهاز');
            }
          }
          break;
      }
    } catch (e, stack) {
      AppLogger.e('Export PDF failed: action=$action answers=$answers', tag: 'PdfExamEditor', error: e, stackTrace: stack);
      if (mounted) {
        final actionName = switch (action) {
          _ExportAction.view => 'معاينة',
          _ExportAction.share => 'مشاركة',
          _ExportAction.print => 'طباعة',
          _ExportAction.save => 'حفظ',
        };
        AppToast.showError(context, 'تعذر $actionName ملف الـ PDF: ${e.toString().split('\n').first}');
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  // ---------------------------------------------------------------------------
  // الواجهة
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final px = PX(context);
    final nums = _exam.numbering;
    final mismatch = _exam.totalMarksMismatchWarning;
    final warnings = [
      ..._exam.warnings.where((w) => !w.contains('تختلف عن مجموع')),
      ?mismatch,
    ];

    return Scaffold(
      backgroundColor: px.bg,
      appBar: px.appBar(
        _exam.header.examTitle.isEmpty ? 'معاينة الامتحان' : _exam.header.examTitle,
        actions: [
          IconButton(key: const ValueKey('pdf_exam_edit_header'), tooltip: 'تعديل الترويسة والفوتر', onPressed: _editHeader, icon: const Icon(Icons.edit_note_rounded)),
          PopupMenuButton<String>(
            key: const ValueKey('pdf_exam_export_menu'),
            tooltip: 'تصدير',
            icon: const Icon(Icons.picture_as_pdf_rounded),
            onSelected: (v) {
              switch (v) {
                case 'view':
                  _export(false, _ExportAction.view);
                case 'share':
                  _export(false, _ExportAction.share);
                case 'print':
                  _export(false, _ExportAction.print);
                case 'save':
                  _export(false, _ExportAction.save);
                case 'a_view':
                  _export(true, _ExportAction.view);
                case 'a_share':
                  _export(true, _ExportAction.share);
                case 'a_print':
                  _export(true, _ExportAction.print);
                case 'a_save':
                  _export(true, _ExportAction.save);
              }
            },
            itemBuilder: (_) => [
              _menuItem('view', Icons.visibility_rounded, 'معاينة الامتحان'),
              _menuItem('share', Icons.share_rounded, 'مشاركة الامتحان (واتساب، إلخ)'),
              _menuItem('print', Icons.print_rounded, 'طباعة الامتحان'),
              _menuItem('save', Icons.download_rounded, 'حفظ الامتحان في الهاتف'),
              const PopupMenuDivider(),
              _menuItem('a_view', Icons.fact_check_rounded, 'معاينة ورقة الإجابة'),
              _menuItem('a_share', Icons.share_rounded, 'مشاركة ورقة الإجابة'),
              _menuItem('a_print', Icons.print_rounded, 'طباعة ورقة الإجابة'),
              _menuItem('a_save', Icons.download_rounded, 'حفظ ورقة الإجابة في الهاتف'),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
            children: [
              if (_busy) Padding(padding: const EdgeInsets.only(bottom: 10), child: LinearProgressIndicator(color: px.primary, minHeight: 4)),
              _summaryCard(px),
              if (warnings.isNotEmpty) _warningsCard(px, warnings),
              const SizedBox(height: 10),
              _headerCard(px),
              const SizedBox(height: 6),
              _answersBar(px),
              for (var si = 0; si < _exam.sections.length; si++) ..._sectionWidgets(px, si, nums),
              if (_exam.sections.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(30),
                  child: Center(child: Text('لا توجد أسئلة في الامتحان', style: px.body(color: px.muted))),
                ),
            ],
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menuItem(String v, IconData icon, String label) => PopupMenuItem(
        value: v,
        child: Row(children: [Icon(icon, size: 20), const SizedBox(width: 10), Text(label)]),
      );

  Widget _summaryCard(PX px) {
    Widget stat(String label, String value, IconData icon) => Expanded(
          child: Column(children: [
            Icon(icon, color: px.primary),
            const SizedBox(height: 4),
            Text(value, style: px.title(size: 18)),
            Text(label, style: px.body(size: 12, color: px.muted)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: px.cardDecoration(),
      child: Row(children: [
        stat('عدد الأسئلة', '${_exam.questionCount}', Icons.help_outline_rounded),
        stat('الدرجة الكلية', fmtMarks(_exam.totalMarks), Icons.stars_rounded),
        stat('الأقسام', '${_exam.sections.length}', Icons.view_list_rounded),
      ]),
    );
  }

  Widget _warningsCard(PX px, List<String> warnings) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: px.cardDecoration(color: px.orange.withValues(alpha: 0.10), borderColor: px.orange.withValues(alpha: 0.5)),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          leading: Icon(Icons.warning_amber_rounded, color: px.orange),
          title: Text('تنبيهات للمراجعة (${warnings.length})', style: px.body(weight: FontWeight.bold, color: px.orange)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final w in warnings) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $w', style: px.body(size: 12.5, height: 1.5)))],
        ),
      ),
    );
  }

  /// معاينة الترويسة (شكلها على الورقة) — اضغط للتعديل.
  Widget _headerCard(PX px) {
    final h = _exam.header;
    final dur = h.durationMinutes != null ? '${h.durationMinutes} دقيقة' : '';
    Widget kv(String k, String v) => Expanded(
          child: Column(
            children: [
              Text(k, style: px.body(size: 11, color: px.muted)),
              const SizedBox(height: 2),
              Text(v, style: px.body(size: 12.5, weight: FontWeight.bold, color: px.text)),
            ],
          ),
        );
    return InkWell(
      onTap: _editHeader,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: px.cardDecoration(),
        child: Column(children: [
          Text(h.examTitle.isEmpty ? 'امتحان' : h.examTitle, style: px.title(size: 17, color: px.primary)),
          Container(height: 2, width: 80, margin: const EdgeInsets.symmetric(vertical: 8), color: px.primary),
          Row(children: [
            kv('المادة', h.subject.isEmpty ? '—' : h.subject),
            kv('الصف', h.grade.isEmpty ? '—' : h.grade),
            if (dur.isNotEmpty) kv('الزمن', dur),
            kv('إعداد', h.teacherName.isEmpty ? '—' : h.teacherName),
            kv('الدرجة الكلية', '${fmtMarks(_exam.totalMarks)} درجة'),
          ]),
          if (h.footer.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('الفوتر: ${h.footer}', style: px.body(size: 11, color: px.muted)),
          ],
        ]),
      ),
    );
  }

  Widget _answersBar(PX px) {
    final pending = AnswersService.pending(_exam).length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FilterChip(
            label: Text('إظهار الإجابات', style: px.body(size: 13, weight: FontWeight.bold, color: _showAnswers ? Colors.white : px.text)),
            selected: _showAnswers,
            selectedColor: px.primary,
            showCheckmark: false,
            backgroundColor: px.card,
            onSelected: (v) => setState(() => _showAnswers = v),
          ),
          if (!_exam.hasAnswerSheet || pending > 0)
            ActionChip(
              key: const ValueKey('pdf_exam_solve_btn'),
              avatar: Icon(Icons.psychology_alt_rounded, size: 18, color: px.primary),
              label: Text(_exam.hasAnswerSheet ? 'حل الأسئلة بدون إجابة ($pending)' : 'تجهيز الإجابات', style: px.body(size: 13, weight: FontWeight.bold)),
              backgroundColor: px.card,
              onPressed: _busy ? null : _solveRemaining,
            ),
        ],
      ),
    );
  }

  static const _ordinals = ['أولاً', 'ثانيًا', 'ثالثًا', 'رابعًا', 'خامسًا', 'سادسًا', 'سابعًا', 'ثامنًا', 'تاسعًا', 'عاشرًا'];

  List<Widget> _sectionWidgets(PX px, int si, Map<String, int> nums) {
    final s = _exam.sections[si];
    final label = si < _ordinals.length ? _ordinals[si] : 'القسم ${si + 1}';
    final secMarks = s.questions.fold(0.0, (sum, q) => sum + q.marks);
    return [
      Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 8),
        child: Row(children: [
          Expanded(
            child: Text(
              '$label: ${s.title} (${fmtMarks(secMarks)} درجة)',
              style: px.title(size: 16, color: px.blueText),
            ),
          ),
          px.chip('${s.questions.length} سؤال', px.primary),
          const SizedBox(width: 6),
          px.chip('${fmtMarks(secMarks)} درجة', px.blueText),
        ]),
      ),
      _sectionMarksBar(px, s, secMarks),
      ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: s.questions.length,
        // ignore: deprecated_member_use
        onReorder: (o, n) => _reorder(s, o, n),
        proxyDecorator: (child, i, anim) => Material(color: Colors.transparent, elevation: 6, child: child),
        itemBuilder: (ctx, i) {
          final q = s.questions[i];
          return Container(key: ValueKey(q.id), child: _questionCard(px, s, q, i, nums[q.id] ?? 0));
        },
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          onPressed: () => _addQuestion(s),
          icon: Icon(Icons.add_circle_outline_rounded, color: px.primary),
          label: Text('إضافة سؤال يدوي', style: px.body(weight: FontWeight.bold, color: px.primary)),
        ),
      ),
    ];
  }

  Widget _sectionMarksBar(PX px, ExamSection s, double secMarks) {
    final ctrl = _getSecCtrl(s);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: px.cardDecoration(color: px.cardAlt, borderColor: px.border),
      child: Row(
        children: [
          Icon(Icons.tune_rounded, color: px.primary, size: 20),
          const SizedBox(width: 8),
          Text('درجة السؤال:', style: px.body(size: 13, weight: FontWeight.bold)),
          const SizedBox(width: 8),
          IconButton(
            onPressed: () {
              final cur = double.tryParse(ctrl.text.trim()) ?? s.currentPerQuestionMarks;
              final next = (cur - 1).clamp(0.5, 100.0);
              ctrl.text = fmtMarks(next);
              _updateSectionMarks(s, next);
            },
            icon: const Icon(Icons.remove_circle_outline_rounded),
            color: px.primary,
            iconSize: 22,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
          SizedBox(
            width: 58,
            height: 36,
            child: TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              textAlign: TextAlign.center,
              style: px.body(size: 14, weight: FontWeight.bold),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                isDense: true,
                filled: true,
                fillColor: px.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: px.border)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: px.border)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: px.primary, width: 1.5)),
              ),
              onSubmitted: (v) {
                final val = double.tryParse(v.trim());
                if (val != null && val >= 0) {
                  _updateSectionMarks(s, val);
                }
              },
              onChanged: (v) {
                final val = double.tryParse(v.trim());
                if (val != null && val >= 0) {
                  _updateSectionMarks(s, val);
                }
              },
            ),
          ),
          IconButton(
            onPressed: () {
              final cur = double.tryParse(ctrl.text.trim()) ?? s.currentPerQuestionMarks;
              final next = (cur + 1).clamp(0.5, 100.0);
              ctrl.text = fmtMarks(next);
              _updateSectionMarks(s, next);
            },
            icon: const Icon(Icons.add_circle_outline_rounded),
            color: px.primary,
            iconSize: 22,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
          ),
          const SizedBox(width: 4),
          if (s.format == QFormat.passage)
            Text('(تنطبق على كل سؤال فرعي)', style: px.body(size: 11, color: px.muted))
          else
            Text('درجة', style: px.body(size: 12, color: px.muted)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: px.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'مجموع القسم: ${fmtMarks(secMarks)} درجة',
              style: px.body(size: 12, weight: FontWeight.bold, color: px.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _choicesView(PX px, List<String> choices) {
    Widget item(String t) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 9,
              height: 9,
              margin: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: px.text.withValues(alpha: 0.7), width: 1)),
            ),
            const SizedBox(width: 6),
            Expanded(child: Text(t, style: px.body(size: 13.5))),
          ]),
        );
    // أ و ج يمين، ب و د يسار (الصف الأول يمين في RTL)
    final right = <Widget>[], left = <Widget>[];
    for (var i = 0; i < choices.length; i++) {
      (i.isEven ? right : left).add(item(choices[i]));
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4, right: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(children: right)),
        const SizedBox(width: 10),
        Expanded(child: Column(children: left)),
      ]),
    );
  }

  Widget _answerLine(PX px, String? answer, String? source, {String? explanation}) {
    if (answer == null || answer.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text('— لا توجد إجابة —', style: px.body(size: 12, color: px.muted)),
      );
    }
    Color color = px.text;
    String? badge;
    IconData? icon;
    switch (source) {
      case AnswerSource.outsidePdf:
        color = px.orange;
        badge = 'تم الحل من خارج الـ PDF';
        icon = Icons.travel_explore_rounded;
        break;
      case AnswerSource.needsTeacherReview:
        color = px.red;
        badge = 'محتاج مراجعة المعلم';
        icon = Icons.error_outline_rounded;
        break;
      case AnswerSource.explanationFile:
        badge = 'من ملف الشرح';
        break;
    }
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: (badge != null && color != px.text ? color : px.primary).withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: (color != px.text ? color : px.primary).withValues(alpha: 0.4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: 'الإجابة: ', style: px.body(size: 12.5, weight: FontWeight.bold, color: color)),
          TextSpan(text: answer, style: px.body(size: 13, color: color)),
        ])),
        if (badge != null) ...[
          const SizedBox(height: 4),
          px.chip(badge, color == px.text ? px.primary : color, icon: icon),
        ],
        if (explanation != null && explanation.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(explanation, style: px.body(size: 11.5, color: px.muted))),
      ]),
    );
  }

  Widget _questionCard(PX px, ExamSection s, ExamQuestion q, int index, int number) {
    final warn = q.needsReview;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
      decoration: px.cardDecoration(color: px.card, borderColor: warn ? px.orange : px.border),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ReorderableDragStartListener(
            index: index,
            child: Padding(padding: const EdgeInsets.all(4), child: Icon(Icons.drag_indicator_rounded, color: px.muted)),
          ),
          Text('($number) ', style: px.body(weight: FontWeight.bold, size: 14.5)),
          Expanded(
            child: Text(
              q.text.trim().isEmpty && q.isPassage ? 'اقرأ القطعة الآتية ثم أجب:' : q.text,
              style: px.body(size: 14.5, height: 1.5),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () => _editSingleQuestionMark(q),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: px.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: px.primary.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.edit_outlined, size: 12, color: px.primary),
                  const SizedBox(width: 4),
                  Text(marksLabel(q.marks), style: px.body(size: 11.5, color: px.blueText, weight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ]),
        if (q.hasFigure && q.figureNote.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 30),
            child: Text('[شكل: ${q.figureNote}]', style: px.body(size: 12, color: px.muted)),
          ),
        if (q.passage.trim().isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 8, right: 30),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: px.cardAlt, borderRadius: BorderRadius.circular(10), border: Border.all(color: px.border)),
            child: Text(q.passage, style: px.body(size: 13, height: 1.6)),
          ),
        if (q.choices.isNotEmpty) Padding(padding: const EdgeInsets.only(right: 22), child: _choicesView(px, q.choices)),
        if (q.left.isNotEmpty || q.right.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 30),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final t in q.left) Text(t, style: px.body(size: 13.5, height: 1.6))])),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final t in q.right) Text(t, style: px.body(size: 13.5, height: 1.6))])),
            ]),
          ),
        for (var i = 0; i < q.subQuestions.length; i++)
          Padding(
            padding: const EdgeInsets.only(top: 8, right: 30),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(
                children: [
                  Expanded(child: Text('${i + 1}- ${q.subQuestions[i].text}', style: px.body(size: 13.5, height: 1.5))),
                  if (q.subQuestions[i].marks != null && q.subQuestions[i].marks! > 0)
                    Text(marksLabel(q.subQuestions[i].marks!), style: px.body(size: 11, color: px.blueText, weight: FontWeight.bold)),
                ],
              ),
              if (q.subQuestions[i].choices.isNotEmpty) _choicesView(px, q.subQuestions[i].choices),
              if (_showAnswers) _answerLine(px, q.subQuestions[i].answer, q.subQuestions[i].answerSource),
            ]),
          ),
        if (_showAnswers && q.subQuestions.isEmpty) Padding(padding: const EdgeInsets.only(right: 30), child: _answerLine(px, q.answer, q.answerSource, explanation: q.shortExplanation)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (warn) px.chip(q.reviewReason.isEmpty ? 'يحتاج مراجعة' : 'يحتاج مراجعة: ${q.reviewReason}', px.orange, icon: Icons.warning_amber_rounded),
          if (q.fromScan) px.chip('من سكان، راجع النص', px.orange, icon: Icons.document_scanner_rounded),
          if (q.manual) px.chip('أُضيف يدويًا', px.blueText),
          if (!q.manual) px.chip('الصعوبة: ${Difficulty.label(q.difficulty)}', px.muted),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton.icon(
            onPressed: () => _editQuestion(s, q),
            icon: Icon(Icons.edit_rounded, size: 18, color: px.primary),
            label: Text('تعديل', style: px.body(weight: FontWeight.bold, color: px.primary)),
          ),
          TextButton.icon(
            onPressed: () => _deleteQuestion(s, index),
            icon: Icon(Icons.delete_outline_rounded, size: 18, color: px.red),
            label: Text('حذف', style: px.body(weight: FontWeight.bold, color: px.red)),
          ),
        ]),
      ]),
    );
  }
}

/// محرر الترويسة والفوتر.
class _HeaderEditor extends StatefulWidget {
  final ExamHeader header;
  const _HeaderEditor({required this.header});

  @override
  State<_HeaderEditor> createState() => _HeaderEditorState();
}

class _HeaderEditorState extends State<_HeaderEditor> {
  late final Map<String, TextEditingController> c;

  @override
  void initState() {
    super.initState();
    final h = widget.header;
    c = {
      'title': TextEditingController(text: h.examTitle),
      'subject': TextEditingController(text: h.subject),
      'teacher': TextEditingController(text: h.teacherName),
      'grade': TextEditingController(text: h.grade),
      'duration': TextEditingController(text: h.durationMinutes?.toString() ?? ''),
      'footer': TextEditingController(text: h.footer),
    };
  }

  @override
  void dispose() {
    for (final x in c.values) {
      x.dispose();
    }
    super.dispose();
  }

  Widget _f(PX px, String k, String label, {TextInputType? type, List<TextInputFormatter>? fmt}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(controller: c[k], keyboardType: type, inputFormatters: fmt, style: px.body(), decoration: px.field(label)),
      );

  @override
  Widget build(BuildContext context) {
    final px = PX(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text('تعديل الترويسة والفوتر', style: px.title(size: 17)),
          const SizedBox(height: 12),
          _f(px, 'title', 'عنوان الامتحان'),
          _f(px, 'subject', 'المادة'),
          _f(px, 'grade', 'الصف'),
          _f(px, 'duration', 'الزمن (دقيقة)', type: TextInputType.number, fmt: [FilteringTextInputFormatter.digitsOnly]),
          _f(px, 'teacher', 'اسم المعلم'),
          _f(px, 'footer', 'نص الفوتر (اختياري)'),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                final h = widget.header;
                h.examTitle = c['title']!.text.trim();
                h.subject = c['subject']!.text.trim();
                h.teacherName = c['teacher']!.text.trim();
                h.grade = c['grade']!.text.trim();
                h.durationMinutes = int.tryParse(c['duration']!.text.trim());
                h.footer = c['footer']!.text.trim();
                Navigator.pop(context, h);
              },
              style: ElevatedButton.styleFrom(backgroundColor: px.primary, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: Text('حفظ', style: px.body(weight: FontWeight.bold, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}
