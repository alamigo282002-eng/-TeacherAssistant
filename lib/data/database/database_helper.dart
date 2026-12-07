import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/app_logger.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  @visibleForTesting
  static void setMockDatabase(Database? db) {
    _database = db;
  }

  @visibleForTesting
  Future<void> createSchemaForTest(Database db) => _onCreate(db, AppConstants.dbVersion);

  @visibleForTesting
  Future<void> runMigrationsForTest(Database db) async {
    await _runSafeMigrations(db);
    await _stripLegacyProfileColumnsFallback(db);
    await _createIndexes(db);
  }

  @visibleForTesting
  Future<void> runOnUpgradeForTest(Database db, int oldVersion, int newVersion) =>
      _onUpgrade(db, oldVersion, newVersion);

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// تفريغ وحفظ كافة بيانات الـ WAL على ملف قاعدة البيانات الرئيسي فوراً
  Future<void> checkpoint() async {
    if (kIsWeb) return;
    try {
      final db = await database;
      await db.execute('PRAGMA wal_checkpoint(FULL)');
    } catch (_) {}
  }

  Future<Database> _initDatabase() async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
    }

    final String path;
    if (kIsWeb) {
      path = AppConstants.dbName;
    } else {
      final dbPath = await getDatabasesPath();
      path = join(dbPath, AppConstants.dbName);
    }

    return await openDatabase(
      path,
      version: AppConstants.dbVersion,
      onConfigure: (db) async {
        try {
          await db.execute('PRAGMA foreign_keys = ON');
          if (!kIsWeb) {
            await db.execute('PRAGMA journal_mode = WAL');
            await db.execute('PRAGMA synchronous = NORMAL');
          }
        } catch (_) {}
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: (db) async {
        await _runSafeMigrations(db);
        await _stripLegacyProfileColumnsFallback(db);
        await _createIndexes(db);
      },
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    await _runSafeMigrations(db);
    await _createIndexes(db);
  }

  /// فحص وجود جدول معين في قاعدة البيانات
  static Future<bool> tableExists(DatabaseExecutor db, String tableName) async {
    try {
      final res = await db.query(
        'sqlite_master',
        where: "type = 'table' AND name = ?",
        whereArgs: [tableName],
      );
      return res.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _tableExists(DatabaseExecutor db, String tableName) =>
      tableExists(db, tableName);

  /// حذف السجلات التابعة لطالب وفق ترتيب القيود المرجعية (leaf -> root)
  static Future<void> deleteStudentChildRecords(
    DatabaseExecutor db,
    String studentId,
  ) async {
    if (await tableExists(db, AppConstants.tablePaymentTransactions)) {
      await db.delete(
        AppConstants.tablePaymentTransactions,
        where: 'student_id = ?',
        whereArgs: [studentId],
      );
    }
    if (await tableExists(db, AppConstants.tablePayments)) {
      await db.delete(
        AppConstants.tablePayments,
        where: 'student_id = ?',
        whereArgs: [studentId],
      );
    }
    if (await tableExists(db, AppConstants.tableExamResults)) {
      await db.delete(
        AppConstants.tableExamResults,
        where: 'student_id = ?',
        whereArgs: [studentId],
      );
    }
    if (await tableExists(db, AppConstants.tableAttendance)) {
      await db.delete(
        AppConstants.tableAttendance,
        where: 'student_id = ?',
        whereArgs: [studentId],
      );
    }
  }

  /// حذف كافة السجلات التابعة لمجموعة وفق ترتيب القيود المرجعية (leaf -> root)
  static Future<void> deleteGroupChildRecords(
    DatabaseExecutor db,
    String groupId,
  ) async {
    final hasStudents = await tableExists(db, AppConstants.tableStudents);
    final studentIds = hasStudents
        ? (await db.query(
            AppConstants.tableStudents,
            columns: ['id'],
            where: 'group_id = ?',
            whereArgs: [groupId],
          ))
            .map((r) => r['id'] as String)
            .toList()
        : const <String>[];

    final studentPlaceholders = List.filled(studentIds.length, '?').join(', ');

    if (await tableExists(db, AppConstants.tablePaymentTransactions)) {
      if (await tableExists(db, AppConstants.tablePayments)) {
        await db.rawDelete(
          'DELETE FROM ${AppConstants.tablePaymentTransactions} '
          'WHERE payment_id IN (SELECT id FROM ${AppConstants.tablePayments} WHERE group_id = ?)',
          [groupId],
        );
      }
      if (studentIds.isNotEmpty) {
        await db.delete(
          AppConstants.tablePaymentTransactions,
          where: 'student_id IN ($studentPlaceholders)',
          whereArgs: studentIds,
        );
      }
    }

    if (await tableExists(db, AppConstants.tablePayments)) {
      await db.delete(AppConstants.tablePayments, where: 'group_id = ?', whereArgs: [groupId]);
      if (studentIds.isNotEmpty) {
        await db.delete(
          AppConstants.tablePayments,
          where: 'student_id IN ($studentPlaceholders)',
          whereArgs: studentIds,
        );
      }
    }

    if (await tableExists(db, AppConstants.tableExamResults)) {
      if (await tableExists(db, AppConstants.tableExams)) {
        await db.rawDelete(
          'DELETE FROM ${AppConstants.tableExamResults} '
          'WHERE exam_id IN (SELECT id FROM ${AppConstants.tableExams} WHERE group_id = ?)',
          [groupId],
        );
      }
      if (studentIds.isNotEmpty) {
        await db.delete(
          AppConstants.tableExamResults,
          where: 'student_id IN ($studentPlaceholders)',
          whereArgs: studentIds,
        );
      }
    }

    if (await tableExists(db, AppConstants.tableAttendance)) {
      await db.delete(AppConstants.tableAttendance, where: 'group_id = ?', whereArgs: [groupId]);
      if (studentIds.isNotEmpty) {
        await db.delete(
          AppConstants.tableAttendance,
          where: 'student_id IN ($studentPlaceholders)',
          whereArgs: studentIds,
        );
      }
    }

    if (await tableExists(db, AppConstants.tableExams)) {
      await db.delete(AppConstants.tableExams, where: 'group_id = ?', whereArgs: [groupId]);
    }

    if (hasStudents) {
      await db.delete(AppConstants.tableStudents, where: 'group_id = ?', whereArgs: [groupId]);
    }
  }

  /// جلب أسماء الأعمدة الموجودة في جدول معين لتجنب استعلامات ALTER TABLE الفاشلة
  static Future<Set<String>> _getTableColumns(DatabaseExecutor db, String tableName) async {
    try {
      final res = await db.rawQuery('PRAGMA table_info($tableName)');
      return res.map((r) => r['name'] as String).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  /// التحقق من وجود عمود داخل جدول معين بأمان
  static Future<bool> tableHasColumn(
    DatabaseExecutor db,
    String tableName,
    String columnName,
  ) async {
    final cols = await _getTableColumns(db, tableName);
    return cols.contains(columnName);
  }

  /// إضافة عمود بأمان بعد التحقق من عدم وجوده مسبقاً لمنع استثناءات SQLite البطيئة
  static Future<void> _addColumnIfNotExists(
    DatabaseExecutor db,
    String table,
    Set<String> existingColumns,
    String column,
    String definition,
  ) async {
    if (!existingColumns.contains(column)) {
      try {
        await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
        existingColumns.add(column);
      } catch (e) {
        AppLogger.w('Failed to add column $column to $table', tag: 'DatabaseHelper', error: e);
      }
    }
  }

  /// تنفيذ جميع عمليات ترحيل الأعمدة والجداول بأمان وبشكل فائق السرعة
  static Future<void> _runSafeMigrations(DatabaseExecutor db) async {
    // 1. ترحيل أعمدة جدول المجموعات
    if (await _tableExists(db, AppConstants.tableGroups)) {
      final cols = await _getTableColumns(db, AppConstants.tableGroups);
      await _addColumnIfNotExists(db, AppConstants.tableGroups, cols, 'session_price', 'REAL NOT NULL DEFAULT 0');
      await _addColumnIfNotExists(db, AppConstants.tableGroups, cols, 'whatsapp_link', "TEXT NOT NULL DEFAULT ''");
      await _addColumnIfNotExists(db, AppConstants.tableGroups, cols, 'online_platform', 'TEXT');
      await _addColumnIfNotExists(db, AppConstants.tableGroups, cols, 'online_meeting_url', 'TEXT');
      await _addColumnIfNotExists(db, AppConstants.tableGroups, cols, 'subject', "TEXT NOT NULL DEFAULT 'عام'");
      await _addColumnIfNotExists(db, AppConstants.tableGroups, cols, 'payment_mode', "TEXT NOT NULL DEFAULT 'monthly'");
      await _addColumnIfNotExists(db, AppConstants.tableGroups, cols, 'grade', "TEXT NOT NULL DEFAULT ''");
      await _addColumnIfNotExists(db, AppConstants.tableGroups, cols, 'color_value', 'INTEGER');
      await _addColumnIfNotExists(db, AppConstants.tableGroups, cols, 'notes', "TEXT NOT NULL DEFAULT ''");
    }

    // 2. ترحيل أعمدة جدول الحضور والمتابعة
    if (await _tableExists(db, AppConstants.tableAttendance)) {
      final cols = await _getTableColumns(db, AppConstants.tableAttendance);
      await _addColumnIfNotExists(db, AppConstants.tableAttendance, cols, 'recitation_points', 'REAL');
      await _addColumnIfNotExists(db, AppConstants.tableAttendance, cols, 'homework_status', "TEXT DEFAULT 'none'");
      await _addColumnIfNotExists(db, AppConstants.tableAttendance, cols, 'recitation_rating', "TEXT DEFAULT 'none'");
      await _addColumnIfNotExists(db, AppConstants.tableAttendance, cols, 'participation', "TEXT DEFAULT 'none'");
      await _addColumnIfNotExists(db, AppConstants.tableAttendance, cols, 'exam_score', 'REAL');
    }

    // 3. ترحيل أعمدة جدول الطلاب
    if (await _tableExists(db, AppConstants.tableStudents)) {
      final cols = await _getTableColumns(db, AppConstants.tableStudents);
      await _addColumnIfNotExists(db, AppConstants.tableStudents, cols, 'discount_amount', 'REAL NOT NULL DEFAULT 0');
      await _addColumnIfNotExists(db, AppConstants.tableStudents, cols, 'discount_type', "TEXT NOT NULL DEFAULT 'none'");
      await _addColumnIfNotExists(db, AppConstants.tableStudents, cols, 'discount_reason', "TEXT NOT NULL DEFAULT ''");
      await _addColumnIfNotExists(db, AppConstants.tableStudents, cols, 'sibling_id', 'TEXT');
      await _addColumnIfNotExists(db, AppConstants.tableStudents, cols, 'sibling_name', 'TEXT');
      await _addColumnIfNotExists(db, AppConstants.tableStudents, cols, 'special_note', "TEXT NOT NULL DEFAULT ''");
      await _addColumnIfNotExists(db, AppConstants.tableStudents, cols, 'payment_mode', "TEXT NOT NULL DEFAULT 'monthly'");
    }

    // 4. ترحيل جدول وأعمدة الملاحظات
    if (!await _tableExists(db, AppConstants.tableNotes)) {
      await db.execute('''
        CREATE TABLE ${AppConstants.tableNotes} (
          id TEXT PRIMARY KEY,
          type TEXT NOT NULL,
          target_id TEXT,
          content TEXT NOT NULL,
          color TEXT DEFAULT '#FEF3C7',
          is_pinned INTEGER NOT NULL DEFAULT 0,
          category TEXT DEFAULT 'general',
          reminder_enabled INTEGER NOT NULL DEFAULT 0,
          reminder_time TEXT,
          reminder_timing_type TEXT,
          reminder_group_id TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT
        )
      ''');

      if (await _tableExists(db, 'student_notes')) {
        try {
          await db.execute('''
            INSERT INTO ${AppConstants.tableNotes} (id, type, target_id, content, created_at, updated_at)
            SELECT id, 'student', student_id, content, created_at, updated_at FROM student_notes
          ''');
          await db.execute('DROP TABLE student_notes');
        } catch (e) {
          AppLogger.w('Failed to migrate old student_notes table', tag: 'DatabaseHelper', error: e);
        }
      }
    } else {
      final cols = await _getTableColumns(db, AppConstants.tableNotes);
      await _addColumnIfNotExists(db, AppConstants.tableNotes, cols, 'is_pinned', 'INTEGER NOT NULL DEFAULT 0');
      await _addColumnIfNotExists(db, AppConstants.tableNotes, cols, 'color', "TEXT DEFAULT '#FEF3C7'");
      await _addColumnIfNotExists(db, AppConstants.tableNotes, cols, 'category', "TEXT DEFAULT 'general'");
      await _addColumnIfNotExists(db, AppConstants.tableNotes, cols, 'reminder_enabled', 'INTEGER NOT NULL DEFAULT 0');
      await _addColumnIfNotExists(db, AppConstants.tableNotes, cols, 'reminder_time', 'TEXT');
      await _addColumnIfNotExists(db, AppConstants.tableNotes, cols, 'reminder_timing_type', 'TEXT');
      await _addColumnIfNotExists(db, AppConstants.tableNotes, cols, 'reminder_group_id', 'TEXT');
    }

    // 5. ترحيل أعمدة قفل التطبيق
    if (await _tableExists(db, AppConstants.tableAppLock)) {
      final cols = await _getTableColumns(db, AppConstants.tableAppLock);
      await _addColumnIfNotExists(db, AppConstants.tableAppLock, cols, 'use_biometric', 'INTEGER NOT NULL DEFAULT 0');
      await _addColumnIfNotExists(db, AppConstants.tableAppLock, cols, 'security_question', 'TEXT');
      await _addColumnIfNotExists(db, AppConstants.tableAppLock, cols, 'security_answer', 'TEXT');
      await _addColumnIfNotExists(db, AppConstants.tableAppLock, cols, 'salt', 'TEXT');
      await _addColumnIfNotExists(db, AppConstants.tableAppLock, cols, 'security_answer_hash', 'TEXT');
    }

    // 6. التحقق من وجود جدول سجل النشاطات
    if (!await _tableExists(db, AppConstants.tableActivityLogs)) {
      await db.execute('''
        CREATE TABLE ${AppConstants.tableActivityLogs} (
          id TEXT PRIMARY KEY,
          action_type TEXT NOT NULL,
          title TEXT NOT NULL,
          description TEXT NOT NULL,
          entity_id TEXT,
          entity_type TEXT,
          extra_data TEXT,
          created_at TEXT NOT NULL
        )
      ''');
    }

    // 7. التحقق من وجود جدول المعاملات المالية
    if (!await _tableExists(db, AppConstants.tablePaymentTransactions)) {
      await db.execute('''
        CREATE TABLE ${AppConstants.tablePaymentTransactions} (
          id TEXT PRIMARY KEY,
          payment_id TEXT NOT NULL,
          student_id TEXT NOT NULL,
          amount REAL NOT NULL,
          date TEXT NOT NULL,
          session_date TEXT,
          payment_method TEXT NOT NULL DEFAULT 'cash',
          note TEXT NOT NULL DEFAULT '',
          created_at TEXT NOT NULL,
          FOREIGN KEY (payment_id) REFERENCES ${AppConstants.tablePayments}(id),
          FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id)
        )
      ''');
    } else {
      final cols = await _getTableColumns(db, AppConstants.tablePaymentTransactions);
      await _addColumnIfNotExists(
        db,
        AppConstants.tablePaymentTransactions,
        cols,
        'session_date',
        'TEXT',
      );
    }

    // 8. التحقق من وجود جدول سلة المهملات الموحدة (Trash)
    if (!await _tableExists(db, AppConstants.tableTrash)) {
      await db.execute('''
        CREATE TABLE ${AppConstants.tableTrash} (
          id TEXT PRIMARY KEY,
          entity_type TEXT NOT NULL,
          entity_id TEXT NOT NULL,
          title TEXT NOT NULL,
          subtitle TEXT DEFAULT '',
          data_json TEXT NOT NULL,
          deleted_at TEXT NOT NULL
        )
      ''');
    }

    // 9. التحقق من وجود جدول تصنيفات المصروفات المخصصة
    if (!await _tableExists(db, AppConstants.tableExpenseCategories)) {
      await db.execute('''
        CREATE TABLE ${AppConstants.tableExpenseCategories} (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT UNIQUE NOT NULL,
          created_at TEXT
        )
      ''');
    }

    // 10. تنظيف تلقائي للعناصر في سلة المهملات التي تجاوزت 30 يوماً
    if (await _tableExists(db, AppConstants.tableTrash)) {
      try {
        final cutoff = DateTime.now().subtract(const Duration(days: 30)).toIso8601String();
        await db.execute('DELETE FROM ${AppConstants.tableTrash} WHERE deleted_at < ?', [cutoff]);
      } catch (e) {
        AppLogger.w('Failed to auto purge expired trash items', tag: 'DatabaseHelper', error: e);
      }
    }

    // 10. إسقاط الفهارس والجداول المهجورة (السحابة / البروفايلات / الإشعارات / الأخبار / النسخ التلقائي)
    const legacyIndexes = [
      'idx_news_pinned_published',
      'idx_profiles_current',
      'idx_groups_profile',
      'idx_students_profile',
      'idx_notes_profile',
      'idx_trash_profile_deleted',
      'idx_notifications_status',
      'idx_notifications_scheduled_time',
      'idx_notifications_type',
      'idx_notifications_related_entity',
      'idx_smart_alert_student',
    ];
    for (final idx in legacyIndexes) {
      try {
        await db.execute('DROP INDEX IF EXISTS $idx');
      } catch (_) {}
    }

    const legacyTables = [
      'smart_alert_states',
      'notifications',
      'news_items',
      'announcements',
      'auto_backup',
      'profiles',
    ];
    for (final table in legacyTables) {
      try {
        await db.execute('DROP TABLE IF EXISTS $table');
      } catch (e) {
        AppLogger.w('Failed to drop legacy table $table', tag: 'DatabaseHelper', error: e);
      }
    }

    // محاولة حذف عمود profile_id مباشرة على SQLite >= 3.35.0
    for (final table in [
      AppConstants.tableGroups,
      AppConstants.tableStudents,
      AppConstants.tableNotes,
      AppConstants.tableTrash,
    ]) {
      if (await _tableExists(db, table)) {
        final cols = await _getTableColumns(db, table);
        if (cols.contains('profile_id')) {
          try {
            await db.execute('ALTER TABLE $table DROP COLUMN profile_id');
          } catch (_) {
            // على إصدارات SQLite الأقدم سيتم التنظيف في _stripLegacyProfileColumnsFallback عند الفتح
          }
        }
      }
    }

    // 11. تدقيق وتأمين جدول الحضور والغياب ودمج السجلات المكررة القديمة بأمان وتطبيق القيد الفريد
    if (await _tableExists(db, AppConstants.tableAttendance)) {
      await _reconcileAttendanceDuplicates(db);
    }

    // 12. جدول المصروفات (Expenses)
    if (!await _tableExists(db, AppConstants.tableExpenses)) {
      await db.execute('''
        CREATE TABLE ${AppConstants.tableExpenses} (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          amount REAL NOT NULL,
          category TEXT NOT NULL DEFAULT 'other',
          group_id TEXT,
          group_name TEXT,
          date TEXT NOT NULL,
          notes TEXT NOT NULL DEFAULT '',
          created_at TEXT NOT NULL
        )
      ''');
    }

    // 13. جدول الامتحانات المجهّزة من ملفات PDF (محتوى الامتحان كاملاً JSON)
    if (!await _tableExists(db, AppConstants.tablePdfExams)) {
      await db.execute('''
        CREATE TABLE ${AppConstants.tablePdfExams} (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL DEFAULT '',
          subject TEXT NOT NULL DEFAULT '',
          grade TEXT NOT NULL DEFAULT '',
          exam_date TEXT NOT NULL DEFAULT '',
          question_count INTEGER NOT NULL DEFAULT 0,
          data TEXT NOT NULL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
    }

    // تأكيد إنشاء كافة الفهارس
    await _createIndexes(db);
  }

  /// خطة بديلة لإزالة عمود profile_id على إصدارات SQLite الأقدم من 3.35.0
  static Future<void> _stripLegacyProfileColumnsFallback(Database db) async {
    final tablesToClean = <String>[];
    for (final table in [
      AppConstants.tableTrash,
      AppConstants.tableNotes,
      AppConstants.tableStudents,
      AppConstants.tableGroups,
    ]) {
      if (await _tableExists(db, table)) {
        final cols = await _getTableColumns(db, table);
        if (cols.contains('profile_id')) {
          tablesToClean.add(table);
        }
      }
    }
    if (tablesToClean.isEmpty) return;

    try {
      await db.execute('PRAGMA foreign_keys = OFF');
      await db.transaction((txn) async {
        for (final table in tablesToClean) {
          if (table == AppConstants.tableTrash) {
            await txn.execute('DROP TABLE IF EXISTS ${table}_v3_tmp');
            await txn.execute('''
              CREATE TABLE ${table}_v3_tmp (
                id TEXT PRIMARY KEY,
                entity_type TEXT NOT NULL,
                entity_id TEXT NOT NULL,
                title TEXT NOT NULL,
                subtitle TEXT DEFAULT '',
                data_json TEXT NOT NULL,
                deleted_at TEXT NOT NULL
              )
            ''');
            await txn.execute('''
              INSERT INTO ${table}_v3_tmp (id, entity_type, entity_id, title, subtitle, data_json, deleted_at)
              SELECT id, entity_type, entity_id, title, subtitle, data_json, deleted_at FROM $table
            ''');
            await txn.execute('DROP TABLE $table');
            await txn.execute('ALTER TABLE ${table}_v3_tmp RENAME TO $table');
          } else if (table == AppConstants.tableNotes) {
            await txn.execute('DROP TABLE IF EXISTS ${table}_v3_tmp');
            await txn.execute('''
              CREATE TABLE ${table}_v3_tmp (
                id TEXT PRIMARY KEY,
                type TEXT NOT NULL,
                target_id TEXT,
                content TEXT NOT NULL,
                color TEXT DEFAULT '#FEF3C7',
                is_pinned INTEGER NOT NULL DEFAULT 0,
                category TEXT DEFAULT 'general',
                reminder_enabled INTEGER NOT NULL DEFAULT 0,
                reminder_time TEXT,
                reminder_timing_type TEXT,
                reminder_group_id TEXT,
                created_at TEXT NOT NULL,
                updated_at TEXT
              )
            ''');
            await txn.execute('''
              INSERT INTO ${table}_v3_tmp (
                id, type, target_id, content, color, is_pinned, category,
                reminder_enabled, reminder_time, reminder_timing_type, reminder_group_id,
                created_at, updated_at
              )
              SELECT
                id, type, target_id, content, color, is_pinned, category,
                reminder_enabled, reminder_time, reminder_timing_type, reminder_group_id,
                created_at, updated_at
              FROM $table
            ''');
            await txn.execute('DROP TABLE $table');
            await txn.execute('ALTER TABLE ${table}_v3_tmp RENAME TO $table');
          } else if (table == AppConstants.tableStudents) {
            await txn.execute('DROP TABLE IF EXISTS ${table}_v3_tmp');
            await txn.execute('''
              CREATE TABLE ${table}_v3_tmp (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                phone TEXT NOT NULL DEFAULT '',
                parent_phone TEXT NOT NULL DEFAULT '',
                level INTEGER NOT NULL DEFAULT 5,
                group_id TEXT NOT NULL,
                notes TEXT NOT NULL DEFAULT '',
                points INTEGER NOT NULL DEFAULT 0,
                status TEXT NOT NULL DEFAULT 'نشط',
                discount_amount REAL NOT NULL DEFAULT 0,
                discount_type TEXT NOT NULL DEFAULT 'none',
                discount_reason TEXT NOT NULL DEFAULT '',
                sibling_id TEXT,
                sibling_name TEXT,
                special_note TEXT NOT NULL DEFAULT '',
                payment_mode TEXT NOT NULL DEFAULT 'monthly',
                created_at TEXT NOT NULL,
                FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id)
              )
            ''');
            await txn.execute('''
              INSERT INTO ${table}_v3_tmp (
                id, name, phone, parent_phone, level, group_id, notes, points, status,
                discount_amount, discount_type, discount_reason, sibling_id, sibling_name,
                special_note, payment_mode, created_at
              )
              SELECT
                id, name, phone, parent_phone, level, group_id, notes, points, status,
                discount_amount, discount_type, discount_reason, sibling_id, sibling_name,
                special_note, payment_mode, created_at
              FROM $table
            ''');
            await txn.execute('DROP TABLE $table');
            await txn.execute('ALTER TABLE ${table}_v3_tmp RENAME TO $table');
          } else if (table == AppConstants.tableGroups) {
            await txn.execute('DROP TABLE IF EXISTS ${table}_v3_tmp');
            await txn.execute('''
              CREATE TABLE ${table}_v3_tmp (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                type TEXT NOT NULL,
                subject TEXT NOT NULL,
                days TEXT NOT NULL DEFAULT '[]',
                monthly_price REAL NOT NULL DEFAULT 0,
                session_price REAL NOT NULL DEFAULT 0,
                payment_mode TEXT NOT NULL DEFAULT 'monthly',
                whatsapp_link TEXT NOT NULL DEFAULT '',
                online_platform TEXT,
                online_meeting_url TEXT,
                status TEXT NOT NULL DEFAULT 'نشطة',
                grade TEXT NOT NULL DEFAULT '',
                color_value INTEGER,
                notes TEXT NOT NULL DEFAULT '',
                created_at TEXT NOT NULL
              )
            ''');
            await txn.execute('''
              INSERT INTO ${table}_v3_tmp (
                id, name, type, subject, days, monthly_price, session_price,
                payment_mode, whatsapp_link, online_platform, online_meeting_url,
                status, grade, color_value, notes, created_at
              )
              SELECT
                id, name, type, subject, days, monthly_price, session_price,
                payment_mode, whatsapp_link, online_platform, online_meeting_url,
                status, grade, color_value, notes, created_at
              FROM $table
            ''');
            await txn.execute('DROP TABLE $table');
            await txn.execute('ALTER TABLE ${table}_v3_tmp RENAME TO $table');
          }
        }
      });
    } catch (e) {
      AppLogger.w('Failed fallback rebuild removing profile_id', tag: 'DatabaseHelper', error: e);
    } finally {
      try {
        await db.execute('PRAGMA foreign_keys = ON');
      } catch (_) {}
    }
  }

  /// فحص ودمج أي سجلات حضور قديمة مكررة لنفس الطالب في نفس التاريخ بأمان تام دون حذف بيانات المستخدم
  static Future<void> _reconcileAttendanceDuplicates(DatabaseExecutor db) async {
    try {
      // 1. البحث عن أي مجموعات مكررة لنفس الطالب في نفس اليوم (YYYY-MM-DD)
      final duplicates = await db.rawQuery('''
        SELECT student_id, SUBSTR(date, 1, 10) as day_date, COUNT(*) as cnt
        FROM ${AppConstants.tableAttendance}
        GROUP BY student_id, SUBSTR(date, 1, 10)
        HAVING cnt > 1
      ''');

      for (final dup in duplicates) {
        final studentId = dup['student_id'] as String;
        final dayDate = dup['day_date'] as String;

        // جلب كافة السجلات المتضاربة لهذا الطالب في هذا اليوم
        final rows = await db.rawQuery('''
          SELECT * FROM ${AppConstants.tableAttendance}
          WHERE student_id = ? AND (date = ? OR date LIKE ?)
          ORDER BY 
            (CASE WHEN note IS NOT NULL AND note != '' THEN 3 ELSE 0 END) +
            (CASE WHEN recitation_rating IS NOT NULL AND recitation_rating != 'none' THEN 2 ELSE 0 END) +
            (CASE WHEN recitation_points IS NOT NULL THEN 2 ELSE 0 END) +
            (CASE WHEN exam_score IS NOT NULL THEN 2 ELSE 0 END) +
            (CASE WHEN homework_done = 1 OR homework_status = 'done' THEN 1 ELSE 0 END) DESC
        ''', [studentId, dayDate, '$dayDate%']);

        if (rows.length <= 1) continue;

        // دمج البيانات في السجل الأغنى (الرئيسي)
        final primary = Map<String, dynamic>.from(rows.first);
        final otherIds = <String>[];
        final combinedNotes = <String>[];

        final primaryNote = (primary['note'] as String? ?? '').trim();
        if (primaryNote.isNotEmpty) {
          combinedNotes.add(primaryNote);
        }

        for (int i = 1; i < rows.length; i++) {
          final row = rows[i];
          final rowId = row['id'] as String;
          otherIds.add(rowId);

          // دمج الملاحظات
          final rowNote = (row['note'] as String? ?? '').trim();
          if (rowNote.isNotEmpty && !combinedNotes.contains(rowNote)) {
            combinedNotes.add(rowNote);
          }

          // دمج الواجب
          final isHwDone = (row['homework_done'] as int? ?? 0) == 1 || row['homework_status'] == 'done';
          if (isHwDone && (primary['homework_done'] as int? ?? 0) == 0) {
            primary['homework_done'] = 1;
            primary['homework_status'] = 'done';
          }

          // دمج التسميع
          final recRating = row['recitation_rating'] as String? ?? 'none';
          if (recRating != 'none' && (primary['recitation_rating'] == null || primary['recitation_rating'] == 'none')) {
            primary['recitation_rating'] = recRating;
          }
          if (row['recitation_points'] != null && primary['recitation_points'] == null) {
            primary['recitation_points'] = row['recitation_points'];
          }

          // دمج التفاعل
          final part = row['participation'] as String? ?? 'none';
          if (part != 'none' && (primary['participation'] == null || primary['participation'] == 'none')) {
            primary['participation'] = part;
          }

          // دمج نتيجة الاختبار
          if (row['exam_score'] != null && primary['exam_score'] == null) {
            primary['exam_score'] = row['exam_score'];
          }

          // دمج الحالة إذا كان السجل الثانوي يحمل حالة غير افتراضية
          final rowStatus = row['status'] as String? ?? '';
          if (primary['status'] == 'حاضر' && (rowStatus == 'تخطي' || rowStatus == 'معذور')) {
            primary['status'] = rowStatus;
          }
        }

        // تحديث السجل المدمج بالملاحظات والتاريخ المعياري YYYY-MM-DD
        primary['note'] = combinedNotes.join(' | ');
        primary['date'] = dayDate;

        // حذف السجلات الزائدة أولاً
        for (final id in otherIds) {
          await db.delete(AppConstants.tableAttendance, where: 'id = ?', whereArgs: [id]);
        }

        // تحديث السجل الأساسي بالبيانات المدمجة
        await db.update(
          AppConstants.tableAttendance,
          primary,
          where: 'id = ?',
          whereArgs: [primary['id']],
        );
      }

      // توحيد صيغة التواريخ لجميع السجلات إلى YYYY-MM-DD
      await db.execute('''
        UPDATE ${AppConstants.tableAttendance}
        SET date = SUBSTR(date, 1, 10)
        WHERE length(date) > 10
      ''');
    } catch (e) {
      AppLogger.w('Failed during attendance deduplication reconciliation', tag: 'DatabaseHelper', error: e);
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE ${AppConstants.tableTrash} (
        id TEXT PRIMARY KEY,
        entity_type TEXT NOT NULL,
        entity_id TEXT NOT NULL,
        title TEXT NOT NULL,
        subtitle TEXT DEFAULT '',
        data_json TEXT NOT NULL,
        deleted_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableGroups} (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        subject TEXT NOT NULL,
        days TEXT NOT NULL DEFAULT '[]',
        monthly_price REAL NOT NULL DEFAULT 0,
        session_price REAL NOT NULL DEFAULT 0,
        payment_mode TEXT NOT NULL DEFAULT 'monthly',
        whatsapp_link TEXT NOT NULL DEFAULT '',
        online_platform TEXT,
        online_meeting_url TEXT,
        status TEXT NOT NULL DEFAULT 'نشطة',
        grade TEXT NOT NULL DEFAULT '',
        color_value INTEGER,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableStudents} (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        parent_phone TEXT NOT NULL DEFAULT '',
        level INTEGER NOT NULL DEFAULT 5,
        group_id TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        points INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'نشط',
        discount_amount REAL NOT NULL DEFAULT 0,
        discount_type TEXT NOT NULL DEFAULT 'none',
        discount_reason TEXT NOT NULL DEFAULT '',
        sibling_id TEXT,
        sibling_name TEXT,
        special_note TEXT NOT NULL DEFAULT '',
        payment_mode TEXT NOT NULL DEFAULT 'monthly',
        created_at TEXT NOT NULL,
        FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableAttendance} (
        id TEXT PRIMARY KEY,
        student_id TEXT NOT NULL,
        group_id TEXT NOT NULL,
        date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'حاضر',
        homework_done INTEGER NOT NULL DEFAULT 0,
        homework_status TEXT NOT NULL DEFAULT 'none',
        recitation_rating TEXT NOT NULL DEFAULT 'none',
        recitation_points REAL,
        participation TEXT NOT NULL DEFAULT 'none',
        exam_score REAL,
        note TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id),
        FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id),
        UNIQUE(student_id, date)
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableExams} (
        id TEXT PRIMARY KEY,
        group_id TEXT NOT NULL,
        name TEXT NOT NULL,
        total_marks REAL NOT NULL,
        date TEXT NOT NULL,
        FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableExamResults} (
        id TEXT PRIMARY KEY,
        exam_id TEXT NOT NULL,
        student_id TEXT NOT NULL,
        marks REAL,
        FOREIGN KEY (exam_id) REFERENCES ${AppConstants.tableExams}(id),
        FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tablePayments} (
        id TEXT PRIMARY KEY,
        student_id TEXT NOT NULL,
        group_id TEXT NOT NULL,
        month INTEGER NOT NULL,
        year INTEGER NOT NULL,
        amount REAL NOT NULL DEFAULT 0,
        total_due REAL NOT NULL DEFAULT 0,
        type TEXT NOT NULL DEFAULT 'لم يدفع',
        date TEXT NOT NULL,
        FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id),
        FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tablePaymentTransactions} (
        id TEXT PRIMARY KEY,
        payment_id TEXT NOT NULL,
        student_id TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        session_date TEXT,
        payment_method TEXT NOT NULL DEFAULT 'cash',
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (payment_id) REFERENCES ${AppConstants.tablePayments}(id),
        FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableNotes} (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        target_id TEXT,
        content TEXT NOT NULL,
        color TEXT DEFAULT '#FEF3C7',
        is_pinned INTEGER NOT NULL DEFAULT 0,
        category TEXT DEFAULT 'general',
        reminder_enabled INTEGER NOT NULL DEFAULT 0,
        reminder_time TEXT,
        reminder_timing_type TEXT,
        reminder_group_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableAppLock} (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        is_locked INTEGER NOT NULL DEFAULT 0,
        lock_type TEXT NOT NULL DEFAULT 'pin',
        pin_hash TEXT,
        salt TEXT,
        use_biometric INTEGER NOT NULL DEFAULT 0,
        security_question TEXT,
        security_answer TEXT,
        security_answer_hash TEXT,
        last_unlocked TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableActivityLogs} (
        id TEXT PRIMARY KEY,
        action_type TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        entity_id TEXT,
        entity_type TEXT,
        extra_data TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableExpenses} (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL DEFAULT 'other',
        group_id TEXT,
        group_name TEXT,
        date TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tableExpenseCategories} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT UNIQUE NOT NULL,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE ${AppConstants.tablePdfExams} (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL DEFAULT '',
        subject TEXT NOT NULL DEFAULT '',
        grade TEXT NOT NULL DEFAULT '',
        exam_date TEXT NOT NULL DEFAULT '',
        question_count INTEGER NOT NULL DEFAULT 0,
        data TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Create all database indexes for optimal query speed
    await _createIndexes(db);
  }

  /// إنشاء الفهارس الشاملة لتحسين سرعة الاستعلامات ومنع مسح الجداول الكامل (Full Table Scans)
  static Future<void> _createIndexes(DatabaseExecutor db) async {
    final indexes = <String>[
      // 1. فهارس جدول الطلاب (Students)
      'CREATE INDEX IF NOT EXISTS idx_students_group_status ON ${AppConstants.tableStudents} (group_id, status)',
      'CREATE INDEX IF NOT EXISTS idx_students_status_points ON ${AppConstants.tableStudents} (status, points DESC)',
      'CREATE INDEX IF NOT EXISTS idx_students_status ON ${AppConstants.tableStudents} (status)',
      'CREATE INDEX IF NOT EXISTS idx_students_name ON ${AppConstants.tableStudents} (name)',

      // 2. فهارس جدول الحضور والغياب والمتابعة (Attendance)
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_attendance_student_date_unique ON ${AppConstants.tableAttendance} (student_id, date)',
      'CREATE INDEX IF NOT EXISTS idx_attendance_group_date ON ${AppConstants.tableAttendance} (group_id, date)',
      'CREATE INDEX IF NOT EXISTS idx_attendance_student_date ON ${AppConstants.tableAttendance} (student_id, date DESC)',
      'CREATE INDEX IF NOT EXISTS idx_attendance_date ON ${AppConstants.tableAttendance} (date)',

      // 3. فهارس جدول الامتحانات والنتائج (Exams & Results)
      'CREATE INDEX IF NOT EXISTS idx_exams_group_date ON ${AppConstants.tableExams} (group_id, date DESC)',
      'CREATE INDEX IF NOT EXISTS idx_exam_results_exam ON ${AppConstants.tableExamResults} (exam_id)',
      'CREATE INDEX IF NOT EXISTS idx_exam_results_student ON ${AppConstants.tableExamResults} (student_id)',
      'CREATE INDEX IF NOT EXISTS idx_exam_results_exam_student ON ${AppConstants.tableExamResults} (exam_id, student_id)',

      // 4. فهارس جدول الاشتراكات والمدفوعات (Payments & Transactions)
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_payments_unique_student_group_month_year ON ${AppConstants.tablePayments} (student_id, group_id, month, year)',
      'CREATE INDEX IF NOT EXISTS idx_payments_group_month_year ON ${AppConstants.tablePayments} (group_id, month, year)',
      'CREATE INDEX IF NOT EXISTS idx_payments_student_month_year ON ${AppConstants.tablePayments} (student_id, month, year)',
      'CREATE INDEX IF NOT EXISTS idx_payments_month_year ON ${AppConstants.tablePayments} (month, year)',
      'CREATE INDEX IF NOT EXISTS idx_payment_trans_payment ON ${AppConstants.tablePaymentTransactions} (payment_id)',
      'CREATE INDEX IF NOT EXISTS idx_payment_trans_student ON ${AppConstants.tablePaymentTransactions} (student_id, date DESC)',
      'CREATE INDEX IF NOT EXISTS idx_payment_trans_payment_session ON ${AppConstants.tablePaymentTransactions} (payment_id, session_date)',
      'CREATE INDEX IF NOT EXISTS idx_payment_trans_student_session ON ${AppConstants.tablePaymentTransactions} (student_id, session_date)',
      'CREATE INDEX IF NOT EXISTS idx_payment_trans_date ON ${AppConstants.tablePaymentTransactions} (date DESC)',

      // 5. فهارس جدول المجموعات (Groups)
      'CREATE INDEX IF NOT EXISTS idx_groups_status ON ${AppConstants.tableGroups} (status)',

      // 6. فهارس جدول الملاحظات (Notes)
      'CREATE INDEX IF NOT EXISTS idx_notes_target ON ${AppConstants.tableNotes} (type, target_id)',
      'CREATE INDEX IF NOT EXISTS idx_notes_pinned_created ON ${AppConstants.tableNotes} (is_pinned DESC, created_at DESC)',

      // 7. فهارس سجل النشاطات (Activity Logs)
      'CREATE INDEX IF NOT EXISTS idx_activity_logs_created ON ${AppConstants.tableActivityLogs} (created_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_activity_logs_entity ON ${AppConstants.tableActivityLogs} (entity_type, entity_id)',

      // 8. فهارس سلة المهملات (Trash)
      'CREATE INDEX IF NOT EXISTS idx_trash_deleted ON ${AppConstants.tableTrash} (deleted_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_trash_type ON ${AppConstants.tableTrash} (entity_type)',

      // 9. فهارس جدول المصروفات وتصنيفاتها (Expenses & Categories)
      'CREATE INDEX IF NOT EXISTS idx_expenses_date ON ${AppConstants.tableExpenses} (date DESC)',
      'CREATE INDEX IF NOT EXISTS idx_expenses_category ON ${AppConstants.tableExpenses} (category)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_expense_categories_name ON ${AppConstants.tableExpenseCategories} (name)',

      // 10. فهرس امتحانات PDF
      'CREATE INDEX IF NOT EXISTS idx_pdf_exams_updated ON ${AppConstants.tablePdfExams} (updated_at DESC)',
    ];

    for (final sql in indexes) {
      try {
        await db.execute(sql);
      } catch (_) {}
    }
  }

  // --- CRUD helpers ---

  Future<int> insert(
    String table,
    Map<String, dynamic> data, {
    ConflictAlgorithm conflictAlgorithm = ConflictAlgorithm.replace,
  }) async {
    final db = await database;
    return await db.insert(table, data, conflictAlgorithm: conflictAlgorithm);
  }

  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final db = await database;
    return await db.query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: limit,
      offset: offset,
    );
  }

  Future<Map<String, dynamic>?> queryById(String table, String id) async {
    final db = await database;
    final results = await db.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
    return results.isNotEmpty ? results.first : null;
  }

  Future<int> update(String table, Map<String, dynamic> data, String id) async {
    final db = await database;
    return await db.update(table, data, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> delete(String table, String id) async {
    final db = await database;
    return await db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> rawUpdate(String sql, [List<dynamic>? arguments]) async {
    final db = await database;
    return await db.rawUpdate(sql, arguments);
  }

  Future<List<Map<String, dynamic>>> rawQuery(String sql, [List<dynamic>? arguments]) async {
    final db = await database;
    return await db.rawQuery(sql, arguments);
  }

  // --- Backup Export / Import (DB v5 — all user tables excluding app_lock) ---

  /// ترتيب إدراج الجداول من الآباء إلى الأبناء حفاظًا على قيود المفاتيح الأجنبية (FK).
  static const List<String> backupTableInsertOrder = <String>[
    AppConstants.tableGroups,
    AppConstants.tableStudents,
    AppConstants.tableAttendance,
    AppConstants.tableExams,
    AppConstants.tablePayments,
    AppConstants.tableNotes,
    AppConstants.tableActivityLogs,
    AppConstants.tableExpenses,
    AppConstants.tableExpenseCategories,
    AppConstants.tablePdfExams,
    AppConstants.tableTrash,
    AppConstants.tableExamResults,
    AppConstants.tablePaymentTransactions,
  ];

  /// تصدير لقطة متسقة لجميع جداول بيانات المستخدم (باستثناء `app_lock` افتراضيًا).
  Future<Map<String, List<Map<String, dynamic>>>> exportAll({
    bool includeAppLock = false,
  }) async {
    await checkpoint();
    final db = await database;
    final tables = <String>[
      ...backupTableInsertOrder,
      if (includeAppLock) AppConstants.tableAppLock,
    ];

    final result = <String, List<Map<String, dynamic>>>{};
    await db.transaction((txn) async {
      for (final table in tables) {
        if (!await tableExists(txn, table)) {
          result[table] = <Map<String, dynamic>>[];
          continue;
        }
        final rows = await txn.query(table);
        result[table] = rows
            .map((row) => Map<String, dynamic>.from(row))
            .toList(growable: false);
      }
    });
    return result;
  }

  /// استيراد ذري كامل داخل معاملة SQLite واحدة (يرتد بالكامل تلقائيًا عند أي خطأ).
  /// يحافظ على `app_lock` افتراضيًا لمنع قفل الجهاز الحالي برمز منسي (`ARCH-04`).
  Future<Map<String, int>> importAll(
    Map<String, dynamic> tablesData, {
    bool includeAppLock = false,
  }) async {
    final insertTables = <String>[
      ...backupTableInsertOrder,
      if (includeAppLock) AppConstants.tableAppLock,
    ];
    final deleteTables = insertTables.reversed.toList(growable: false);

    // التحقق الأولي من بنية البيانات قبل فتح المعاملة
    final normalized = <String, List<Map<String, dynamic>>>{};
    for (final table in insertTables) {
      final rawList = tablesData[table];
      if (rawList == null) {
        normalized[table] = const <Map<String, dynamic>>[];
        continue;
      }
      if (rawList is! List) {
        throw FormatException('بنية جدول $table في النسخة غير صالحة');
      }
      final parsedRows = <Map<String, dynamic>>[];
      for (final item in rawList) {
        if (item is! Map) {
          throw FormatException('أحد صفوف جدول $table غير صالح');
        }
        parsedRows.add(Map<String, dynamic>.from(item));
      }
      normalized[table] = parsedRows;
    }

    final db = await database;
    final insertedCounts = <String, int>{};

    await db.transaction((txn) async {
      for (final table in deleteTables) {
        if (await tableExists(txn, table)) {
          await txn.delete(table);
        }
      }

      for (final table in insertTables) {
        if (!await tableExists(txn, table)) {
          insertedCounts[table] = 0;
          continue;
        }
        final infoRows = await txn.rawQuery('PRAGMA table_info($table)');
        final validColumns = infoRows
            .map((r) => r['name'] as String?)
            .whereType<String>()
            .toSet();

        final rows = normalized[table] ?? const <Map<String, dynamic>>[];
        int count = 0;
        for (final row in rows) {
          final sanitized = <String, dynamic>{};
          for (final entry in row.entries) {
            if (validColumns.contains(entry.key)) {
              sanitized[entry.key] = entry.value;
            }
          }
          if (sanitized.isEmpty) continue;
          await txn.insert(
            table,
            sanitized,
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
          count++;
        }
        insertedCounts[table] = count;
      }
    });

    await checkpoint();
    return insertedCounts;
  }

  /// إرجاع عدد الصفوف لكل جدول بيانات بدون تحميل كامل السجلات في الذاكرة.
  Future<Map<String, int>> getBackupTableCounts() async {
    final db = await database;
    final counts = <String, int>{};
    for (final table in backupTableInsertOrder) {
      if (!await tableExists(db, table)) {
        counts[table] = 0;
        continue;
      }
      counts[table] =
          Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM $table'),
          ) ??
          0;
    }
    return counts;
  }
}
