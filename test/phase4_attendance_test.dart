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

  group('Phase 4: Attendance & Fast In-Class Entry Tests', () {
    late Database db;
    late DatabaseHelper dbHelper;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late AttendanceRepository attendanceRepo;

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
      attendanceRepo = AttendanceRepository(db: dbHelper);
    });

    tearDown(() async {
      await db.close();
    });

    test('Fast in-class attendance recording and batch persistence', () async {
      final group = GroupModel(
        id: 'grp-1',
        name: 'فصل 1/1',
        type: GroupType.center,
        subject: 'رياضيات',
        days: const [GroupDay(day: 'السبت', time: '10:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      final s1 = StudentModel(
        id: 's-1',
        name: 'عمر خالد',
        groupId: 'grp-1',
        phone: '01012345678',
        parentPhone: '01011112222',
        level: 1,
        createdAt: DateTime.now(),
      );
      final s2 = StudentModel(
        id: 's-2',
        name: 'يوسف محمود',
        groupId: 'grp-1',
        phone: '01098765432',
        parentPhone: '01033334444',
        level: 1,
        createdAt: DateTime.now(),
      );
      final s3 = StudentModel(
        id: 's-3',
        name: 'سارة طارق',
        groupId: 'grp-1',
        phone: '01122334455',
        parentPhone: '01155556666',
        level: 1,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(s1);
      await studentRepo.insert(s2);
      await studentRepo.insert(s3);

      final sessionDate = DateTime(2026, 9, 10, 10, 0);
      final records = [
        AttendanceModel(
          id: 'att-1',
          studentId: s1.id,
          groupId: group.id,
          date: sessionDate,
          status: AttendanceStatus.present,
          homeworkDone: true,
          homeworkStatus: 'done',
        ),
        AttendanceModel(
          id: 'att-2',
          studentId: s2.id,
          groupId: group.id,
          date: sessionDate,
          status: AttendanceStatus.present,
          homeworkDone: false,
          homeworkStatus: 'notDone',
        ),
        AttendanceModel(
          id: 'att-3',
          studentId: s3.id,
          groupId: group.id,
          date: sessionDate,
          status: AttendanceStatus.absent,
        ),
      ];

      await attendanceRepo.upsertBatch(records);

      final savedRecords = await attendanceRepo.getByGroupAndDate(group.id, sessionDate);
      expect(savedRecords.length, 3);
      final s1Saved = savedRecords.firstWhere((r) => r.studentId == s1.id);
      expect(s1Saved.status, AttendanceStatus.present);
      expect(s1Saved.homeworkDone, isTrue);

      final s3Saved = savedRecords.firstWhere((r) => r.studentId == s3.id);
      expect(s3Saved.status, AttendanceStatus.absent);
    });

    test('Student historical attendance and monthly absence tracking', () async {
      final group = GroupModel(
        id: 'grp-hist',
        name: 'فصل التاريخ',
        type: GroupType.center,
        subject: 'تاريخ',
        days: const [GroupDay(day: 'الأحد', time: '11:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);
      final student = StudentModel(
        id: 's-hist',
        name: 'طارق زياد',
        groupId: group.id,
        phone: '01000000001',
        parentPhone: '01000000002',
        level: 1,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(student);

      await attendanceRepo.insert(AttendanceModel(
        id: 'att-h1',
        studentId: student.id,
        groupId: group.id,
        date: DateTime(2026, 9, 2),
        status: AttendanceStatus.present,
        homeworkDone: true,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'att-h2',
        studentId: student.id,
        groupId: group.id,
        date: DateTime(2026, 9, 5),
        status: AttendanceStatus.absent,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'att-h3',
        studentId: student.id,
        groupId: group.id,
        date: DateTime(2026, 9, 9),
        status: AttendanceStatus.present,
        homeworkDone: false,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'att-h4',
        studentId: student.id,
        groupId: group.id,
        date: DateTime(2026, 9, 12),
        status: AttendanceStatus.present,
        homeworkDone: true,
      ));

      final history = await attendanceRepo.getByStudent(student.id);
      expect(history.length, 4);

      final absentCount = await attendanceRepo.countAbsentForStudent(student.id, 9, 2026);
      expect(absentCount, 1);

      final hwNotDoneCount = await attendanceRepo.countHomeworkNotDone(student.id, 9, 2026);
      expect(hwNotDoneCount, 1);
    });

    test('Group attendance rate calculation', () async {
      final group = GroupModel(
        id: 'grp-rate',
        name: 'فصل النسبة',
        type: GroupType.center,
        subject: 'لغة عربية',
        days: const [GroupDay(day: 'الثلاثاء', time: '14:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      final initialRate = await attendanceRepo.getGroupAttendanceRate(group.id);
      expect(initialRate, 1.0);

      await attendanceRepo.insert(AttendanceModel(
        id: 'r-1',
        studentId: 'st-1',
        groupId: group.id,
        date: DateTime(2026, 9, 1),
        status: AttendanceStatus.present,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'r-2',
        studentId: 'st-2',
        groupId: group.id,
        date: DateTime(2026, 9, 1),
        status: AttendanceStatus.present,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'r-3',
        studentId: 'st-3',
        groupId: group.id,
        date: DateTime(2026, 9, 1),
        status: AttendanceStatus.present,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'r-4',
        studentId: 'st-4',
        groupId: group.id,
        date: DateTime(2026, 9, 1),
        status: AttendanceStatus.absent,
      ));

      final rate = await attendanceRepo.getGroupAttendanceRate(group.id);
      expect(rate, 0.75);
    });

    test('Attendance sessions summary filterable by group and date', () async {
      final g1 = GroupModel(
        id: 'g-sum-1',
        name: 'فصل 1',
        type: GroupType.center,
        subject: 'علوم',
        days: const [GroupDay(day: 'الاثنين', time: '10:00')],
        createdAt: DateTime.now(),
      );
      final g2 = GroupModel(
        id: 'g-sum-2',
        name: 'فصل 2',
        type: GroupType.center,
        subject: 'رياضيات',
        days: const [GroupDay(day: 'الأربعاء', time: '12:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(g1);
      await groupRepo.insert(g2);

      // G1 - Session on 2026-09-01 (2 present, 1 absent)
      await attendanceRepo.insert(AttendanceModel(
        id: 'g1-s1-1', studentId: 'u1', groupId: g1.id,
        date: DateTime(2026, 9, 1, 9, 0), status: AttendanceStatus.present,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'g1-s1-2', studentId: 'u2', groupId: g1.id,
        date: DateTime(2026, 9, 1, 9, 0), status: AttendanceStatus.present,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'g1-s1-3', studentId: 'u3', groupId: g1.id,
        date: DateTime(2026, 9, 1, 9, 0), status: AttendanceStatus.absent,
      ));

      // G1 - Session on 2026-09-08 (3 present)
      await attendanceRepo.insert(AttendanceModel(
        id: 'g1-s2-1', studentId: 'u1', groupId: g1.id,
        date: DateTime(2026, 9, 8, 9, 0), status: AttendanceStatus.present,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'g1-s2-2', studentId: 'u2', groupId: g1.id,
        date: DateTime(2026, 9, 8, 9, 0), status: AttendanceStatus.present,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'g1-s2-3', studentId: 'u3', groupId: g1.id,
        date: DateTime(2026, 9, 8, 9, 0), status: AttendanceStatus.present,
      ));

      // G2 - Session on 2026-09-05 (1 present, 1 excused)
      await attendanceRepo.insert(AttendanceModel(
        id: 'g2-s1-1', studentId: 'w1', groupId: g2.id,
        date: DateTime(2026, 9, 5, 11, 0), status: AttendanceStatus.present,
      ));
      await attendanceRepo.insert(AttendanceModel(
        id: 'g2-s1-2', studentId: 'w2', groupId: g2.id,
        date: DateTime(2026, 9, 5, 11, 0), status: AttendanceStatus.excused,
      ));

      // 1. Query for G1 in September 2026
      final g1Sept = await attendanceRepo.getAttendanceSessionsSummary(
        groupId: g1.id,
        month: 9,
        year: 2026,
      );
      expect(g1Sept.length, 2);
      expect(g1Sept[0]['date'], '2026-09-08');
      expect(g1Sept[0]['total'], 3);
      expect(g1Sept[0]['present'], 3);
      expect(g1Sept[0]['absent'], 0);

      expect(g1Sept[1]['date'], '2026-09-01');
      expect(g1Sept[1]['total'], 3);
      expect(g1Sept[1]['present'], 2);
      expect(g1Sept[1]['absent'], 1);

      // 2. Query all groups in September 2026
      final allSept = await attendanceRepo.getAttendanceSessionsSummary(
        month: 9,
        year: 2026,
      );
      expect(allSept.length, 3);

      // 3. Query for an empty month (October 2026)
      final emptyMonth = await attendanceRepo.getAttendanceSessionsSummary(
        groupId: g1.id,
        month: 10,
        year: 2026,
      );
      expect(emptyMonth.isEmpty, isTrue);
    });
  });
}
