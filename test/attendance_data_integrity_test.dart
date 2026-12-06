import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/attendance_model.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/repositories/attendance_repository.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:helper/features/attendance/attendance_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('🔒 Attendance Data Integrity & Single Record Rule Tests', () {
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
              note TEXT NOT NULL DEFAULT '',
              FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id),
              FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id),
              UNIQUE(student_id, date)
            )
          ''');

          // Unique index on (student_id, date)
          await db.execute(
            'CREATE UNIQUE INDEX IF NOT EXISTS idx_attendance_student_date_unique ON ${AppConstants.tableAttendance} (student_id, date)',
          );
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
      DatabaseHelper.setMockDatabase(null);
    });

    test('AttendanceModel normalization and deterministic ID generation', () {
      final sampleDate = DateTime(2026, 9, 25, 14, 30, 45);
      final dateKey = AttendanceModel.normalizeDate(sampleDate);
      expect(dateKey, equals('2026-09-25'));

      final id = AttendanceModel.generateId('ahmed_1', sampleDate);
      expect(id, equals('ahmed_1_2026-09-25'));

      final model = AttendanceModel(
        id: '',
        studentId: 'ahmed_1',
        groupId: 'grp_1',
        date: sampleDate,
        status: AttendanceStatus.present,
      );

      final map = model.toMap();
      expect(map['id'], equals('ahmed_1_2026-09-25'));
      expect(map['date'], equals('2026-09-25'));

      final restored = AttendanceModel.fromMap(map);
      expect(restored.id, equals('ahmed_1_2026-09-25'));
      expect(restored.date, equals(DateTime(2026, 9, 25)));
      expect(restored.isPresent, isTrue);
      expect(restored.isAbsent, isFalse);
      expect(restored.isExcused, isFalse);
    });

    test('RULE: ONE STUDENT + ONE DATE = ONE ATTENDANCE RECORD (5 taps = 1 record)', () async {
      final group = GroupModel(
        id: 'grp_alpha',
        name: 'مجموعة النخبة',
        type: GroupType.center,
        subject: 'رياضيات',
        days: const [GroupDay(day: 'الجمعة', time: '14:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      final student = StudentModel(
        id: 's_ahmed',
        name: 'أحمد علي',
        phone: '01012345678',
        parentPhone: '01098765432',
        level: 1,
        groupId: group.id,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(student);

      final testDate = DateTime(2026, 9, 25);

      // User presses "حاضر" 5 times consecutively
      for (int i = 0; i < 5; i++) {
        final record = AttendanceModel(
          id: '',
          studentId: student.id,
          groupId: group.id,
          date: testDate,
          status: AttendanceStatus.present,
          note: 'محاولة تسجيل رقم ${i + 1}',
        );
        await attendanceRepo.upsert(record);
      }

      // Check database row count directly
      final rows = await db.query(
        AppConstants.tableAttendance,
        where: 'student_id = ?',
        whereArgs: [student.id],
      );

      // Must be EXACTLY ONE record, not five
      expect(rows.length, equals(1));
      expect(rows.first['student_id'], equals(student.id));
      expect(rows.first['date'], equals('2026-09-25'));
      expect(rows.first['status'], equals('حاضر'));
      expect(rows.first['note'], equals('محاولة تسجيل رقم 5')); // updated to latest
    });

    test('EDITING: Changing status Present -> Absent -> Excused -> Present preserves single record', () async {
      final group = GroupModel(
        id: 'grp_beta',
        name: 'مجموعة التفوق',
        type: GroupType.center,
        subject: 'علوم',
        days: const [GroupDay(day: 'السبت', time: '10:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      final student = StudentModel(
        id: 's_sarah',
        name: 'سارة إبراهيم',
        groupId: group.id,
        phone: '01122334455',
        parentPhone: '01199887766',
        level: 1,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(student);

      final targetDate = DateTime(2026, 9, 25);

      // 1. Initial status: Present
      await attendanceRepo.upsert(AttendanceModel(
        id: '',
        studentId: student.id,
        groupId: group.id,
        date: targetDate,
        status: AttendanceStatus.present,
        homeworkDone: true,
      ));

      var records = await attendanceRepo.getByGroupAndDate(group.id, targetDate);
      expect(records.length, equals(1));
      expect(records.first.status, equals(AttendanceStatus.present));
      expect(records.first.homeworkDone, isTrue);

      // 2. Edit to Absent
      await attendanceRepo.upsert(AttendanceModel(
        id: '',
        studentId: student.id,
        groupId: group.id,
        date: targetDate,
        status: AttendanceStatus.absent,
        homeworkDone: false,
      ));

      records = await attendanceRepo.getByGroupAndDate(group.id, targetDate);
      expect(records.length, equals(1));
      expect(records.first.status, equals(AttendanceStatus.absent));
      expect(records.first.homeworkDone, isFalse);

      // 3. Edit to Excused
      await attendanceRepo.upsert(AttendanceModel(
        id: '',
        studentId: student.id,
        groupId: group.id,
        date: targetDate,
        status: AttendanceStatus.excused,
        note: 'إذن مسبق بالسفر',
      ));

      records = await attendanceRepo.getByGroupAndDate(group.id, targetDate);
      expect(records.length, equals(1));
      expect(records.first.status, equals(AttendanceStatus.excused));
      expect(records.first.isExcused, isTrue);
      expect(records.first.note, equals('إذن مسبق بالسفر'));

      // 4. Edit back to Present
      await attendanceRepo.upsert(AttendanceModel(
        id: '',
        studentId: student.id,
        groupId: group.id,
        date: targetDate,
        status: AttendanceStatus.present,
        homeworkDone: true,
        homeworkStatus: 'done',
        recitationRating: 'ممتاز',
      ));

      records = await attendanceRepo.getByGroupAndDate(group.id, targetDate);
      expect(records.length, equals(1));
      expect(records.first.status, equals(AttendanceStatus.present));
      expect(records.first.homeworkStatus, equals('done'));
      expect(records.first.recitationRating, equals('ممتاز'));

      // Total count in database table must remain strictly 1
      final countRes = await db.rawQuery(
        'SELECT COUNT(*) as cnt FROM ${AppConstants.tableAttendance} WHERE student_id = ?',
        [student.id],
      );
      expect(countRes.first['cnt'], equals(1));
    });

    test('DATABASE PROTECTION: UNIQUE constraint prevents raw duplicate inserts', () async {
      // Seed required group and student to satisfy foreign keys
      await groupRepo.insert(GroupModel(
        id: 'grp_raw',
        name: 'مجموعة خام',
        type: GroupType.center,
        subject: 'كيمياء',
        days: const [],
        createdAt: DateTime.now(),
      ));
      await studentRepo.insert(StudentModel(
        id: 's_raw',
        name: 'طالب خام',
        groupId: 'grp_raw',
        phone: '01000000000',
        parentPhone: '01111111111',
        level: 1,
        createdAt: DateTime.now(),
      ));

      // Direct raw query attempts to insert duplicates
      await db.insert(
        AppConstants.tableAttendance,
        {
          'id': 'att_raw_1',
          'student_id': 's_raw',
          'group_id': 'grp_raw',
          'date': '2026-09-25',
          'status': 'حاضر',
        },
      );

      // Attempt to insert another row for the same student on the same date with conflictAlgorithm: replace
      await db.insert(
        AppConstants.tableAttendance,
        {
          'id': 'att_raw_2',
          'student_id': 's_raw',
          'group_id': 'grp_raw',
          'date': '2026-09-25',
          'status': 'غائب',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      final rows = await db.query(
        AppConstants.tableAttendance,
        where: 'student_id = ?',
        whereArgs: ['s_raw'],
      );

      expect(rows.length, equals(1));
      expect(rows.first['status'], equals('غائب'));
    });

    test('EXISTING DATA: Reconcile duplicate records without losing data', () async {
      // Seed required group and student to satisfy foreign keys
      await groupRepo.insert(GroupModel(
        id: 'grp_dup',
        name: 'مجموعة مكررة',
        type: GroupType.center,
        subject: 'فيزياء',
        days: const [],
        createdAt: DateTime.now(),
      ));
      await studentRepo.insert(StudentModel(
        id: 's_dup',
        name: 'طالب مكرر',
        groupId: 'grp_dup',
        phone: '01222222222',
        parentPhone: '01333333333',
        level: 1,
        createdAt: DateTime.now(),
      ));

      // Simulate old legacy database state without unique index, containing duplicates
      // Drop unique constraint/index temporarily to seed duplicates
      await db.execute('DROP INDEX IF EXISTS idx_attendance_student_date_unique');

      // Seed 2 duplicate records for the same student on 2026-09-25 with complementary information
      await db.rawInsert('''
        INSERT INTO ${AppConstants.tableAttendance} 
        (id, student_id, group_id, date, status, homework_done, homework_status, recitation_rating, note)
        VALUES ('old_dup_1', 's_dup', 'grp_dup', '2026-09-25T09:00:00.000', 'حاضر', 1, 'done', 'none', 'ملاحظة صباحية')
      ''');

      await db.rawInsert('''
        INSERT INTO ${AppConstants.tableAttendance} 
        (id, student_id, group_id, date, status, homework_done, homework_status, recitation_rating, recitation_points, note)
        VALUES ('old_dup_2', 's_dup', 'grp_dup', '2026-09-25T11:30:00.000', 'حاضر', 0, 'none', 'ممتاز', 10.0, 'ملاحظة مسائية')
      ''');

      var preCheck = await db.query(AppConstants.tableAttendance, where: 'student_id = ?', whereArgs: ['s_dup']);
      expect(preCheck.length, equals(2));

      // Reconcile duplicates safely using migration logic
      final duplicates = await db.rawQuery('''
        SELECT student_id, SUBSTR(date, 1, 10) as day_date, COUNT(*) as cnt
        FROM ${AppConstants.tableAttendance}
        GROUP BY student_id, SUBSTR(date, 1, 10)
        HAVING cnt > 1
      ''');
      expect(duplicates.length, equals(1));

      for (final dup in duplicates) {
        final studentId = dup['student_id'] as String;
        final dayDate = dup['day_date'] as String;

        final rows = await db.rawQuery('''
          SELECT * FROM ${AppConstants.tableAttendance}
          WHERE student_id = ? AND (date = ? OR date LIKE ?)
        ''', [studentId, dayDate, '$dayDate%']);

        final primary = Map<String, dynamic>.from(rows.first);
        final otherIds = <String>[];
        final notes = <String>[];

        for (final r in rows) {
          final n = (r['note'] as String? ?? '').trim();
          if (n.isNotEmpty && !notes.contains(n)) notes.add(n);
        }

        for (int i = 1; i < rows.length; i++) {
          final r = rows[i];
          otherIds.add(r['id'] as String);

          if ((r['homework_done'] as int? ?? 0) == 1) {
            primary['homework_done'] = 1;
            primary['homework_status'] = 'done';
          }
          if (r['recitation_rating'] != null && r['recitation_rating'] != 'none') {
            primary['recitation_rating'] = r['recitation_rating'];
          }
          if (r['recitation_points'] != null) {
            primary['recitation_points'] = r['recitation_points'];
          }
        }

        primary['note'] = notes.join(' | ');
        primary['date'] = dayDate;

        for (final id in otherIds) {
          await db.delete(AppConstants.tableAttendance, where: 'id = ?', whereArgs: [id]);
        }
        await db.update(AppConstants.tableAttendance, primary, where: 'id = ?', whereArgs: [primary['id']]);
      }

      await db.execute('''
        UPDATE ${AppConstants.tableAttendance}
        SET date = SUBSTR(date, 1, 10)
        WHERE length(date) > 10
      ''');

      // Now create the unique index - MUST succeed without errors
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_attendance_student_date_unique ON ${AppConstants.tableAttendance} (student_id, date)',
      );

      final postCheck = await db.query(AppConstants.tableAttendance, where: 'student_id = ?', whereArgs: ['s_dup']);
      expect(postCheck.length, equals(1));
      final merged = postCheck.first;
      expect(merged['date'], equals('2026-09-25'));
      // Data from BOTH duplicate records was preserved!
      expect(merged['homework_done'], equals(1));
      expect(merged['homework_status'], equals('done'));
      expect(merged['recitation_rating'], equals('ممتاز'));
      expect((merged['recitation_points'] as num).toDouble(), equals(10.0));
      expect(merged['note'], contains('ملاحظة صباحية'));
      expect(merged['note'], contains('ملاحظة مسائية'));
    });

    test('ATTENDANCE PROVIDER: Status cycle, double-tap prevention & counts', () async {
      final group = GroupModel(
        id: 'grp_prov',
        name: 'مجموعة المتابعة',
        type: GroupType.center,
        subject: 'لغة عربية',
        days: const [GroupDay(day: 'الخميس', time: '17:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      final s1 = StudentModel(
        id: 's_p1',
        name: 'محمود حسن',
        groupId: group.id,
        phone: '01011111111',
        parentPhone: '01022222222',
        level: 1,
        createdAt: DateTime.now(),
      );
      final s2 = StudentModel(
        id: 's_p2',
        name: 'خالد وليد',
        groupId: group.id,
        phone: '01033333333',
        parentPhone: '01044444444',
        level: 1,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(s1);
      await studentRepo.insert(s2);

      final provider = AttendanceProvider(
        repo: attendanceRepo,
        studentRepo: studentRepo,
      );

      final sessionDate = DateTime(2026, 9, 25);
      await provider.loadForGroup(group.id, date: sessionDate);

      expect(provider.entries.length, equals(2));
      expect(provider.presentCount, equals(2));
      expect(provider.absentCount, equals(0));
      expect(provider.excusedCount, equals(0));

      final s1Index = provider.entries.indexWhere((e) => e.student.id == s1.id);
      final s2Index = provider.entries.indexWhere((e) => e.student.id == s2.id);

      // Cycle s1: present -> absent -> present (toggle)
      provider.cycleStatus(s1Index);
      expect(provider.entries[s1Index].status, equals(AttendanceStatus.absent));
      expect(provider.presentCount, equals(1));
      expect(provider.absentCount, equals(1));

      provider.cycleStatus(s1Index);
      expect(provider.entries[s1Index].status, equals(AttendanceStatus.present));
      expect(provider.presentCount, equals(2));
      expect(provider.absentCount, equals(0));

      // Set explicit status for s2
      provider.setStatus(s2Index, AttendanceStatus.excused);
      expect(provider.entries[s2Index].status, equals(AttendanceStatus.excused));
      expect(provider.excusedCount, equals(1));

      // Save to database
      final savedOk = await provider.save();
      expect(savedOk, isTrue);

      final savedFromDb = await attendanceRepo.getByGroupAndDate(group.id, sessionDate);
      expect(savedFromDb.length, equals(2));
      final s1Db = savedFromDb.firstWhere((r) => r.studentId == s1.id);
      final s2Db = savedFromDb.firstWhere((r) => r.studentId == s2.id);
      expect(s1Db.status, equals(AttendanceStatus.present));
      expect(s2Db.status, equals(AttendanceStatus.excused));

      // Double tap / repeated save protection:
      // Calling save again quickly is debounced (returns false) and DB still has exactly 2 records
      final secondSave = await provider.save();
      expect(secondSave, isFalse);
      final totalRecords = await db.query(AppConstants.tableAttendance, where: 'group_id = ?', whereArgs: [group.id]);
      expect(totalRecords.length, equals(2));
    });
  });
}
