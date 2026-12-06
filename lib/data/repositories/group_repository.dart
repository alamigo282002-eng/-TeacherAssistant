import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';
import '../database/database_helper.dart';
import '../models/group_model.dart';
import '../models/trash_item_model.dart';

class GroupRepository {
  final DatabaseHelper _db;

  GroupRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  Future<List<GroupModel>> getAll({bool includeNonActive = false}) async {
    final rows = await _db.query(
      AppConstants.tableGroups,
      orderBy: 'created_at ASC',
    );
    final groups = rows.map(GroupModel.fromMap).toList();
    if (includeNonActive) return groups;
    return groups.where((g) => g.status == GroupStatus.active).toList();
  }

  Future<List<GroupModel>> getActive() async {
    final rows = await _db.query(
      AppConstants.tableGroups,
      where: 'status = ?',
      whereArgs: [GroupStatus.active.label],
      orderBy: 'created_at ASC',
    );
    return rows.map(GroupModel.fromMap).toList();
  }

  Future<List<GroupModel>> getPaused() async {
    final rows = await _db.query(
      AppConstants.tableGroups,
      where: 'status = ? OR status = ?',
      whereArgs: [GroupStatus.paused.label, GroupStatus.ended.label],
      orderBy: 'created_at ASC',
    );
    return rows.map(GroupModel.fromMap).toList();
  }

  Future<GroupModel?> getById(String id) async {
    final row = await _db.queryById(AppConstants.tableGroups, id);
    return row != null ? GroupModel.fromMap(row) : null;
  }

  Future<void> insert(GroupModel group) async {
    await _db.insert(AppConstants.tableGroups, group.toMap());
  }

  Future<void> update(GroupModel group) async {
    await _db.update(AppConstants.tableGroups, group.toMap(), group.id);
  }

