import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Database Version 5 Migration & Indexing Tests', () {
    test('Verify AppConstants.dbVersion is 5', () {
      expect(AppConstants.dbVersion, 5);
    });

    test('Indexes create cleanly and prevent duplicate index errors', () async {
      final db = await openDatabase(
        inMemoryDatabasePath,
        version: 2,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          // 1. Create tables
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
              FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id)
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

          // 2. Create Indexes (Run twice to verify IF NOT EXISTS safety)
          for (int i = 0; i < 2; i++) {
            await db.execute('CREATE INDEX IF NOT EXISTS idx_students_group_status ON ${AppConstants.tableStudents} (group_id, status)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_students_status_points ON ${AppConstants.tableStudents} (status, points DESC)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_students_status ON ${AppConstants.tableStudents} (status)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_students_name ON ${AppConstants.tableStudents} (name)');

            await db.execute('CREATE INDEX IF NOT EXISTS idx_attendance_group_date ON ${AppConstants.tableAttendance} (group_id, date)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_attendance_student_date ON ${AppConstants.tableAttendance} (student_id, date DESC)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_attendance_date ON ${AppConstants.tableAttendance} (date)');

            await db.execute('CREATE INDEX IF NOT EXISTS idx_exams_group_date ON ${AppConstants.tableExams} (group_id, date DESC)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_exam_results_exam ON ${AppConstants.tableExamResults} (exam_id)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_exam_results_student ON ${AppConstants.tableExamResults} (student_id)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_exam_results_exam_student ON ${AppConstants.tableExamResults} (exam_id, student_id)');

            await db.execute('CREATE INDEX IF NOT EXISTS idx_payments_group_month_year ON ${AppConstants.tablePayments} (group_id, month, year)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_payments_student_month_year ON ${AppConstants.tablePayments} (student_id, month, year)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_payments_month_year ON ${AppConstants.tablePayments} (month, year)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_payment_trans_payment ON ${AppConstants.tablePaymentTransactions} (payment_id)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_payment_trans_student ON ${AppConstants.tablePaymentTransactions} (student_id, date DESC)');

            await db.execute('CREATE INDEX IF NOT EXISTS idx_groups_status ON ${AppConstants.tableGroups} (status)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_notes_target ON ${AppConstants.tableNotes} (type, target_id)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_notes_pinned_created ON ${AppConstants.tableNotes} (is_pinned DESC, created_at DESC)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_activity_logs_created ON ${AppConstants.tableActivityLogs} (created_at DESC)');
            await db.execute('CREATE INDEX IF NOT EXISTS idx_activity_logs_entity ON ${AppConstants.tableActivityLogs} (entity_type, entity_id)');
          }
        },
      );

      // Verify that indexes exist in sqlite_master
      final indexRows = await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_autoindex_%'");
      final indexNames = indexRows.map((r) => r['name'] as String).toSet();

      expect(indexNames.contains('idx_students_group_status'), isTrue);
      expect(indexNames.contains('idx_attendance_group_date'), isTrue);
      expect(indexNames.contains('idx_payments_group_month_year'), isTrue);
      expect(indexNames.contains('idx_exam_results_exam_student'), isTrue);

      await db.close();
    });

    test('Migration from legacy v1 database (without is_pinned) succeeds seamlessly', () async {
      // 1. Create legacy DB with old notes schema lacking is_pinned
      final db = await openDatabase(
        inMemoryDatabasePath,
        version: 1,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE ${AppConstants.tableNotes} (
              id TEXT PRIMARY KEY,
              type TEXT NOT NULL,
              target_id TEXT,
              content TEXT NOT NULL,
              created_at TEXT NOT NULL,
              updated_at TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE ${AppConstants.tableGroups} (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              type TEXT NOT NULL,
              subject TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'نشطة',
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE ${AppConstants.tableStudents} (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              group_id TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'نشط',
              points INTEGER NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE ${AppConstants.tableAttendance} (
              id TEXT PRIMARY KEY,
              student_id TEXT NOT NULL,
              group_id TEXT NOT NULL,
              date TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'حاضر'
            )
          ''');
          await db.execute('''
            CREATE TABLE ${AppConstants.tableExams} (
              id TEXT PRIMARY KEY,
              group_id TEXT NOT NULL,
              name TEXT NOT NULL,
              total_marks REAL NOT NULL,
              date TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE ${AppConstants.tableExamResults} (
              id TEXT PRIMARY KEY,
              exam_id TEXT NOT NULL,
              student_id TEXT NOT NULL,
              marks REAL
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
              date TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE ${AppConstants.tablePaymentTransactions} (
              id TEXT PRIMARY KEY,
              payment_id TEXT NOT NULL,
              student_id TEXT NOT NULL,
              amount REAL NOT NULL,
              date TEXT NOT NULL,
              payment_method TEXT NOT NULL DEFAULT 'cash',
              note TEXT NOT NULL DEFAULT '',
              created_at TEXT NOT NULL
            )
          ''');
        },
      );

      // Verify notes column is_pinned does NOT exist initially
      final initialCols = await db.rawQuery("PRAGMA table_info(${AppConstants.tableNotes})");
      final colNames = initialCols.map((c) => c['name'] as String).toList();
      expect(colNames.contains('is_pinned'), isFalse);

      // 2. Perform safe migration (adding is_pinned, color, category)
      try {
        await db.execute('ALTER TABLE ${AppConstants.tableNotes} ADD COLUMN is_pinned INTEGER NOT NULL DEFAULT 0');
      } catch (_) {}
      try {
        await db.execute("ALTER TABLE ${AppConstants.tableNotes} ADD COLUMN color TEXT DEFAULT '#FEF3C7'");
      } catch (_) {}
      try {
        await db.execute("ALTER TABLE ${AppConstants.tableNotes} ADD COLUMN category TEXT DEFAULT 'general'");
      } catch (_) {}

      // 3. Now create index on is_pinned
      await db.execute('CREATE INDEX IF NOT EXISTS idx_notes_pinned_created ON ${AppConstants.tableNotes} (is_pinned DESC, created_at DESC)');

      // Verify that the index was successfully created without throwing DatabaseException
      final indexRows = await db.rawQuery("SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'idx_notes_pinned_created'");
      expect(indexRows.isNotEmpty, isTrue);

      await db.close();
    });

    test('Fresh v3 schema creates 13 tables including pdf_exams without legacy tables', () async {
      final db = await openDatabase(inMemoryDatabasePath);
      await db.execute('PRAGMA foreign_keys = ON');
      await DatabaseHelper().createSchemaForTest(db);

      final tableRows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
      );
      final tables = tableRows.map((r) => r['name'] as String).toSet();

      expect(tables, containsAll(<String>[
        'trash',
        'groups',
        'students',
        'attendance',
        'exams',
        'exam_results',
        'payments',
        'payment_transactions',
        'notes',
        'app_lock',
        'activity_logs',
        'expenses',
        'expense_categories',
        'pdf_exams',
      ]));
      expect(tables.length, 14);

      for (final legacy in const [
        'profiles',
        'auto_backup',
        'announcements',
        'news_items',
        'notifications',
        'smart_alert_states',
      ]) {
        expect(tables.contains(legacy), isFalse, reason: 'Legacy table $legacy should not be created in v3');
      }

      for (final t in const ['groups', 'students', 'notes', 'trash']) {
        final cols = (await db.rawQuery('PRAGMA table_info($t)')).map((r) => r['name'] as String).toSet();
        expect(cols.contains('profile_id'), isFalse, reason: '$t should not contain profile_id in v3');
      }

      await db.close();
    });

    test('Migration from v2 to v3 drops legacy tables and profile_id while preserving data', () async {
      final db = await openDatabase(inMemoryDatabasePath, version: 2);
      await db.execute('CREATE TABLE profiles (id TEXT PRIMARY KEY, name TEXT, is_current INTEGER, created_at TEXT)');
      await db.execute('CREATE TABLE auto_backup (id INTEGER PRIMARY KEY)');
      await db.execute('CREATE TABLE announcements (id TEXT PRIMARY KEY)');
      await db.execute('CREATE TABLE news_items (id TEXT PRIMARY KEY, published_at TEXT, is_pinned INTEGER)');
      await db.execute('CREATE TABLE notifications (id TEXT PRIMARY KEY, status TEXT)');
      await db.execute('CREATE TABLE smart_alert_states (id TEXT PRIMARY KEY, student_id TEXT, alert_type TEXT)');

      await db.execute('''
        CREATE TABLE groups (
          id TEXT PRIMARY KEY, name TEXT NOT NULL, type TEXT NOT NULL, subject TEXT NOT NULL,
          days TEXT NOT NULL DEFAULT '[]', monthly_price REAL NOT NULL DEFAULT 0,
          session_price REAL NOT NULL DEFAULT 0, payment_mode TEXT NOT NULL DEFAULT 'monthly',
          whatsapp_link TEXT NOT NULL DEFAULT '', online_platform TEXT, online_meeting_url TEXT,
          status TEXT NOT NULL DEFAULT 'نشطة', profile_id TEXT NOT NULL DEFAULT '',
          grade TEXT NOT NULL DEFAULT '', color_value INTEGER, notes TEXT NOT NULL DEFAULT '',
          created_at TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE students (
          id TEXT PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL DEFAULT '',
          parent_phone TEXT NOT NULL DEFAULT '', level INTEGER NOT NULL DEFAULT 5,
          group_id TEXT NOT NULL, notes TEXT NOT NULL DEFAULT '', points INTEGER NOT NULL DEFAULT 0,
          status TEXT NOT NULL DEFAULT 'نشط', discount_amount REAL NOT NULL DEFAULT 0,
          discount_type TEXT NOT NULL DEFAULT 'none', discount_reason TEXT NOT NULL DEFAULT '',
          sibling_id TEXT, sibling_name TEXT, special_note TEXT NOT NULL DEFAULT '',
          payment_mode TEXT NOT NULL DEFAULT 'monthly', profile_id TEXT NOT NULL DEFAULT '',
          created_at TEXT NOT NULL, FOREIGN KEY (group_id) REFERENCES groups(id)
        )
      ''');
      await db.execute('''
        CREATE TABLE notes (
          id TEXT PRIMARY KEY, type TEXT NOT NULL, target_id TEXT, content TEXT NOT NULL,
          color TEXT DEFAULT '#FEF3C7', is_pinned INTEGER NOT NULL DEFAULT 0,
          category TEXT DEFAULT 'general', reminder_enabled INTEGER NOT NULL DEFAULT 0,
          reminder_time TEXT, reminder_timing_type TEXT, reminder_group_id TEXT,
          profile_id TEXT NOT NULL DEFAULT '', created_at TEXT NOT NULL, updated_at TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE trash (
          id TEXT PRIMARY KEY, entity_type TEXT NOT NULL, entity_id TEXT NOT NULL,
          title TEXT NOT NULL, subtitle TEXT DEFAULT '', data_json TEXT NOT NULL,
          deleted_at TEXT NOT NULL, profile_id TEXT NOT NULL DEFAULT ''
        )
      ''');
      await db.execute('CREATE INDEX idx_groups_profile ON groups (profile_id)');
      await db.execute('CREATE INDEX idx_students_profile ON students (profile_id)');
      await db.execute('CREATE INDEX idx_notes_profile ON notes (profile_id)');
      await db.execute('CREATE INDEX idx_trash_profile_deleted ON trash (profile_id, deleted_at DESC)');
      await db.execute('CREATE INDEX idx_news_pinned_published ON news_items (is_pinned DESC, published_at DESC)');

      final now = DateTime.now().toIso8601String();
      await db.insert('groups', {'id': 'g1', 'name': 'فصل ١', 'type': 'سنتر', 'subject': 'رياضة', 'profile_id': 'p1', 'created_at': now});
      await db.insert('students', {'id': 's1', 'name': 'علي', 'group_id': 'g1', 'profile_id': 'p1', 'created_at': now});
      await db.insert('notes', {'id': 'n1', 'type': 'general', 'content': 'ملاحظة', 'profile_id': 'p1', 'created_at': now});
      await db.insert('trash', {'id': 't1', 'entity_type': 'note', 'entity_id': 'n2', 'title': 'محذوف', 'data_json': '{}', 'deleted_at': now, 'profile_id': 'p1'});

      await db.execute('PRAGMA foreign_keys = ON');
      await DatabaseHelper().runMigrationsForTest(db);

      final tableRows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
      );
      final tables = tableRows.map((r) => r['name'] as String).toSet();

      for (final legacy in const [
        'profiles',
        'auto_backup',
        'announcements',
        'news_items',
        'notifications',
        'smart_alert_states',
      ]) {
        expect(tables.contains(legacy), isFalse, reason: 'Legacy table $legacy should be dropped in v3');
      }
      expect(tables.contains('pdf_exams'), isTrue);

      for (final t in const ['groups', 'students', 'notes', 'trash']) {
        final cols = (await db.rawQuery('PRAGMA table_info($t)')).map((r) => r['name'] as String).toSet();
        expect(cols.contains('profile_id'), isFalse, reason: '$t should no longer have profile_id');
      }

      // Data preserved intact
      expect((await db.query('groups')).single['name'], 'فصل ١');
      expect((await db.query('students')).single['name'], 'علي');
      expect((await db.query('notes')).single['content'], 'ملاحظة');
      expect((await db.query('trash')).single['title'], 'محذوف');

      await db.close();
    });

    test('Fresh v4 onCreate creates session_date column and session indexes cleanly', () async {
      final db = await openDatabase(inMemoryDatabasePath);
      await db.execute('PRAGMA foreign_keys = ON');
      await DatabaseHelper().createSchemaForTest(db);

      expect(
        await DatabaseHelper.tableHasColumn(
          db,
          AppConstants.tablePaymentTransactions,
          'session_date',
        ),
        isTrue,
      );

      final indexRows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = ?",
        [AppConstants.tablePaymentTransactions],
      );
      final indexes = indexRows.map((r) => r['name'] as String).toSet();
      expect(indexes.contains('idx_payment_trans_payment_session'), isTrue);
      expect(indexes.contains('idx_payment_trans_student_session'), isTrue);

      await db.close();
    });

    test('Upgrade from v3 to v4 adds session_date and indexes idempotently without losing data', () async {
      final db = await openDatabase(inMemoryDatabasePath, version: 3);
      await db.execute('''
        CREATE TABLE ${AppConstants.tableGroups} (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          type TEXT NOT NULL,
          subject TEXT NOT NULL,
          days TEXT NOT NULL DEFAULT '[]',
          monthly_price REAL NOT NULL DEFAULT 0,
          session_price REAL NOT NULL DEFAULT 0,
          payment_mode TEXT NOT NULL DEFAULT 'per_session',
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
          payment_mode TEXT NOT NULL DEFAULT 'per_session',
          created_at TEXT NOT NULL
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
          date TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE ${AppConstants.tablePaymentTransactions} (
          id TEXT PRIMARY KEY,
          payment_id TEXT NOT NULL,
          student_id TEXT NOT NULL,
          amount REAL NOT NULL,
          date TEXT NOT NULL,
          payment_method TEXT NOT NULL DEFAULT 'cash',
          note TEXT NOT NULL DEFAULT '',
          created_at TEXT NOT NULL
        )
      ''');

      await db.insert(AppConstants.tablePayments, {
        'id': 'p-v3',
        'student_id': 's1',
        'group_id': 'g1',
        'month': 11,
        'year': 2026,
        'amount': 60.0,
        'total_due': 60.0,
        'type': 'تم الدفع',
        'date': '2026-11-10T10:00:00.000',
      });
      await db.insert(AppConstants.tablePaymentTransactions, {
        'id': 'tx-v3',
        'payment_id': 'p-v3',
        'student_id': 's1',
        'amount': 60.0,
        'date': '2026-11-10T10:00:00.000',
        'payment_method': 'cash',
        'note': 'دفع حصة يوم ١٠ نوفمبر',
        'created_at': '2026-11-10T10:00:00.000',
      });

      await DatabaseHelper().runOnUpgradeForTest(db, 3, 4);
      // Run a second time to verify idempotency
      await DatabaseHelper().runOnUpgradeForTest(db, 3, 4);

      expect(
        await DatabaseHelper.tableHasColumn(
          db,
          AppConstants.tablePaymentTransactions,
          'session_date',
        ),
        isTrue,
      );

      final indexRows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = ?",
        [AppConstants.tablePaymentTransactions],
      );
      final indexes = indexRows.map((r) => r['name'] as String).toSet();
      expect(indexes.contains('idx_payment_trans_payment_session'), isTrue);
      expect(indexes.contains('idx_payment_trans_student_session'), isTrue);

      final preserved = await db.query(
        AppConstants.tablePaymentTransactions,
        where: 'id = ?',
        whereArgs: ['tx-v3'],
      );
      expect(preserved.single['amount'], 60.0);
      expect(preserved.single['session_date'], isNull);

      await db.close();
    });

    test('Upgrade from v4 to v5 creates expense_categories table and unique name index idempotently', () async {
      final db = await openDatabase(inMemoryDatabasePath, version: 4);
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

      await DatabaseHelper().runOnUpgradeForTest(db, 4, 5);
      await DatabaseHelper().runOnUpgradeForTest(db, 4, 5);

      expect(
        await DatabaseHelper.tableExists(db, AppConstants.tableExpenseCategories),
        isTrue,
      );
      expect(
        await DatabaseHelper.tableHasColumn(
          db,
          AppConstants.tableExpenseCategories,
          'name',
        ),
        isTrue,
      );

      final indexRows = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = ?",
        [AppConstants.tableExpenseCategories],
      );
      final indexes = indexRows.map((r) => r['name'] as String).toSet();
      expect(indexes.contains('idx_expense_categories_name'), isTrue);

      await db.close();
    });
  });
}
