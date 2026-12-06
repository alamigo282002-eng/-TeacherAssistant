import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/attendance_model.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/repositories/attendance_repository.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 3: Classes & Students Infrastructure Tests', () {
    late Database db;
    late DatabaseHelper dbHelper;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late AttendanceRepository attRepo;

    setUp(() async {
      db = await openDatabase(
        inMemoryDatabasePath,
        version: AppConstants.dbVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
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
              profile_id TEXT NOT NULL DEFAULT '',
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
              parent_phone2 TEXT,
              level INTEGER NOT NULL DEFAULT 1,
              group_id TEXT NOT NULL,
              points INTEGER NOT NULL DEFAULT 0,
              status TEXT NOT NULL DEFAULT 'نشط',
              discount_amount REAL NOT NULL DEFAULT 0.0,
              discount_type TEXT NOT NULL DEFAULT 'none',
              discount_reason TEXT NOT NULL DEFAULT '',
              sibling_id TEXT,
              sibling_name TEXT,
              special_note TEXT NOT NULL DEFAULT '',
              payment_mode TEXT NOT NULL DEFAULT 'monthly',
              custom_monthly_price REAL,
              custom_session_price REAL,
              notes TEXT,
              profile_id TEXT NOT NULL DEFAULT '',
              created_at TEXT NOT NULL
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
              note TEXT NOT NULL DEFAULT ''
            )
          ''');

          await db.execute('''
            CREATE TABLE ${AppConstants.tableTrash} (
              id TEXT PRIMARY KEY,
              entity_type TEXT NOT NULL,
              entity_id TEXT NOT NULL,
              title TEXT NOT NULL,
              subtitle TEXT DEFAULT '',
              data_json TEXT NOT NULL,
              deleted_at TEXT NOT NULL,
              profile_id TEXT NOT NULL DEFAULT ''
            )
          ''');
        },
      );

      dbHelper = DatabaseHelper();
      DatabaseHelper.setMockDatabase(db);
      groupRepo = GroupRepository(db: dbHelper);
      studentRepo = StudentRepository(db: dbHelper);
      attRepo = AttendanceRepository(db: dbHelper);
    });

    tearDown(() async {
      await db.close();
    });

    test('Full CRUD on Groups: create, read, update, soft-delete', () async {
      final group = GroupModel(
        id: 'grp_test_1',
        name: 'الصف الأول الثانوي - أ',
        type: GroupType.center,
        subject: 'كيمياء',
        days: const [
          GroupDay(day: 'الأحد', time: '16:00'),
          GroupDay(day: 'الثلاثاء', time: '16:00'),
        ],
        monthlyPrice: 300,
        sessionPrice: 75,
        paymentMode: 'monthly',
        status: GroupStatus.active,
        createdAt: DateTime.now(),
      );

      await groupRepo.insert(group);

      var fetched = await groupRepo.getById(group.id);
      expect(fetched, isNotNull);
      expect(fetched!.name, 'الصف الأول الثانوي - أ');
      expect(fetched.days.length, 2);

      // Update group
      final updated = group.copyWith(
        name: 'الصف الأول الثانوي - أ (متميزين)',
        monthlyPrice: 350,
      );
      await groupRepo.update(updated);

      fetched = await groupRepo.getById(group.id);
      expect(fetched!.name, 'الصف الأول الثانوي - أ (متميزين)');
      expect(fetched.monthlyPrice, 350);

      // Delete group to trash
      await groupRepo.softDelete(group.id);
      final activeGroups = await groupRepo.getAll();
      expect(activeGroups.any((g) => g.id == group.id), isFalse);

      // Verify group is in trash
      final trashRows = await db.query(
        AppConstants.tableTrash,
        where: 'entity_id = ?',
        whereArgs: [group.id],
      );
      expect(trashRows.length, 1);
      expect(trashRows.first['entity_type'], 'group');
    });

    test('Add students with guardian contact details and retrieve by group', () async {
      final group = GroupModel(
        id: 'grp_101',
        name: 'المجموعة الأولى',
        type: GroupType.center,
        subject: 'فيزياء',
        days: const [GroupDay(day: 'السبت', time: '10:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      final student = StudentModel(
        id: 'std_201',
        name: 'زياد طارق',
        phone: '01012345678',
        parentPhone: '01198765432',
        level: 1,
        groupId: group.id,
        status: StudentStatus.active,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(student);

      final groupStudents = await studentRepo.getByGroup(group.id);
      expect(groupStudents.length, 1);
      expect(groupStudents.first.name, 'زياد طارق');
      expect(groupStudents.first.parentPhone, '01198765432');
    });

    test('Transfer student between groups and verify immediate reassignment', () async {
      final g1 = GroupModel(
        id: 'g_source',
        name: 'مجموعة أ',
        type: GroupType.center,
        days: const [GroupDay(day: 'الأحد', time: '12:00')],
        createdAt: DateTime.now(),
      );
      final g2 = GroupModel(
        id: 'g_target',
        name: 'مجموعة ب',
        type: GroupType.center,
        days: const [GroupDay(day: 'الأربعاء', time: '12:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(g1);
      await groupRepo.insert(g2);

      final student = StudentModel(
        id: 'std_move',
        name: 'كريم ممدوح',
        phone: '01000000001',
        parentPhone: '01000000002',
        level: 2,
        groupId: g1.id,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(student);

      // Verify initially in g1
      expect((await studentRepo.getByGroup(g1.id)).length, 1);
      expect((await studentRepo.getByGroup(g2.id)).isEmpty, isTrue);

      // Transfer to g2
      await studentRepo.transferGroup(student.id, g2.id);

      // Verify moved to g2
      expect((await studentRepo.getByGroup(g1.id)).isEmpty, isTrue);
      final inG2 = await studentRepo.getByGroup(g2.id);
      expect(inG2.length, 1);
      expect(inG2.first.id, student.id);
    });

    test('Archive student preserves all records without permanent deletion', () async {
      final g = GroupModel(
        id: 'g_arch',
        name: 'مجموعة الأرشيف',
        type: GroupType.center,
        days: const [GroupDay(day: 'الخميس', time: '14:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(g);

      final student = StudentModel(
        id: 'std_arch',
        name: 'يوسف شريف',
        phone: '01234567890',
        parentPhone: '01298765432',
        level: 3,
        groupId: g.id,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(student);

      // Archive
      await studentRepo.archive(student.id);

      // Active list should not have student
      final active = await studentRepo.getAll();
      expect(active.any((s) => s.id == student.id), isFalse);

      // Archived list must have student
      final archived = await studentRepo.getArchived();
      expect(archived.length, 1);
      expect(archived.first.id, student.id);
      expect(archived.first.status, StudentStatus.archived);

      // Unarchive
      await studentRepo.unarchive(student.id);
      final restored = await studentRepo.getAll();
      expect(restored.any((s) => s.id == student.id), isTrue);
    });

    test('Attendance rate calculation for group quick overview', () async {
      final g = GroupModel(
        id: 'grp_rate_test',
        name: 'مجموعة فحص الحضور',
        type: GroupType.center,
        days: const [GroupDay(day: 'الأحد', time: '10:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(g);

      // 3 present, 1 absent = 75% attendance rate
      final records = [
        AttendanceModel(
          id: 'att_1',
          studentId: 's1',
          groupId: g.id,
          date: DateTime(2026, 9, 1),
          status: AttendanceStatus.present,
        ),
        AttendanceModel(
          id: 'att_2',
          studentId: 's2',
          groupId: g.id,
          date: DateTime(2026, 9, 1),
          status: AttendanceStatus.present,
        ),
        AttendanceModel(
          id: 'att_3',
          studentId: 's3',
          groupId: g.id,
          date: DateTime(2026, 9, 1),
          status: AttendanceStatus.present,
        ),
        AttendanceModel(
          id: 'att_4',
          studentId: 's4',
          groupId: g.id,
          date: DateTime(2026, 9, 1),
          status: AttendanceStatus.absent,
        ),
      ];
      await attRepo.upsertBatch(records);

      final rate = await attRepo.getGroupAttendanceRate(g.id);
      expect(rate, 0.75);
    });
  });
}
