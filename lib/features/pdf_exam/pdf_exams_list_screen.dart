import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/pdf/generation/pdf_exporter.dart';
import '../../core/pdf/generation/pdf_theme.dart';
import '../../core/utils/app_logger.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../data/repositories/pdf_exam_repository.dart';
import '../settings/settings_provider.dart';
import 'pdf_exam_editor_screen.dart';
import 'pdf_exam_ui.dart';
import 'pdf_exam_wizard_screen.dart';
import 'pdf_exams_provider.dart';
import 'services/exam_pdf_builder.dart';

/// صفحة الامتحانات المحفوظة: بحث، فتح وتعديل، تكرار، حذف، تصدير PDF، مشاركة، طباعة.
class PdfExamsListScreen extends StatefulWidget {
  const PdfExamsListScreen({super.key});

  @override
  State<PdfExamsListScreen> createState() => _PdfExamsListScreenState();
}

class _PdfExamsListScreenState extends State<PdfExamsListScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<PdfExamsProvider>();
      p.setQuery('');
      p.load();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openNew() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const PdfExamWizardScreen()));
    if (mounted) context.read<PdfExamsProvider>().load(silent: true);
  }

  Future<void> _open(PdfExamSummary s) async {
    final p = context.read<PdfExamsProvider>();
    final exam = await p.open(s.id);
    if (!mounted) return;
    if (exam == null) {
      AppToast.showError(context, 'تعذر فتح الامتحان');
      return;
    }
    await Navigator.push(context, MaterialPageRoute(builder: (_) => PdfExamEditorScreen(exam: exam)));
    if (mounted) p.load(silent: true);
  }

  Future<void> _duplicate(PdfExamSummary s) async {
    final c = await context.read<PdfExamsProvider>().duplicate(s.id);
    if (!mounted) return;
    c == null ? AppToast.showError(context, 'تعذر تكرار الامتحان') : AppToast.showSuccess(context, 'تم تكرار الامتحان');
  }

  Future<void> _delete(PdfExamSummary s) async {
    final ok = await ConfirmationDialog.show(
      context,
      title: 'حذف الامتحان',
      message: 'سيتم حذف "${s.title.isEmpty ? 'بدون عنوان' : s.title}" نهائيًا. هل أنت متأكد؟',
      confirmLabel: 'حذف',
      danger: true,
    );
    if (ok != true || !mounted) return;
    await context.read<PdfExamsProvider>().delete(s.id);
    if (mounted) AppToast.showSuccess(context, 'تم حذف الامتحان');
  }

  /// تصدير/مشاركة/طباعة مباشرة من القائمة.
  Future<void> _exportFromList(PdfExamSummary s, {required bool answers, required String action}) async {
    final exam = await context.read<PdfExamsProvider>().open(s.id);
    if (!mounted || exam == null) return;
    if (answers && !exam.hasAnswerSheet) {
      AppToast.showWarning(context, 'هذا الامتحان بدون ورقة إجابة. افتحه واضغط "تجهيز الإجابات"');
      return;
    }
    if (answers && exam.answersNeedingReviewCount > 0) {
      final ok = await ConfirmationDialog.show(
        context,
        title: 'راجع الإجابات المعلّمة قبل الطباعة',
        message: 'يوجد ${exam.answersNeedingReviewCount} إجابة معلّمة (برتقالي/أحمر) لم تُراجع بعد.',
        confirmLabel: 'متابعة',
      );
      if (ok != true || !mounted) return;
    }
    try {
      final theme = PdfTheme.withPrimary(context.read<SettingsProvider>().pdfPrimaryColor);
      final bytes = answers
          ? await ExamPdfBuilder.buildAnswerSheet(exam, theme: theme)
          : await ExamPdfBuilder.buildExam(exam, theme: theme);
      if (!mounted) return;
      final base = exam.header.examTitle.trim().isEmpty ? 'exam' : exam.header.examTitle.trim().replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
      final name = answers ? '${base}_answers.pdf' : '$base.pdf';
      if (action == 'share') {
        await PdfExporter.share(bytes, fileName: name);
      } else if (action == 'print') {
        await PdfExporter.printPdf(bytes, name: name);
      } else if (action == 'save') {
        final file = await PdfExporter.saveToDevice(bytes, fileName: name);
        if (mounted) {
          if (file != null) {
            AppToast.showSuccess(context, 'تم حفظ المستند في:\n${file.path}');
          } else {
            AppToast.showError(context, 'تعذر حفظ المستند في الجهاز');
          }
        }
      } else {
        await PdfExporter.view(
          context,
          bytes: bytes,
          title: answers ? 'ورقة الإجابة' : 'ورقة الامتحان',
          defaultFileName: name,
        );
      }
    } catch (e, stack) {
      AppLogger.e('Export PDF from list failed: action=$action', tag: 'PdfExamsList', error: e, stackTrace: stack);
      if (mounted) AppToast.showError(context, 'تعذر إتمام العملية: ${e.toString().split('\n').first}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final px = PX(context);
    final p = context.watch<PdfExamsProvider>();
    final items = p.exams;

    return Scaffold(
      backgroundColor: px.bg,
      appBar: px.appBar('تجهيز امتحان من PDF'),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('pdf_exam_new_fab'),
        onPressed: _openNew,
        backgroundColor: px.primary,
        foregroundColor: px.onPrimary,
        icon: Icon(Icons.add_rounded, color: px.onPrimary),
        label: Text('امتحان جديد', style: px.body(weight: FontWeight.bold, color: px.onPrimary)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: TextField(
              controller: _search,
              onChanged: p.setQuery,
              style: px.body(),
              decoration: px.field('بحث بالعنوان أو المادة أو الصف', suffix: _search.text.isEmpty
                  ? Icon(Icons.search_rounded, color: px.muted)
                  : IconButton(
                      onPressed: () {
                        _search.clear();
                        p.setQuery('');
                        setState(() {});
                      },
                      icon: Icon(Icons.close_rounded, color: px.muted),
                    )),
            ),
          ),
          Expanded(
            child: p.loading
                ? Center(child: CircularProgressIndicator(color: px.primary))
                : p.error != null
                    ? Center(child: Padding(padding: const EdgeInsets.all(20), child: PxErrorCard(message: p.error!, onRetry: p.load)))
                    : items.isEmpty
                        ? _empty(px, p.query.isNotEmpty)
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 90),
                            itemCount: items.length,
                            itemBuilder: (_, i) => _card(px, items[i]),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _empty(PX px, bool searching) => Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(searching ? Icons.search_off_rounded : Icons.description_outlined, size: 64, color: px.muted),
            const SizedBox(height: 12),
            Text(searching ? 'لا توجد نتائج مطابقة' : 'لا توجد امتحانات محفوظة بعد', style: px.title(size: 16)),
            const SizedBox(height: 6),
            Text(
              searching ? 'جرّب كلمات بحث أخرى' : 'ارفع ملف PDF وجهّز امتحانًا جاهزًا للطباعة في دقائق',
              textAlign: TextAlign.center,
              style: px.body(size: 13, color: px.muted),
            ),
          ]),
        ),
      );

  String _fmtDate(DateTime d) => '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

  Widget _card(PX px, PdfExamSummary s) {
    return InkWell(
      onTap: () => _open(s),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        decoration: px.cardDecoration(),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: px.primary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.assignment_rounded, color: px.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.title.isEmpty ? 'بدون عنوان' : s.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: px.title(size: 15.5)),
              const SizedBox(height: 4),
              Text(
                [if (s.subject.isNotEmpty) s.subject, if (s.grade.isNotEmpty) s.grade].join(' • '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: px.body(size: 12.5, color: px.muted),
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 4, children: [
                px.chip('${s.questionCount} سؤال', px.primary, icon: Icons.help_outline_rounded),
                px.chip(s.date.isEmpty ? _fmtDate(s.createdAt) : s.date, px.blueText, icon: Icons.calendar_today_rounded),
              ]),
            ]),
          ),
          PopupMenuButton<String>(
            key: ValueKey('pdf_exam_menu_${s.id}'),
            icon: Icon(Icons.more_vert_rounded, color: px.muted),
            onSelected: (v) {
              switch (v) {
                case 'open':
                  _open(s);
                case 'dup':
                  _duplicate(s);
                case 'del':
                  _delete(s);
                case 'pdf':
                  _exportFromList(s, answers: false, action: 'view');
                case 'share':
                  _exportFromList(s, answers: false, action: 'share');
                case 'print':
                  _exportFromList(s, answers: false, action: 'print');
                case 'save':
                  _exportFromList(s, answers: false, action: 'save');
                case 'apdf':
                  _exportFromList(s, answers: true, action: 'view');
                case 'ashare':
                  _exportFromList(s, answers: true, action: 'share');
                case 'aprint':
                  _exportFromList(s, answers: true, action: 'print');
                case 'asave':
                  _exportFromList(s, answers: true, action: 'save');
              }
            },
            itemBuilder: (_) => [
              _item('open', Icons.edit_rounded, 'فتح وتعديل'),
              _item('dup', Icons.copy_rounded, 'تكرار'),
              const PopupMenuDivider(),
              _item('pdf', Icons.picture_as_pdf_rounded, 'معاينة الامتحان'),
              _item('share', Icons.share_rounded, 'مشاركة الامتحان (واتساب، إلخ)'),
              _item('print', Icons.print_rounded, 'طباعة الامتحان'),
              _item('save', Icons.download_rounded, 'حفظ الامتحان في الهاتف'),
              const PopupMenuDivider(),
              _item('apdf', Icons.fact_check_rounded, 'معاينة ورقة الإجابة'),
              _item('ashare', Icons.share_rounded, 'مشاركة ورقة الإجابة'),
              _item('aprint', Icons.print_rounded, 'طباعة ورقة الإجابة'),
              _item('asave', Icons.download_rounded, 'حفظ ورقة الإجابة في الهاتف'),
              const PopupMenuDivider(),
              _item('del', Icons.delete_outline_rounded, 'حذف', color: px.red),
            ],
          ),
        ]),
      ),
    );
  }

  PopupMenuItem<String> _item(String v, IconData i, String l, {Color? color}) => PopupMenuItem(
        value: v,
        child: Row(children: [Icon(i, size: 20, color: color), const SizedBox(width: 10), Text(l, style: TextStyle(color: color))]),
      );
}
