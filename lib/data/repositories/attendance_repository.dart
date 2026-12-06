import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';
import '../database/database_helper.dart';
import '../models/attendance_model.dart';

class AttendanceRepository {
  final DatabaseHelper _db;

  AttendanceRepository({DatabaseHelper? db}) : _db = db ?? DatabaseHelper();

  /// استرجاع حالات التحضير والإلغاء لكل المجموعات في تاريخ محدد باستعلام مجمّع واحد (منع N+1)
  Future<({Set<String> preparedGroupIds, Set<String> cancelledGroupIds})>
      getGroupStatusesForDate(DateTime date) async {
    final start = _dateKey(date);
    final nextDay = _dateKey(DateTime(date.year, date.month, date.day + 1));
    final rows = await _db.rawQuery('''
      SELECT
        group_id,
        COUNT(*) AS total_count,
        SUM(CASE WHEN status = ? THEN 1 ELSE 0 END) AS cancelled_count
      FROM ${AppConstants.tableAttendance}
      WHERE group_id IS NOT NULL
        AND group_id != ''
        AND date >= ?
        AND date < ?
      GROUP BY group_id
    ''', [AttendanceStatus.cancelled.label, start, nextDay]);

    final prepared = <String>{};
    final cancelled = <String>{};
    for (final row in rows) {
      final groupId = row['group_id'] as String?;
      if (groupId == null || groupId.isEmpty) continue;
      final total = (row['total_count'] as num?)?.toInt() ?? 0;
      final cancelledCount = (row['cancelled_count'] as num?)?.toInt() ?? 0;
      if (total <= 0) continue;
      if (cancelledCount == total) {
        cancelled.add(groupId);
      } else {
        prepared.add(groupId);
      }
    }
    return (preparedGroupIds: prepared, cancelledGroupIds: cancelled);
  }

  Future<List<AttendanceModel>> getByGroupAndDate(String groupId, DateTime date) async {
    final dateStr = _dateKey(date);
    final rows = await _db.query(
      AppConstants.tableAttendance,
      where: 'group_id = ? AND (date = ? OR date LIKE ?)',
      whereArgs: [groupId, dateStr, '$dateStr%'],
      orderBy: 'date DESC',
    );
    // ضمان استرجاع سجل واحد فقط لكل طالب مهما تكررت البيانات السابقة
    final map = <String, AttendanceModel>{};
    for (final row in rows) {
      final model = AttendanceModel.fromMap(row);
      if (!map.containsKey(model.studentId)) {
        map[model.studentId] = model;
      }
    }
    return map.values.toList();
  }

