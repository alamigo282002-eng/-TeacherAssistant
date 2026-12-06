import 'dart:convert';

import '../../core/constants/app_constants.dart';
import '../../features/pdf_exam/models/pdf_exam_models.dart';
import '../database/database_helper.dart';

/// ملخص امتحان للعرض في القائمة (بدون فك JSON الكامل).
class PdfExamSummary {
  final String id;
  final String title;
  final String subject;
  final String grade;
  final String date;
  final int questionCount;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PdfExamSummary({
    required this.id,
    required this.title,
    required this.subject,
    required this.grade,
    required this.date,
    required this.questionCount,
    required this.createdAt,
    required this.updatedAt,
  });

  factory PdfExamSummary.fromMap(Map<String, dynamic> m) => PdfExamSummary(
        id: m['id'] as String,
        title: (m['title'] ?? '') as String,
        subject: (m['subject'] ?? '') as String,
        grade: (m['grade'] ?? '') as String,
        date: (m['exam_date'] ?? '') as String,
        questionCount: (m['question_count'] ?? 0) as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch((m['created_at'] ?? 0) as int),
        updatedAt: DateTime.fromMillisecondsSinceEpoch((m['updated_at'] ?? 0) as int),
      );
}

class PdfExamRepository {
  final DatabaseHelper _db;
  PdfExamRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  Future<List<PdfExamSummary>> getAllSummaries() async {
    final rows = await _db.query(AppConstants.tablePdfExams, orderBy: 'updated_at DESC');
    return rows.map(PdfExamSummary.fromMap).toList();
  }

  Future<PdfExam?> getById(String id) async {
    final row = await _db.queryById(AppConstants.tablePdfExams, id);
    if (row == null) return null;
    return PdfExam.fromJson(jsonDecode(row['data'] as String) as Map<String, dynamic>);
  }

  Future<void> save(PdfExam exam) async {
    exam.updatedAt = DateTime.now();
    await _db.insert(AppConstants.tablePdfExams, {
      'id': exam.id,
      'title': exam.header.examTitle,
      'subject': exam.header.subject,
      'grade': exam.header.grade,
      'exam_date': exam.header.date,
      'question_count': exam.questionCount,
      'data': exam.encode(),
      'created_at': exam.createdAt.millisecondsSinceEpoch,
      'updated_at': exam.updatedAt.millisecondsSinceEpoch,
    });
  }

  Future<void> delete(String id) => _db.delete(AppConstants.tablePdfExams, id);
}
