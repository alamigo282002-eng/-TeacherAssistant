import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../data/repositories/pdf_exam_repository.dart';
import 'models/pdf_exam_models.dart';

/// حالة قائمة الامتحانات المجهّزة من PDF (حفظ تلقائي، بحث، تكرار، حذف).
class PdfExamsProvider extends ChangeNotifier {
  final PdfExamRepository _repo;
  PdfExamsProvider({PdfExamRepository? repo}) : _repo = repo ?? PdfExamRepository();

  List<PdfExamSummary> _all = [];
  bool _loading = false;
  String? _error;
  String _query = '';

  final Map<String, PdfExam> _pending = {};
  Timer? _debounce;

  bool get loading => _loading;
  String? get error => _error;
  String get query => _query;

  List<PdfExamSummary> get exams {
    if (_query.trim().isEmpty) return _all;
    final q = _query.trim().toLowerCase();
    return _all
        .where((e) =>
            e.title.toLowerCase().contains(q) ||
            e.subject.toLowerCase().contains(q) ||
            e.grade.toLowerCase().contains(q) ||
            e.date.toLowerCase().contains(q))
        .toList();
  }

  void setQuery(String q) {
    if (_query == q) return;
    _query = q;
    notifyListeners();
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      _all = await _repo.getAllSummaries();
      _error = null;
    } catch (e) {
      _error = 'تعذر تحميل الامتحانات المحفوظة';
    }
    _loading = false;
    notifyListeners();
  }

  Future<PdfExam?> open(String id) => _repo.getById(id);

  /// حفظ فوري.
  Future<void> save(PdfExam exam) async {
    _pending.remove(exam.id);
    await _repo.save(exam);
    await load(silent: true);
  }

  /// حفظ تلقائي مؤجّل (يُستدعى مع كل تعديل).
  void scheduleSave(PdfExam exam) {
    _pending[exam.id] = exam;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), flush);
  }

  /// إلغاء أي حفظ مؤجل في الذاكرة دون كتابته قبل استعادة نسخة احتياطية.
  void discardPendingChanges() {
    _debounce?.cancel();
    _pending.clear();
  }

  /// يكتب أي تعديلات معلّقة فورًا (عند الخروج من المحرر).
  Future<void> flush() async {
    _debounce?.cancel();
    if (_pending.isEmpty) return;
    final items = _pending.values.toList();
    _pending.clear();
    for (final e in items) {
      await _repo.save(e);
    }
    await load(silent: true);
  }

  Future<PdfExam?> duplicate(String id) async {
    final src = await _repo.getById(id);
    if (src == null) return null;
    final copy = src.clone(newId: const Uuid().v4());
    copy.createdAt = DateTime.now();
    copy.header.examTitle = copy.header.examTitle.isEmpty ? 'نسخة' : '${copy.header.examTitle} (نسخة)';
    await _repo.save(copy);
    await load(silent: true);
    return copy;
  }

  Future<void> delete(String id) async {
    _pending.remove(id);
    await _repo.delete(id);
    await load(silent: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
