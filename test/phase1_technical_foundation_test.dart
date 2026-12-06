import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/utils/validators.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/trash_item_model.dart';
import 'package:helper/data/repositories/trash_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 1: Technical Foundation & Validation Tests', () {
    test('AppValidators validates names correctly', () {
      expect(AppValidators.name(null), isNotNull);
      expect(AppValidators.name(''), isNotNull);
      expect(AppValidators.name('  '), isNotNull);
      expect(AppValidators.name('أ'), isNotNull);
      expect(AppValidators.name('أحمد'), isNull);
    });

    test('AppValidators validates phone numbers and formats for WhatsApp', () {
      expect(AppValidators.phone(null), isNull); // optional
      expect(AppValidators.phone('123'), isNotNull);
      expect(AppValidators.phone('01012345678'), isNull);
      expect(AppValidators.phone('+201012345678'), isNull);
      expect(AppValidators.requiredPhone(''), isNotNull);
      expect(AppValidators.requiredPhone('01012345678'), isNull);

      expect(AppValidators.cleanPhone('01012345678'), '201012345678');
      expect(AppValidators.cleanPhone('+201012345678'), '201012345678');
    });

    test('AppValidators validates numeric and exam marks boundaries', () {
      expect(AppValidators.positiveNumber('0'), isNotNull);
      expect(AppValidators.positiveNumber('-5'), isNotNull);
      expect(AppValidators.positiveNumber('150.5'), isNull);

      expect(AppValidators.percent('-1'), isNotNull);
      expect(AppValidators.percent('101'), isNotNull);
      expect(AppValidators.percent('85.5'), isNull);

      expect(AppValidators.marks('-1', 20), isNotNull);
      expect(AppValidators.marks('25', 20), isNotNull);
      expect(AppValidators.marks('19.5', 20), isNull);
    });
  });

  group('Phase 1: Database & Trash Repositories Tests', () {
    late Database db;
    late DatabaseHelper dbHelper;
    late TrashRepository trashRepo;

    setUp(() async {
      db = await openDatabase(
        inMemoryDatabasePath,
        version: AppConstants.dbVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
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
              created_at TEXT NOT NULL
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
        },
      );

      // Inject in-memory db
      DatabaseHelper.setMockDatabase(db);
      dbHelper = DatabaseHelper();
      trashRepo = TrashRepository(db: dbHelper);
    });

    tearDown(() async {
      DatabaseHelper.setMockDatabase(null);
      await db.close();
    });

    test('TrashRepository supports moving to trash, batch selective restore, and 30-day purge', () async {
      // 1. Insert a group and a student
      await db.insert(AppConstants.tableGroups, {
        'id': 'g_1',
        'name': 'مجموعة الأوائل',
        'type': 'سنتر',
        'subject': 'لغة عربية',
        'created_at': DateTime.now().toIso8601String(),
        'status': 'نشطة',
      });

      await db.insert(AppConstants.tableStudents, {
        'id': 's_1',
        'name': 'أحمد إبراهيم',
        'phone': '01012345678',
        'parent_phone': '01112345678',
        'group_id': 'g_1',
        'status': 'نشط',
        'created_at': DateTime.now().toIso8601String(),
      });

      // 2. Soft delete student into trash
      final studentData = (await db.query(AppConstants.tableStudents, where: 'id = ?', whereArgs: ['s_1'])).first;
      await db.delete(AppConstants.tableStudents, where: 'id = ?', whereArgs: ['s_1']);

      final trashItem = TrashItemModel(
        id: 'trash_1',
        entityType: 'student',
        entityId: 's_1',
        title: 'أحمد إبراهيم',
        subtitle: 'مجموعة الأوائل',
        dataJson: jsonEncode(studentData),
        deletedAt: DateTime.now(),
      );

      await trashRepo.moveToTrash(trashItem);

      var trashList = await trashRepo.getAll();
      expect(trashList.length, 1);
      expect(trashList.first.title, 'أحمد إبراهيم');
      expect(trashList.first.daysRemaining, 30);
      expect(trashList.first.isExpired, false);

      // Student is deleted from table
      var students = await db.query(AppConstants.tableStudents, where: 'id = ?', whereArgs: ['s_1']);
      expect(students.isEmpty, true);

      // 3. Restore from trash
      final restored = await trashRepo.restore('trash_1');
      expect(restored, true);

      // Student is restored in table
      students = await db.query(AppConstants.tableStudents, where: 'id = ?', whereArgs: ['s_1']);
      expect(students.isNotEmpty, true);
      expect(students.first['name'], 'أحمد إبراهيم');
      expect(students.first['status'], 'نشط');

      // Trash is now empty
      trashList = await trashRepo.getAll();
      expect(trashList.isEmpty, true);

      // 4. Test 30-day purge
      final oldTrashItem = TrashItemModel(
        id: 'trash_old',
        entityType: 'student',
        entityId: 's_old',
        title: 'طالب قديم',
        dataJson: jsonEncode({'id': 's_old', 'name': 'طالب قديم'}),
        deletedAt: DateTime.now().subtract(const Duration(days: 35)),
      );
      await trashRepo.moveToTrash(oldTrashItem);

      // Calling getAll triggers purgeExpired
      final afterPurge = await trashRepo.getAll();
      expect(afterPurge.isEmpty, true);
    });
  });
}
