import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/utils/date_helper.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/repositories/attendance_repository.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/note_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:helper/features/home/home_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('HomeProvider Today-Only Sessions Tests', () {
    late Database db;
    late DatabaseHelper dbHelper;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late AttendanceRepository attendanceRepo;
    late NoteRepository noteRepo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await openDatabase(
        inMemoryDatabasePath,
        version: AppConstants.dbVersion,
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
              status TEXT NOT NULL,
              note TEXT,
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
              created_at TEXT NOT NULL,
              updated_at TEXT
            )
          ''');
        },
      );
      DatabaseHelper.setMockDatabase(db);
      dbHelper = DatabaseHelper();
      groupRepo = GroupRepository(db: dbHelper);
      studentRepo = StudentRepository(db: dbHelper);
      attendanceRepo = AttendanceRepository(db: dbHelper);
      noteRepo = NoteRepository(db: dbHelper);
    });

    tearDown(() async {
      await db.close();
    });

    test('HomeProvider only shows upcoming sessions on the SAME day and does NOT look ahead to tomorrow', () async {
      final now = DateTime.now();
      final todayName = AppDateUtils.todayArabicDayName();
      final tomorrow = now.add(const Duration(days: 1));
      final tomorrowName = AppDateUtils.arabicDayName(tomorrow);

      // Group 1: scheduled today in the future (23:59)
      final groupToday = GroupModel(
        id: 'group_today',
        name: 'مجموعة اليوم',
        type: GroupType.center,
        days: [GroupDay(day: todayName, time: '23:59')],
        monthlyPrice: 150,
        createdAt: now,
      );
      await db.insert(AppConstants.tableGroups, groupToday.toMap());

      // Group 2: scheduled tomorrow morning (09:00)
      final groupTomorrow = GroupModel(
        id: 'group_tomorrow',
        name: 'مجموعة بكرة',
        type: GroupType.center,
        days: [GroupDay(day: tomorrowName, time: '09:00')],
        monthlyPrice: 150,
        createdAt: now,
      );
      await db.insert(AppConstants.tableGroups, groupTomorrow.toMap());

      final homeP = HomeProvider(
        groupRepo: groupRepo,
        studentRepo: studentRepo,
        attendanceRepo: attendanceRepo,
        noteRepo: noteRepo,
      );

      await homeP.loadData();

      // todaysGroups must only contain today's group
      expect(homeP.todaysGroups.length, 1);
      expect(homeP.todaysGroups.first.id, 'group_today');

      // nextSession must be today's group
      expect(homeP.nextSession, isNotNull);
      expect(homeP.nextSession!.group.id, 'group_today');
      expect(homeP.nextSession!.dayTimingLabel, 'اليوم');

      // activeSessions must only contain today's group
      expect(homeP.activeSessions.length, 1);
      expect(homeP.activeSessions.first.group.id, 'group_today');
    });

    test('When all sessions today have passed, HomeProvider does NOT display tomorrow sessions in activeSessions or nextSession', () async {
      final now = DateTime.now();
      final todayName = AppDateUtils.todayArabicDayName();
      final tomorrow = now.add(const Duration(days: 1));
      final tomorrowName = AppDateUtils.arabicDayName(tomorrow);

      // Group 1: scheduled today in the past (00:01 AM)
      final groupTodayPast = GroupModel(
        id: 'group_today_past',
        name: 'حصة اليوم المنتهية',
        type: GroupType.center,
        days: [GroupDay(day: todayName, time: '00:01')],
        monthlyPrice: 150,
        createdAt: now,
      );
      await db.insert(AppConstants.tableGroups, groupTodayPast.toMap());

      // Group 2: scheduled tomorrow morning (09:00)
      final groupTomorrow = GroupModel(
        id: 'group_tomorrow',
        name: 'مجموعة بكرة',
        type: GroupType.center,
        days: [GroupDay(day: tomorrowName, time: '09:00')],
        monthlyPrice: 150,
        createdAt: now,
      );
      await db.insert(AppConstants.tableGroups, groupTomorrow.toMap());

      final homeP = HomeProvider(
        groupRepo: groupRepo,
        studentRepo: studentRepo,
        attendanceRepo: attendanceRepo,
        noteRepo: noteRepo,
      );

      await homeP.loadData();

      // Today has 1 group in todaysGroups
      expect(homeP.todaysGroups.length, 1);
      expect(homeP.todaysGroups.first.id, 'group_today_past');

      // Since today's session already passed and tomorrow should NOT be displayed on Home:
      // activeSessions must be empty!
      expect(homeP.activeSessions, isEmpty);

      // nextSession must be null!
      expect(homeP.nextSession, isNull);
    });

    test('When today has NO sessions at all, HomeProvider activeSessions and nextSession remain empty/null', () async {
      final now = DateTime.now();
      final tomorrow = now.add(const Duration(days: 1));
      final tomorrowName = AppDateUtils.arabicDayName(tomorrow);

      // Only a group for tomorrow
      final groupTomorrow = GroupModel(
        id: 'group_tomorrow_only',
        name: 'مجموعة بكرة فقط',
        type: GroupType.center,
        days: [GroupDay(day: tomorrowName, time: '16:00')],
        monthlyPrice: 150,
        createdAt: now,
      );
      await db.insert(AppConstants.tableGroups, groupTomorrow.toMap());

      final homeP = HomeProvider(
        groupRepo: groupRepo,
        studentRepo: studentRepo,
        attendanceRepo: attendanceRepo,
        noteRepo: noteRepo,
      );

      await homeP.loadData();

      // Todays groups is empty
      expect(homeP.todaysGroups, isEmpty);

      // No active sessions and no next session shown on Home
      expect(homeP.activeSessions, isEmpty);
      expect(homeP.nextSession, isNull);
    });
  });
}
