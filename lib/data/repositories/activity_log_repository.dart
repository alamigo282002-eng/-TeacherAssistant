import 'package:uuid/uuid.dart';
import '../../core/constants/app_constants.dart';
import '../database/database_helper.dart';
import '../models/activity_log_model.dart';

class ActivityLogRepository {
  final DatabaseHelper _db;
  final Uuid _uuid = const Uuid();

  ActivityLogRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  Future<void> log({
    required String actionType,
    required String title,
    required String description,
    String? entityId,
    String? entityType,
    String? extraData,
    bool replaceExisting = false,
  }) async {
    try {
      final db = await _db.database;

      // Prevent duplicate logs:
      // When replaceExisting is true, or specifically for 'exam_marks' action,
      // remove any previous logs for the same entity to prevent clutter and duplication.
      if ((replaceExisting || actionType == 'exam_marks') &&
          entityId != null &&
          entityId.isNotEmpty) {
        await db.delete(
          AppConstants.tableActivityLogs,
          where: 'action_type = ? AND entity_id = ?',
          whereArgs: [actionType, entityId],
        );
      }

      final log = ActivityLogModel(
        id: _uuid.v4(),
        actionType: actionType,
        title: title,
        description: description,
        entityId: entityId,
        entityType: entityType,
        extraData: extraData,
        createdAt: DateTime.now(),
      );
      await db.insert(AppConstants.tableActivityLogs, log.toMap());
    } catch (_) {
      // Fail silently to never break core app flows
    }
  }

  /// Removes historical duplicate records for exam_marks so previous duplicate saves are cleaned up.
  Future<void> _cleanupHistoricalDuplicateExamLogs() async {
    try {
      final db = await _db.database;
      await db.rawDelete('''
        DELETE FROM ${AppConstants.tableActivityLogs}
        WHERE action_type = 'exam_marks'
          AND entity_id IS NOT NULL
          AND id NOT IN (
            SELECT id FROM (
              SELECT id, MAX(created_at)
              FROM ${AppConstants.tableActivityLogs}
              WHERE action_type = 'exam_marks' AND entity_id IS NOT NULL
              GROUP BY entity_id
            )
          )
      ''');
    } catch (_) {}
  }

  Future<List<ActivityLogModel>> getLogs({
    String? categoryFilter,
    String? searchQuery,
    int limit = 200,
    int offset = 0,
  }) async {
    try {
      await _cleanupHistoricalDuplicateExamLogs();
      String? where;
      List<dynamic>? whereArgs;

      final conditions = <String>[];
      final args = <dynamic>[];

      if (categoryFilter != null && categoryFilter != 'all') {
        conditions.add('action_type LIKE ?');
        args.add('${categoryFilter}_%');
      }

      if (searchQuery != null && searchQuery.trim().isNotEmpty) {
        conditions.add('(title LIKE ? OR description LIKE ?)');
        args.add('%$searchQuery%');
        args.add('%$searchQuery%');
      }

      if (conditions.isNotEmpty) {
        where = conditions.join(' AND ');
        whereArgs = args;
      }

      final rows = await _db.query(
        AppConstants.tableActivityLogs,
        where: where,
        whereArgs: whereArgs,
        orderBy: 'created_at DESC',
        limit: limit,
        offset: offset,
      );

      return rows.map((r) => ActivityLogModel.fromMap(r)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<int> clearAllLogs() async {
    try {
      final db = await _db.database;
      return await db.delete(AppConstants.tableActivityLogs);
    } catch (_) {
      return 0;
    }
  }

  Future<int> deleteLog(String id) async {
    try {
      return await _db.delete(AppConstants.tableActivityLogs, id);
    } catch (_) {
      return 0;
    }
  }
}
