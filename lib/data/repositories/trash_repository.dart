import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/app_logger.dart';
import '../database/database_helper.dart';
import '../models/trash_item_model.dart';

class TrashRepository {
  final DatabaseHelper _db;

  TrashRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  Future<List<TrashItemModel>> getAll() async {
    // Purge expired (> 30 days) first
    await purgeExpired();

    final rows = await _db.query(
      AppConstants.tableTrash,
      orderBy: 'deleted_at DESC',
    );
    return rows.map(TrashItemModel.fromMap).toList();
  }

  Future<List<TrashItemModel>> getByType(String type) async {
    final all = await getAll();
    return all.where((item) => item.entityType == type).toList();
  }

  Future<void> moveToTrash(TrashItemModel item) async {
    await _db.insert(AppConstants.tableTrash, item.toMap());
  }

  Future<bool> restore(String trashId) async {
    final itemRow = await _db.queryById(AppConstants.tableTrash, trashId);
    if (itemRow == null) return false;

    final item = TrashItemModel.fromMap(itemRow);
    final db = await _db.database;

    try {
      await db.transaction((txn) async {
        final data = Map<String, dynamic>.from(item.decodedData);
        if (data.isEmpty) throw StateError('Empty data payload for trash item $trashId');

        switch (item.entityType) {
          case 'student':
            final dynamic rawData = item.decodedData;
            final Map<String, dynamic> studentData;
            final List attendanceList;
            final List examResultsList;
            final List paymentsList;
            final List transactionsList;

            if (rawData is Map<String, dynamic> && rawData.containsKey('student')) {
              studentData = Map<String, dynamic>.from(rawData['student'] as Map);
              attendanceList = rawData['attendance'] as List? ?? [];
              examResultsList = rawData['exam_results'] as List? ?? [];
              paymentsList = rawData['payments'] as List? ?? [];
              transactionsList = rawData['payment_transactions'] as List? ?? [];
            } else {
              studentData = Map<String, dynamic>.from(rawData as Map);
              attendanceList = [];
              examResultsList = [];
              paymentsList = [];
              transactionsList = [];
            }

            studentData.remove('profile_id');
            studentData['status'] = AppConstants.statusActive;
            final groupId = studentData['group_id'] as String? ?? '';
            if (groupId.isNotEmpty) {
              final groupExists = await txn.query(
                AppConstants.tableGroups,
                where: 'id = ?',
                whereArgs: [groupId],
              );
              if (groupExists.isEmpty) {
                // في حال حُذفت المجموعة نهائياً، إنشاء مجموعة مؤقتة لمنع كسر قيد المفتاح الخارجي
                await txn.insert(
                  AppConstants.tableGroups,
                  {
                    'id': groupId,
                    'name': 'مجموعة مسترجعة',
                    'type': 'سنتر',
                    'subject': 'عام',
                    'days': '[]',
                    'monthly_price': 0.0,
                    'session_price': 0.0,
                    'payment_mode': 'monthly',
                    'whatsapp_link': '',
                    'status': 'نشطة',
                    'created_at': DateTime.now().toIso8601String(),
                  },
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
              }
            }
            await txn.insert(
              AppConstants.tableStudents,
              studentData,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            for (final att in attendanceList) {
              await txn.insert(AppConstants.tableAttendance, Map<String, dynamic>.from(att as Map), conflictAlgorithm: ConflictAlgorithm.replace);
            }
            for (final ex in examResultsList) {
              await txn.insert(AppConstants.tableExamResults, Map<String, dynamic>.from(ex as Map), conflictAlgorithm: ConflictAlgorithm.replace);
            }
            for (final p in paymentsList) {
              await txn.insert(AppConstants.tablePayments, Map<String, dynamic>.from(p as Map), conflictAlgorithm: ConflictAlgorithm.replace);
            }
            for (final t in transactionsList) {
              await txn.insert(AppConstants.tablePaymentTransactions, Map<String, dynamic>.from(t as Map), conflictAlgorithm: ConflictAlgorithm.replace);
            }
            break;
          case 'group':
            final dynamic rawGroup = item.decodedData;
            final Map<String, dynamic> groupData;
            final List groupStudents;
            final List groupAttendance;
            final List groupExams;
            final List groupExamResults;
            final List groupPayments;
            final List groupTransactions;

            if (rawGroup is Map<String, dynamic> && rawGroup.containsKey('group')) {
              groupData = Map<String, dynamic>.from(rawGroup['group'] as Map);
              groupStudents = rawGroup['students'] as List? ?? [];
              groupAttendance = rawGroup['attendance'] as List? ?? [];
              groupExams = rawGroup['exams'] as List? ?? [];
              groupExamResults = rawGroup['exam_results'] as List? ?? [];
              groupPayments = rawGroup['payments'] as List? ?? [];
              groupTransactions = rawGroup['payment_transactions'] as List? ?? [];
            } else {
              groupData = Map<String, dynamic>.from(rawGroup as Map);
              groupStudents = [];
              groupAttendance = [];
              groupExams = [];
              groupExamResults = [];
              groupPayments = [];
              groupTransactions = [];
            }

            groupData.remove('profile_id');
            groupData['status'] = 'نشطة';
            await txn.insert(
              AppConstants.tableGroups,
              groupData,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );

            for (final st in groupStudents) {
              final stMap = Map<String, dynamic>.from(st as Map);
              stMap.remove('profile_id');
              await txn.insert(
                AppConstants.tableStudents,
                stMap,
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }

            Future<bool> rowExists(String table, String rowId) async {
              final found = await txn.query(table, columns: ['id'], where: 'id = ?', whereArgs: [rowId], limit: 1);
              return found.isNotEmpty;
            }

            for (final att in groupAttendance) {
              final attMap = Map<String, dynamic>.from(att as Map);
              final sid = attMap['student_id'] as String? ?? '';
              if (sid.isNotEmpty && await rowExists(AppConstants.tableStudents, sid)) {
                await txn.insert(AppConstants.tableAttendance, attMap, conflictAlgorithm: ConflictAlgorithm.replace);
              }
            }

            if (await DatabaseHelper.tableExists(txn, AppConstants.tableExams)) {
              for (final ex in groupExams) {
                await txn.insert(
                  AppConstants.tableExams,
                  Map<String, dynamic>.from(ex as Map),
                  conflictAlgorithm: ConflictAlgorithm.replace,
                );
              }
            }

            if (await DatabaseHelper.tableExists(txn, AppConstants.tableExamResults)) {
              for (final res in groupExamResults) {
                final resMap = Map<String, dynamic>.from(res as Map);
                final sid = resMap['student_id'] as String? ?? '';
                final eid = resMap['exam_id'] as String? ?? '';
                if (sid.isNotEmpty &&
                    eid.isNotEmpty &&
                    await rowExists(AppConstants.tableStudents, sid) &&
                    await rowExists(AppConstants.tableExams, eid)) {
                  await txn.insert(AppConstants.tableExamResults, resMap, conflictAlgorithm: ConflictAlgorithm.replace);
                }
              }
            }

            if (await DatabaseHelper.tableExists(txn, AppConstants.tablePayments)) {
              for (final pay in groupPayments) {
                final payMap = Map<String, dynamic>.from(pay as Map);
                final sid = payMap['student_id'] as String? ?? '';
                if (sid.isNotEmpty && await rowExists(AppConstants.tableStudents, sid)) {
                  await txn.insert(AppConstants.tablePayments, payMap, conflictAlgorithm: ConflictAlgorithm.replace);
                }
              }
            }

            if (await DatabaseHelper.tableExists(txn, AppConstants.tablePaymentTransactions)) {
              for (final txRow in groupTransactions) {
                final txMap = Map<String, dynamic>.from(txRow as Map);
                final sid = txMap['student_id'] as String? ?? '';
                final pid = txMap['payment_id'] as String? ?? '';
                if (sid.isNotEmpty &&
                    pid.isNotEmpty &&
                    await rowExists(AppConstants.tableStudents, sid) &&
                    await rowExists(AppConstants.tablePayments, pid)) {
                  await txn.insert(AppConstants.tablePaymentTransactions, txMap, conflictAlgorithm: ConflictAlgorithm.replace);
                }
              }
            }
            break;
          case 'note':
            data.remove('profile_id');
            await txn.insert(
              AppConstants.tableNotes,
              data,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            break;
          case 'exam':
            await txn.insert(
              AppConstants.tableExams,
              data,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            break;
          default:
            AppLogger.w('Unknown entity type: ${item.entityType}', tag: 'TrashRepository');
        }

        await txn.delete(
          AppConstants.tableTrash,
          where: 'id = ?',
          whereArgs: [trashId],
        );
      });
      return true;
    } catch (e, stack) {
      AppLogger.e('Failed to restore trash item $trashId', tag: 'TrashRepository', error: e, stackTrace: stack);
      return false;
    }
  }

  Future<int> restoreBatch(List<String> trashIds) async {
    int restoredCount = 0;
    for (final id in trashIds) {
      final ok = await restore(id);
      if (ok) restoredCount++;
    }
    return restoredCount;
  }

  Future<void> deletePermanently(String trashId) async {
    final itemRow = await _db.queryById(AppConstants.tableTrash, trashId);
    if (itemRow != null) {
      final item = TrashItemModel.fromMap(itemRow);
      final db = await _db.database;
      await db.transaction((txn) async {
        if (item.entityType == 'student') {
          await DatabaseHelper.deleteStudentChildRecords(txn, item.entityId);
          await txn.delete(AppConstants.tableStudents, where: 'id = ?', whereArgs: [item.entityId]);
        } else if (item.entityType == 'group') {
          await DatabaseHelper.deleteGroupChildRecords(txn, item.entityId);
          await txn.delete(AppConstants.tableGroups, where: 'id = ?', whereArgs: [item.entityId]);
        }
        await txn.delete(AppConstants.tableTrash, where: 'id = ?', whereArgs: [trashId]);
      });
    } else {
      await _db.delete(AppConstants.tableTrash, trashId);
    }
  }

  Future<void> deleteBatchPermanently(List<String> trashIds) async {
    for (final id in trashIds) {
      await deletePermanently(id);
    }
  }

  Future<void> emptyTrash() async {
    final items = await getAll();
    await deleteBatchPermanently(items.map((i) => i.id).toList());
  }

  Future<void> purgeExpired() async {
    final db = await _db.database;
    try {
      final cutoff = DateTime.now().subtract(const Duration(days: 30)).toIso8601String();
      await db.delete(
        AppConstants.tableTrash,
        where: 'deleted_at < ?',
        whereArgs: [cutoff],
      );
    } catch (e) {
      AppLogger.w('Failed to purge expired trash', tag: 'TrashRepository', error: e);
    }
  }
}
