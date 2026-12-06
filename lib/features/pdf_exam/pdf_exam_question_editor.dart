import 'package:flutter/material.dart';

import 'models/pdf_exam_models.dart';
import 'pdf_exam_ui.dart';

/// يفتح محرر السؤال في bottom sheet ويرجع السؤال المعدّل (أو null عند الإلغاء).
Future<ExamQuestion?> showQuestionEditor(
  BuildContext context, {
  required ExamQuestion question,
  required String format,
  bool isNew = false,
}) {
  return showModalBottomSheet<ExamQuestion>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: PX(context).bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => _QuestionEditor(question: question, format: format, isNew: isNew),
  );
}

class _SubCtrl {
  final SubQuestion sub;
  final TextEditingController text;
  final TextEditingController choices;
  final TextEditingController answer;
  final TextEditingController marks;
  _SubCtrl(this.sub)
      : text = TextEditingController(text: sub.text),
        choices = TextEditingController(text: sub.choices.join('\n')),
        answer = TextEditingController(text: sub.answer ?? ''),
        marks = TextEditingController(text: sub.marks != null ? fmtMarks(sub.marks!) : '');

  void dispose() {
    text.dispose();
    choices.dispose();
    answer.dispose();
    marks.dispose();
  }
}

class _QuestionEditor extends StatefulWidget {
  final ExamQuestion question;
  final String format;
  final bool isNew;
  const _QuestionEditor({required this.question, required this.format, required this.isNew});

  @override
  State<_QuestionEditor> createState() => _QuestionEditorState();
}

class _QuestionEditorState extends State<_QuestionEditor> {
  late final ExamQuestion q = widget.question;
  late String _kind; // mcq | true_false | fill_blank | matching | passage | open
  late final TextEditingController _text = TextEditingController(text: q.text);
  late final TextEditingController _passage = TextEditingController(text: q.passage);
  late final TextEditingController _left = TextEditingController(text: q.left.join('\n'));
  late final TextEditingController _right = TextEditingController(text: q.right.join('\n'));
  late final TextEditingController _marks = TextEditingController(text: fmtMarks(q.marks));
  late final TextEditingController _answer = TextEditingController(text: q.answer ?? '');
  late final List<TextEditingController> _choices = q.choices.map((c) => TextEditingController(text: c)).toList();
  late final List<_SubCtrl> _subs = q.subQuestions.map((s) => _SubCtrl(s)).toList();
  late bool _needsReview = q.needsReview;
  String? _error;

  @override
  void initState() {
    super.initState();
    _kind = q.isPassage
        ? QFormat.passage
        : (q.choices.isNotEmpty
            ? QFormat.mcq
            : (q.left.isNotEmpty || q.right.isNotEmpty ? QFormat.matching : QFormat.normalize(widget.format)));
    if (widget.isNew && _kind == QFormat.mcq && _choices.isEmpty) {
      for (var i = 0; i < 4; i++) {
        _choices.add(TextEditingController());
      }
    }
  }