  Future<AttendanceModel?> getByStudentAndDate(String studentId, DateTime date) async {
    final dateStr = _dateKey(date);
    final rows = await _db.query(
      AppConstants.tableAttendance,
      where: 'student_id = ? AND (date = ? OR date LIKE ?)',
      whereArgs: [studentId, dateStr, '$dateStr%'],
      orderBy: 'date DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AttendanceModel.fromMap(rows.first);
  }

  Future<List<AttendanceModel>> getByStudent(String studentId) async {
    final rows = await _db.query(
      AppConstants.tableAttendance,
      where: 'student_id = ?',
      whereArgs: [studentId],
      orderBy: 'date DESC',
    );
    // ضمان عدم تكرار سجلات نفس اليوم للطالب في السجل التاريخي
    final map = <String, AttendanceModel>{};
    for (final row in rows) {
      final model = AttendanceModel.fromMap(row);
      final dayKey = _dateKey(model.date);
      if (!map.containsKey(dayKey)) {
        map[dayKey] = model;
      }
    }
    return map.values.toList();
  }

  Future<List<AttendanceModel>> getAbsentToday() async => getTodayAbsentees();

  Future<List<AttendanceModel>> getTodayAbsentees([DateTime? date]) async {
    final targetDate = date ?? DateTime.now();
    final dateStr = _dateKey(targetDate);
    final rows = await _db.query(
      AppConstants.tableAttendance,
      where: '(date = ? OR date LIKE ?) AND status = ?',
      whereArgs: [dateStr, '$dateStr%', AttendanceStatus.absent.label],
    );
    return rows.map(AttendanceModel.fromMap).toList();
  }

  Future<List<AttendanceModel>> getTodayExcused([DateTime? date]) async {
    final targetDate = date ?? DateTime.now();
    final dateStr = _dateKey(targetDate);
    final rows = await _db.query(
      AppConstants.tableAttendance,
      where: '(date = ? OR date LIKE ?) AND (status = ? OR status = ?)',
      whereArgs: [dateStr, '$dateStr%', AttendanceStatus.excused.label, 'معذور'],
    );
    return rows.map(AttendanceModel.fromMap).toList();
  }

  Future<List<AttendanceModel>> getByStudentAndMonth(
      String studentId, int month, int year) async {
    final start = '$year-${month.toString().padLeft(2, '0')}-01';
    final endMonth = month == 12 ? 1 : month + 1;
    final endYear = month == 12 ? year + 1 : year;
    final end = '$endYear-${endMonth.toString().padLeft(2, '0')}-01';

    final rows = await _db.rawQuery('''
      SELECT * FROM ${AppConstants.tableAttendance}
      WHERE student_id = ? AND date >= ? AND date < ?
      ORDER BY date DESC
    ''', [studentId, start, end]);

    final map = <String, AttendanceModel>{};
    for (final row in rows) {
      final model = AttendanceModel.fromMap(row);
      final dayKey = _dateKey(model.date);
      if (!map.containsKey(dayKey)) {
        map[dayKey] = model;
      }
    }
    return map.values.toList();
  }

  Future<List<AttendanceModel>> getByGroupAndMonth(String groupId, int month, int year) async {
    final start = '$year-${month.toString().padLeft(2, '0')}-01';
    final endMonth = month == 12 ? 1 : month + 1;
    final endYear = month == 12 ? year + 1 : year;
    final end = '$endYear-${endMonth.toString().padLeft(2, '0')}-01';

    final rows = await _db.rawQuery('''
      SELECT * FROM ${AppConstants.tableAttendance}
      WHERE group_id = ? AND date >= ? AND date < ?
      ORDER BY date DESC
    ''', [groupId, start, end]);

    final map = <String, AttendanceModel>{};
    for (final row in rows) {
      final model = AttendanceModel.fromMap(row);
      final key = '${model.studentId}_${_dateKey(model.date)}';
      if (!map.containsKey(key)) {
        map[key] = model;
      }
    }
    return map.values.toList();
  }

  Future<Map<String, int>> getAbsenceCountThisWeek() async {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final startStr = _dateKey(weekStart);

    final rows = await _db.rawQuery('''
      SELECT student_id, COUNT(DISTINCT SUBSTR(date, 1, 10)) as count
      FROM ${AppConstants.tableAttendance}
      WHERE date >= ? AND status = ?
      GROUP BY student_id
    ''', [startStr, AttendanceStatus.absent.label]);

    return {for (final r in rows) r['student_id'] as String: (r['count'] as num).toInt()};
  }

  Future<double> getGroupAttendanceRate(String groupId) async {
    final rows = await _db.rawQuery('''
      SELECT 
        COUNT(DISTINCT student_id || '_' || SUBSTR(date, 1, 10)) as total,
        COUNT(DISTINCT CASE WHEN status = '${AttendanceStatus.present.label}' THEN student_id || '_' || SUBSTR(date, 1, 10) ELSE NULL END) as present
      FROM ${AppConstants.tableAttendance}
      WHERE group_id = ?
    ''', [groupId]);
    if (rows.isEmpty) return 1.0;
    final total = (rows.first['total'] as num?)?.toInt() ?? 0;
    final present = (rows.first['present'] as num?)?.toInt() ?? 0;
    if (total == 0) return 1.0;
    return present / total;
  }

  /// إدخال أو تحديث سجل الحضور مع حماية صارمة تمنع إنشاء أكثر من سجل للطالب في نفس التاريخ
  Future<void> upsert(AttendanceModel record) async {
    final db = await _db.database;
    final dateStr = _dateKey(record.date);
    final normalizedDate = DateTime(record.date.year, record.date.month, record.date.day);
    final safeId = record.id.isNotEmpty ? record.id : AttendanceModel.generateId(record.studentId, normalizedDate);

    final normalizedRecord = record.copyWith(
      id: safeId,
      date: normalizedDate,
    );

    final existing = await db.query(
      AppConstants.tableAttendance,
      columns: ['id'],
      where: 'student_id = ? AND (date = ? OR date LIKE ?)',
      whereArgs: [record.studentId, dateStr, '$dateStr%'],
      limit: 1,
    );

    if (existing.isNotEmpty) {
      final existingId = existing.first['id'] as String;
      final updateRecord = normalizedRecord.copyWith(id: existingId);
      await db.update(
        AppConstants.tableAttendance,
        updateRecord.toMap(),
        where: 'id = ?',
        whereArgs: [existingId],
      );
    } else {
      await db.insert(
        AppConstants.tableAttendance,
        normalizedRecord.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  /// حفظ جماعي ذري محمي من التكرار والضغطات المزدوجة
  Future<void> upsertBatch(List<AttendanceModel> records) async {
    final db = await _db.database;
    await db.transaction((txn) async {
      for (final record in records) {
        final dateStr = _dateKey(record.date);
        final normalizedDate = DateTime(record.date.year, record.date.month, record.date.day);
        final safeId = record.id.isNotEmpty ? record.id : AttendanceModel.generateId(record.studentId, normalizedDate);

        final normalizedRecord = record.copyWith(
          id: safeId,
          date: normalizedDate,
        );

        final existing = await txn.query(
          AppConstants.tableAttendance,
          columns: ['id'],
          where: 'student_id = ? AND (date = ? OR date LIKE ?)',
          whereArgs: [record.studentId, dateStr, '$dateStr%'],
          limit: 1,
        );

        if (existing.isNotEmpty) {
          final existingId = existing.first['id'] as String;
          final updateRecord = normalizedRecord.copyWith(id: existingId);
          await txn.update(
            AppConstants.tableAttendance,
            updateRecord.toMap(),
            where: 'id = ?',
            whereArgs: [existingId],
          );
        } else {
          await txn.insert(
            AppConstants.tableAttendance,
            normalizedRecord.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<void> insert(AttendanceModel record) async {
    await upsert(record);
  }

  Future<void> update(AttendanceModel record) async {
    await upsert(record);
  }

  Future<List<Map<String, dynamic>>> getAttendanceSessionsSummary({String? groupId, int? month, int? year}) async {
    String whereClause = '1=1';
    final List<dynamic> whereArgs = [];

    if (groupId != null && groupId.isNotEmpty) {
      whereClause += ' AND group_id = ?';
      whereArgs.add(groupId);
    }
    if (year != null && month != null) {
      final start = '$year-${month.toString().padLeft(2, '0')}-01';
      final endMonth = month == 12 ? 1 : month + 1;
      final endYear = month == 12 ? year + 1 : year;
      final end = '$endYear-${endMonth.toString().padLeft(2, '0')}-01';
      whereClause += ' AND date >= ? AND date < ?';
      whereArgs.add(start);
      whereArgs.add(end);
    }

    final rows = await _db.rawQuery('''
      SELECT 
        SUBSTR(date, 1, 10) as date,
        group_id,
        COUNT(DISTINCT student_id) as total,
        COUNT(DISTINCT CASE WHEN status = '${AttendanceStatus.present.label}' THEN student_id ELSE NULL END) as present,
        COUNT(DISTINCT CASE WHEN status = '${AttendanceStatus.absent.label}' THEN student_id ELSE NULL END) as absent,
        COUNT(DISTINCT CASE WHEN status = '${AttendanceStatus.excused.label}' OR status = 'معذور' THEN student_id ELSE NULL END) as excused
      FROM ${AppConstants.tableAttendance}
      WHERE $whereClause
      GROUP BY SUBSTR(date, 1, 10), group_id
      ORDER BY date DESC
    ''', whereArgs);

    return rows;
  }

  /// استرجاع عدد مرات غياب الطلاب في مجموعة محددة باستعلام مجمع واحد
  Future<Map<String, int>> getAbsenceCountsByGroup(String groupId, {int minCount = 2}) async {
    final db = await _db.database;
    final rows = await db.rawQuery('''
      SELECT student_id, COUNT(*) as count 
      FROM ${AppConstants.tableAttendance} 
      WHERE group_id = ? AND status = ? 
      GROUP BY student_id 
      HAVING count >= ?
    ''', [groupId, AttendanceStatus.absent.label, minCount]);
    return {
      for (final r in rows)
        r['student_id'] as String: (r['count'] as num).toInt(),
    };
  }

  Future<int> countAbsentForStudent(String studentId, int month, int year) async {
    final records = await getByStudentAndMonth(studentId, month, year);
    return records.where((r) => r.isAbsent).length;
  }

  Future<int> countHomeworkNotDone(String studentId, int month, int year) async {
    final records = await getByStudentAndMonth(studentId, month, year);
    return records.where((r) => r.isPresent && !r.homeworkDone).length;
  }

  String _dateKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}
