import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/activity_log_repository.dart';
import '../../data/repositories/exam_repository.dart';
import '../../data/repositories/student_repository.dart';

class ExamWithResults {
  final ExamModel exam;
  final List<ExamResult> results;
  final List<StudentModel> students;

  ExamWithResults({
    required this.exam,
    required this.results,
    required this.students,
  });

  double? get highest {
    final marks = results.where((r) => r.marks != null).map((r) => r.marks!);
    return marks.isEmpty ? null : marks.reduce((a, b) => a > b ? a : b);
  }

  double? get lowest {
    final marks = results.where((r) => r.marks != null).map((r) => r.marks!);
    return marks.isEmpty ? null : marks.reduce((a, b) => a < b ? a : b);
  }

  double? get average {
    final marks = results.where((r) => r.marks != null).map((r) => r.marks!).toList();
    if (marks.isEmpty) return null;
    return marks.reduce((a, b) => a + b) / marks.length;
  }

  int get passCount {
    return results
        .where((r) => r.marks != null && r.marks! / exam.totalMarks >= 0.5)
        .length;
  }

  double get passRate {
    final entered = results.where((r) => r.marks != null).length;
    if (entered == 0) return 0;
    return passCount / entered;
  }
}

class ExamsProvider extends ChangeNotifier {
  final ExamRepository _examRepo;
  final StudentRepository _studentRepo;
  final ActivityLogRepository _activityLogRepo;

  ExamsProvider({
    ExamRepository? examRepo,
    StudentRepository? studentRepo,
    ActivityLogRepository? activityLogRepo,
  })  : _examRepo = examRepo ?? ExamRepository(),
        _studentRepo = studentRepo ?? StudentRepository(),
        _activityLogRepo = activityLogRepo ?? ActivityLogRepository();

  final Map<String, List<ExamWithResults>> _examsByGroup = {};
  bool _loading = false;
  String? _errorMessage;

  Map<String, List<ExamWithResults>> get examsByGroup => _examsByGroup;
  bool get loading => _loading;
  String? get errorMessage => _errorMessage;

  List<ExamWithResults> getForGroup(String groupId) =>
      _examsByGroup[groupId] ?? [];

  Future<void> loadForGroup(String groupId) async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final exams = await _examRepo.getByGroup(groupId);
      final students = await _studentRepo.getByGroup(groupId);
      final withResults = <ExamWithResults>[];

      for (final exam in exams) {
        final results = await _examRepo.getResultsForExam(exam.id);
        withResults.add(ExamWithResults(
          exam: exam,
          results: results,
          students: students,
        ));
      }

      _examsByGroup[groupId] = withResults;
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> addExam(ExamModel exam) async {
    await _examRepo.insert(exam);
    await loadForGroup(exam.groupId);

    _activityLogRepo.log(
      actionType: 'exam_add',
      title: 'إنشاء اختبار جديد',
      description: 'تم إنشاء اختبار "${exam.name}" من ${exam.totalMarks.toInt()} درجة',
      entityId: exam.id,
      entityType: 'exam',
    );
  }

  Future<void> updateExam(ExamModel exam) async {
    await _examRepo.update(exam);
    await loadForGroup(exam.groupId);

    _activityLogRepo.log(
      actionType: 'exam_edit',
      title: 'تعديل اختبار',
      description: 'تم تحديث بيانات اختبار "${exam.name}"',
      entityId: exam.id,
      entityType: 'exam',
      replaceExisting: true,
    );
  }

  Future<void> deleteExam(String examId, String groupId) async {
    await _examRepo.delete(examId);
    await loadForGroup(groupId);

    _activityLogRepo.log(
      actionType: 'exam_delete',
      title: 'حذف اختبار',
      description: 'تم حذف الاختبار نهائياً',
      entityId: examId,
      entityType: 'exam',
    );
  }

  Future<void> saveResults(
      String examId, String groupId, List<Map<String, dynamic>> results) async {
    await _examRepo.upsertResultsBatch(examId, results);
    await loadForGroup(groupId);

    _activityLogRepo.log(
      actionType: 'exam_marks',
      title: 'رصد درجات الاختبار',
      description: 'تم رصد وتحديث درجات ${results.length} طالب للاختبار',
      entityId: examId,
      entityType: 'exam',
      replaceExisting: true,
    );
  }

  Future<List<Map<String, dynamic>>> getStudentExamHistory(String studentId) =>
      _examRepo.getStudentExamHistory(studentId);

  final Uuid _uuid = const Uuid();
  List<Map<String, dynamic>> _studentExamHistory = [];
  bool _loadingStudentHistory = false;

  List<Map<String, dynamic>> get studentExamHistory => _studentExamHistory;
  bool get loadingStudentHistory => _loadingStudentHistory;

  Future<void> loadStudentExamHistory(String studentId) async {
    _loadingStudentHistory = true;
    notifyListeners();
    try {
      _studentExamHistory = await _examRepo.getStudentExamHistory(studentId);
    } catch (_) {
      _studentExamHistory = [];
    } finally {
      _loadingStudentHistory = false;
      notifyListeners();
    }
  }

  Future<void> addStudentExam({
    required String studentId,
    required String groupId,
    required String examName,
    required double marks,
    required double totalMarks,
    required DateTime date,
  }) async {
    final examId = _uuid.v4();
    final exam = ExamModel(
      id: examId,
      groupId: groupId,
      name: examName,
      totalMarks: totalMarks,
      date: date,
    );
    await _examRepo.insert(exam);
    await _examRepo.saveResults(examId, [
      ExamResult(
        id: _uuid.v4(),
        examId: examId,
        studentId: studentId,
        marks: marks,
      ),
    ]);

    // Award 0.5 points per mark
    final awardedPoints = (marks * 0.5).round();
    if (awardedPoints > 0) {
      await _studentRepo.addPoints(studentId, awardedPoints);
    }

    await loadForGroup(groupId);
    await loadStudentExamHistory(studentId);

    _activityLogRepo.log(
      actionType: 'student_exam_add',
      title: 'رصد اختبار فردي للطالب',
      description: 'تم تسجيل اختبار "$examName" للطالب بدرجة $marks من $totalMarks',
      entityId: examId,
      entityType: 'exam',
    );
  }

  Future<void> deleteStudentExam({
    required String examId,
    required String studentId,
    required String groupId,
  }) async {
    await _examRepo.delete(examId);
    await loadForGroup(groupId);
    await loadStudentExamHistory(studentId);

    _activityLogRepo.log(
      actionType: 'exam_delete',
      title: 'حذف اختبار',
      description: 'تم حذف الاختبار الفردي للطالب',
      entityId: examId,
      entityType: 'exam',
    );
  }

  /// مسح الكاش المؤقت للامتحانات بعد استعادة نسخة احتياطية.
  void clearCache() {
    _examsByGroup.clear();
    _studentExamHistory = [];
    _errorMessage = null;
    notifyListeners();
  }
}