  @override
  void dispose() {
    for (final c in [_text, _passage, _left, _right, _marks, _answer, ..._choices]) {
      c.dispose();
    }
    for (final s in _subs) {
      s.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController c) => c.text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  void _setKind(String k) {
    setState(() {
      _kind = k;
      if (k == QFormat.mcq && _choices.isEmpty) {
        for (var i = 0; i < 4; i++) {
          _choices.add(TextEditingController());
        }
      }
      if (k == QFormat.passage && _subs.isEmpty) {
        _subs.add(_SubCtrl(SubQuestion(id: '${q.id}-a')));
      }
    });
  }

  void _save() {
    final text = _text.text.trim();
    final isPassage = _kind == QFormat.passage;
    if (text.isEmpty && !(isPassage && _passage.text.trim().isNotEmpty)) {
      setState(() => _error = 'نص السؤال مطلوب');
      return;
    }
    final marks = double.tryParse(_marks.text.trim());
    if (marks == null || marks < 0) {
      setState(() => _error = 'اكتب درجة صحيحة');
      return;
    }

    q.text = text;
    q.marks = marks;
    q.needsReview = _needsReview;
    if (!_needsReview) q.reviewReason = '';

    q.choices = _kind == QFormat.mcq ? _choices.map((c) => c.text.trim()).where((e) => e.isNotEmpty).toList() : <String>[];
    q.left = _kind == QFormat.matching ? _lines(_left) : <String>[];
    q.right = _kind == QFormat.matching ? _lines(_right) : <String>[];

    if (isPassage) {
      q.passage = _passage.text.trim();
      final subs = <SubQuestion>[];
      var hasCustomSubMarks = false;
      for (var i = 0; i < _subs.length; i++) {
        final sc = _subs[i];
        final t = sc.text.text.trim();
        if (t.isEmpty) continue;
        final s = sc.sub;
        s.text = t;
        s.choices = _lines(sc.choices);
        final a = sc.answer.text.trim();
        if (a != (s.answer ?? '')) {
          s.answer = a.isEmpty ? null : a;
          s.answerSource = a.isEmpty ? null : AnswerSource.manual;
        }
        final sqMarks = double.tryParse(sc.marks.text.trim());
        if (sqMarks != null && sqMarks >= 0) {
          s.marks = sqMarks;
          hasCustomSubMarks = true;
        }
        subs.add(s);
      }
      q.subQuestions = subs;
      if (hasCustomSubMarks && subs.isNotEmpty) {
        q.marks = subs.fold(0.0, (sum, sq) => sum + (sq.marks ?? (marks / subs.length)));
      }
    } else {
      q.passage = '';
      q.subQuestions = <SubQuestion>[];
      final a = _answer.text.trim();
      if (a != (q.answer ?? '')) {
        q.answer = a.isEmpty ? null : a;
        q.answerSource = a.isEmpty ? null : AnswerSource.manual;
        q.shortExplanation = null;
      }
    }
    Navigator.pop(context, q);
  }

  Widget _tf(PX px, TextEditingController c, String label, {int minLines = 1, int maxLines = 4, TextInputType? type, String? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          minLines: minLines,
          maxLines: maxLines,
          keyboardType: type ?? (maxLines > 1 ? TextInputType.multiline : TextInputType.text),
          style: px.body(),
          decoration: px.field(label, hint: hint),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final px = PX(context);
    const kinds = [QFormat.mcq, QFormat.trueFalse, QFormat.fillBlank, QFormat.matching, QFormat.passage, QFormat.open];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.isNew ? 'إضافة سؤال يدوي' : 'تعديل السؤال', style: px.title(size: 17)),
          if (q.hasFigure && q.figureNote.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('السؤال فيه شكل: ${q.figureNote}', style: px.body(size: 12, color: px.orange)),
            ),
          const SizedBox(height: 12),
          if (widget.isNew || q.manual) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: kinds
                  .map((k) => ChoiceChip(
                        label: Text(formatLabel(k), style: px.body(size: 12.5, weight: FontWeight.bold, color: _kind == k ? Colors.white : px.text)),
                        selected: _kind == k,
                        selectedColor: px.primary,
                        backgroundColor: px.card,
                        showCheckmark: false,
                        onSelected: (_) => _setKind(k),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 12),
          ],
          _tf(px, _text, _kind == QFormat.passage ? 'نص السؤال (اختياري للقطعة)' : 'نص السؤال', minLines: 2, maxLines: 6),
          if (_kind == QFormat.passage) _tf(px, _passage, 'نص القطعة', minLines: 4, maxLines: 14),
          if (_kind == QFormat.mcq) ...[
            Text('الاختيارات (بالترتيب: أ، ب، ج، د)', style: px.body(weight: FontWeight.bold)),
            const SizedBox(height: 6),
            for (var i = 0; i < _choices.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  Expanded(child: TextField(controller: _choices[i], style: px.body(), decoration: px.field('اختيار ${i + 1}'))),
                  IconButton(
                    onPressed: () => setState(() {
                      _choices[i].dispose();
                      _choices.removeAt(i);
                    }),
                    icon: Icon(Icons.remove_circle_outline_rounded, color: px.red),
                  ),
                ]),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(() => _choices.add(TextEditingController())),
                icon: Icon(Icons.add_rounded, color: px.primary),
                label: Text('إضافة اختيار', style: px.body(weight: FontWeight.bold, color: px.primary)),
              ),
            ),
          ],
          if (_kind == QFormat.matching) ...[
            _tf(px, _left, 'العمود الأول (سطر لكل عنصر)', minLines: 3, maxLines: 10),
            _tf(px, _right, 'العمود الثاني (سطر لكل عنصر)', minLines: 3, maxLines: 10),
          ],
          if (_kind == QFormat.passage) ...[
            Text('الأسئلة الفرعية', style: px.body(weight: FontWeight.bold)),
            const SizedBox(height: 6),
            for (var i = 0; i < _subs.length; i++)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: px.cardDecoration(),
                child: Column(children: [
                  Row(children: [
                    Text('سؤال فرعي ${i + 1}', style: px.body(weight: FontWeight.bold, size: 13)),
                    const Spacer(),
                    IconButton(
                      onPressed: () => setState(() {
                        _subs[i].dispose();
                        _subs.removeAt(i);
                      }),
                      icon: Icon(Icons.delete_outline_rounded, color: px.red),
                    ),
                  ]),
                  _tf(px, _subs[i].text, 'نص السؤال الفرعي', minLines: 1, maxLines: 4),
                  _tf(px, _subs[i].choices, 'اختيارات (اختياري، سطر لكل اختيار)', minLines: 1, maxLines: 6),
                  _tf(px, _subs[i].answer, 'الإجابة', minLines: 1, maxLines: 4),
                  _tf(px, _subs[i].marks, 'درجة السؤال الفرعي (اختياري)', type: const TextInputType.numberWithOptions(decimal: true)),
                ]),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(() => _subs.add(_SubCtrl(SubQuestion(id: '${q.id}-s${_subs.length + 1}-${DateTime.now().microsecondsSinceEpoch % 100000}')))),
                icon: Icon(Icons.add_rounded, color: px.primary),
                label: Text('إضافة سؤال فرعي', style: px.body(weight: FontWeight.bold, color: px.primary)),
              ),
            ),
          ],
          if (_kind != QFormat.passage) _tf(px, _answer, 'الإجابة', minLines: 1, maxLines: 5),
          Row(children: [
            Expanded(
              child: _tf(px, _marks, _kind == QFormat.passage ? 'درجة القطعة كاملة' : 'الدرجة',
                  type: const TextInputType.numberWithOptions(decimal: true), maxLines: 1),
            ),
          ]),
          if (q.needsReview || q.reviewReason.isNotEmpty)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _needsReview,
              activeThumbColor: px.orange,
              onChanged: (v) => setState(() => _needsReview = v),
              title: Text('علامة "يحتاج مراجعة"', style: px.body(weight: FontWeight.bold)),
              subtitle: q.reviewReason.isEmpty ? null : Text(q.reviewReason, style: px.body(size: 12, color: px.muted)),
            ),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: px.body(color: px.red, weight: FontWeight.bold))),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: Text('إلغاء', style: px.body(weight: FontWeight.bold)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  backgroundColor: px.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text('حفظ', style: px.body(weight: FontWeight.bold, color: Colors.white)),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