  Future<void> softDelete(String id) async {
    final group = await getById(id);
    if (group == null) return;

    final db = await _db.database;
    await db.transaction((txn) async {
      final remainingStudents = await DatabaseHelper.tableExists(txn, AppConstants.tableStudents)
          ? await txn.query(AppConstants.tableStudents, where: 'group_id = ?', whereArgs: [id])
          : const <Map<String, dynamic>>[];

      final attendanceById = <String, Map<String, dynamic>>{};
      if (await DatabaseHelper.tableExists(txn, AppConstants.tableAttendance)) {
        for (final row in await txn.query(AppConstants.tableAttendance, where: 'group_id = ?', whereArgs: [id])) {
          attendanceById[row['id'] as String] = row;
        }
        if (remainingStudents.isNotEmpty) {
          final ids = remainingStudents.map((s) => s['id'] as String).toList();
          final ph = List.filled(ids.length, '?').join(', ');
          for (final row in await txn.query(AppConstants.tableAttendance, where: 'student_id IN ($ph)', whereArgs: ids)) {
            attendanceById[row['id'] as String] = row;
          }
        }
      }

      final examsList = await DatabaseHelper.tableExists(txn, AppConstants.tableExams)
          ? await txn.query(AppConstants.tableExams, where: 'group_id = ?', whereArgs: [id])
          : const <Map<String, dynamic>>[];

      final examResultsById = <String, Map<String, dynamic>>{};
      if (await DatabaseHelper.tableExists(txn, AppConstants.tableExamResults)) {
        if (examsList.isNotEmpty) {
          final examIds = examsList.map((e) => e['id'] as String).toList();
          final ph = List.filled(examIds.length, '?').join(', ');
          for (final row in await txn.query(AppConstants.tableExamResults, where: 'exam_id IN ($ph)', whereArgs: examIds)) {
            examResultsById[row['id'] as String] = row;
          }
        }
        if (remainingStudents.isNotEmpty) {
          final ids = remainingStudents.map((s) => s['id'] as String).toList();
          final ph = List.filled(ids.length, '?').join(', ');
          for (final row in await txn.query(AppConstants.tableExamResults, where: 'student_id IN ($ph)', whereArgs: ids)) {
            examResultsById[row['id'] as String] = row;
          }
        }
      }

      final paymentsById = <String, Map<String, dynamic>>{};
      if (await DatabaseHelper.tableExists(txn, AppConstants.tablePayments)) {
        for (final row in await txn.query(AppConstants.tablePayments, where: 'group_id = ?', whereArgs: [id])) {
          paymentsById[row['id'] as String] = row;
        }
        if (remainingStudents.isNotEmpty) {
          final ids = remainingStudents.map((s) => s['id'] as String).toList();
          final ph = List.filled(ids.length, '?').join(', ');
          for (final row in await txn.query(AppConstants.tablePayments, where: 'student_id IN ($ph)', whereArgs: ids)) {
            paymentsById[row['id'] as String] = row;
          }
        }
      }

      final transactionsById = <String, Map<String, dynamic>>{};
      if (await DatabaseHelper.tableExists(txn, AppConstants.tablePaymentTransactions)) {
        if (paymentsById.isNotEmpty) {
          final pIds = paymentsById.keys.toList();
          final ph = List.filled(pIds.length, '?').join(', ');
          for (final row in await txn.query(AppConstants.tablePaymentTransactions, where: 'payment_id IN ($ph)', whereArgs: pIds)) {
            transactionsById[row['id'] as String] = row;
          }
        }
        if (remainingStudents.isNotEmpty) {
          final ids = remainingStudents.map((s) => s['id'] as String).toList();
          final ph = List.filled(ids.length, '?').join(', ');
          for (final row in await txn.query(AppConstants.tablePaymentTransactions, where: 'student_id IN ($ph)', whereArgs: ids)) {
            transactionsById[row['id'] as String] = row;
          }
        }
      }

      final payload = {
        'group': group.toMap(),
        'students': remainingStudents,
        'attendance': attendanceById.values.toList(),
        'exams': examsList,
        'exam_results': examResultsById.values.toList(),
        'payments': paymentsById.values.toList(),
        'payment_transactions': transactionsById.values.toList(),
      };

      final trashItem = TrashItemModel(
        id: 'trash_grp_${DateTime.now().millisecondsSinceEpoch}_$id',
        entityType: 'group',
        entityId: id,
        title: group.name,
        subtitle: '${group.subject ?? ""} (${group.type.name})',
        dataJson: jsonEncode(payload),
        deletedAt: DateTime.now(),
      );

      await txn.insert(AppConstants.tableTrash, trashItem.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
      await DatabaseHelper.deleteGroupChildRecords(txn, id);
      await txn.delete(AppConstants.tableGroups, where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<GroupModel>> getDeleted() async {
    final rows = await _db.query(
      AppConstants.tableGroups,
      where: 'status = ? OR status = ?',
      whereArgs: [GroupStatus.paused.label, GroupStatus.ended.label],
      orderBy: 'created_at ASC',
    );
    return rows.map(GroupModel.fromMap).toList();
  }

  Future<void> hardDelete(String id) async {
    await _db.delete(AppConstants.tableGroups, id);
  }

  Future<void> pause(String id) async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableGroups} SET status = ? WHERE id = ?',
      [GroupStatus.paused.label, id],
    );
  }

  Future<void> restore(String id) async {
    await _db.rawUpdate(
      'UPDATE ${AppConstants.tableGroups} SET status = ? WHERE id = ?',
      [GroupStatus.active.label, id],
    );
  }

  /// Count of active students in each group (for stats)
  Future<Map<String, int>> getStudentCountPerGroup() async {
    final rows = await _db.rawQuery(
      'SELECT group_id, COUNT(*) as count FROM ${AppConstants.tableStudents} WHERE status = ? GROUP BY group_id',
      [AppConstants.statusActive],
    );
    return {for (final r in rows) r['group_id'] as String: r['count'] as int};
  }

  /// Get groups scheduled for a specific Arabic day name
  Future<List<GroupModel>> getGroupsForDay(String arabicDayName) async {
    final all = await getActive();
    return all.where((g) => g.isScheduledOn(arabicDayName)).toList();
  }
}
