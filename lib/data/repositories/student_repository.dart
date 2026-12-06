import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';
import '../database/database_helper.dart';
import '../models/student_model.dart';
import '../models/trash_item_model.dart';

class StudentRepository {
  final DatabaseHelper _db;

  StudentRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  Future<List<StudentModel>> getAll() async {
    final rows = await _db.query(
      AppConstants.tableStudents,
      where: 'status = ?',
      whereArgs: [AppConstants.statusActive],
      orderBy: 'name ASC',
    );
    return rows.map(StudentModel.fromMap).toList();
  }

  Future<List<StudentModel>> getActive() => getAll();

  Future<List<StudentModel>> getByGroup(String groupId) async {
    final rows = await _db.query(
      AppConstants.tableStudents,
      where: 'group_id = ? AND status = ?',
      whereArgs: [groupId, AppConstants.statusActive],
      orderBy: 'name ASC',
    );
    return rows.map(StudentModel.fromMap).toList();
  }

  /// جميع الطلاب داخل المجموعة (النشطين والمؤرشفين) لاستخدامات الحذف الآمن
  Future<List<StudentModel>> getAllInGroup(String groupId) async {
    final rows = await _db.query(
      AppConstants.tableStudents,
      where: 'group_id = ?',
      whereArgs: [groupId],
      orderBy: 'name ASC',
    );
    return rows.map(StudentModel.fromMap).toList();
  }

  Future<StudentModel?> getById(String id) async {
    final row = await _db.queryById(AppConstants.tableStudents, id);
    return row != null ? StudentModel.fromMap(row) : null;
  }

  Future<List<StudentModel>> search(String query) async {
    final rows = await _db.query(
      AppConstants.tableStudents,
      where: "(name LIKE ? OR phone LIKE ? OR parent_phone LIKE ?) AND status = ?",
      whereArgs: ['%$query%', '%$query%', '%$query%', AppConstants.statusActive],
      orderBy: 'name ASC',
    );
    return rows.map(StudentModel.fromMap).toList();
  }

  Future<void> insert(StudentModel student) async {
    await _db.insert(AppConstants.tableStudents, student.toMap());
  }

  Future<void> update(StudentModel student) async {
    await _db.update(AppConstants.tableStudents, student.toMap(), student.id);
  }

  Future<void> archive(String id) async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableStudents} SET status = ? WHERE id = ?',
      [AppConstants.statusArchived, id],
    );
  }

  Future<void> unarchive(String id) async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableStudents} SET status = ? WHERE id = ?',
      [AppConstants.statusActive, id],
    );
  }

  Future<List<StudentModel>> getArchived() async {
    final rows = await _db.query(
      AppConstants.tableStudents,
      where: 'status = ?',
      whereArgs: [AppConstants.statusArchived],
      orderBy: 'name ASC',
    );
    return rows.map(StudentModel.fromMap).toList();
  }

  Future<void> transferGroup(String studentId, String newGroupId) async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableStudents} SET group_id = ? WHERE id = ?',
      [newGroupId, studentId],
    );
  }

  Future<void> transferAllStudents({required String fromGroupId, required String toGroupId}) async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableStudents} SET group_id = ? WHERE group_id = ?',
      [toGroupId, fromGroupId],
    );
  }

  Future<void> softDelete(String id) async {
    final student = await getById(id);
    if (student != null) {
      final db = await _db.database;
      // Get all child records for this student to preserve in trash payload
      final attendanceList = await db.query(AppConstants.tableAttendance, where: 'student_id = ?', whereArgs: [id]);
      final examsList = await db.query(AppConstants.tableExamResults, where: 'student_id = ?', whereArgs: [id]);
      final paymentsList = await db.query(AppConstants.tablePayments, where: 'student_id = ?', whereArgs: [id]);
      final transactionsList = await db.query(AppConstants.tablePaymentTransactions, where: 'student_id = ?', whereArgs: [id]);

      final payload = {
        'student': student.toMap(),
        'attendance': attendanceList,
        'exam_results': examsList,
        'payments': paymentsList,
        'payment_transactions': transactionsList,
      };

      final trashItem = TrashItemModel(
        id: 'trash_std_${DateTime.now().millisecondsSinceEpoch}_$id',
        entityType: 'student',
        entityId: id,
        title: student.name,
        subtitle: 'ولي الأمر: ${student.parentPhone}',
        dataJson: jsonEncode(payload),
        deletedAt: DateTime.now(),
      );

      await db.transaction((txn) async {
        await txn.insert(AppConstants.tableTrash, trashItem.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
        await DatabaseHelper.deleteStudentChildRecords(txn, id);
        await txn.delete(AppConstants.tableStudents, where: 'id = ?', whereArgs: [id]);
      });
    }
  }

  Future<void> hardDelete(String id) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      await DatabaseHelper.deleteStudentChildRecords(txn, id);
      await txn.delete(AppConstants.tableStudents, where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<StudentModel>> getDeleted() async {
    final rows = await _db.query(
      AppConstants.tableStudents,
      where: 'status = ?',
      whereArgs: [AppConstants.statusDeleted],
      orderBy: 'name ASC',
    );
    return rows.map(StudentModel.fromMap).toList();
  }

  Future<void> restore(String id) async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableStudents} SET status = ? WHERE id = ?',
      [AppConstants.statusActive, id],
    );
  }

  Future<void> addPoints(String studentId, int pts) async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableStudents} SET points = points + ? WHERE id = ?',
      [pts, studentId],
    );
  }

  Future<int> countActive() async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) as c FROM ${AppConstants.tableStudents} WHERE status = ?',
      [AppConstants.statusActive],
    );
    return rows.first['c'] as int? ?? 0;
  }

  Future<List<StudentModel>> getTopByPoints({int limit = 10}) async {
    final rows = await _db.query(
      AppConstants.tableStudents,
      where: 'status = ?',
      whereArgs: [AppConstants.statusActive],
      orderBy: 'points DESC',
      limit: limit,
    );
    return rows.map(StudentModel.fromMap).toList();
  }

  Future<void> resetAllPoints() async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableStudents} SET points = 0',
    );
  }

  Future<void> resetStudentPoints(String studentId) async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableStudents} SET points = 0 WHERE id = ?',
      [studentId],
    );
  }
}
