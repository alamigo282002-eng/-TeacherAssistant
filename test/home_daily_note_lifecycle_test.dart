import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/note_model.dart';
import 'package:helper/data/repositories/note_repository.dart';
import 'package:helper/features/home/home_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Home Daily Note Tests', () {
    late Database db;
    late DatabaseHelper dbHelper;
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
      noteRepo = NoteRepository(db: dbHelper);
    });

    tearDown(() async {
      await db.close();
    });

    test('Daily note is saved with today key and loaded properly', () async {
      final homeP = HomeProvider(noteRepo: noteRepo);
      await homeP.saveTodayNote('ملاحظة تجريبية لحصص اليوم');

      expect(homeP.todayNote, 'ملاحظة تجريبية لحصص اليوم');

      // Verify in DB
      final now = DateTime.now();
      final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final notes = await noteRepo.getByTarget('general', 'today_$todayKey');
      expect(notes.length, 1);
      expect(notes.first.content, 'ملاحظة تجريبية لحصص اليوم');
    });

    test('Old daily notes from previous days are preserved in notes section with their date', () async {
      // Insert a daily note from yesterday
      final yesterdayNote = NoteModel(
        id: 'old-note-1',
        type: 'general',
        targetId: 'today_2026-01-01',
        content: 'ملاحظة قديمة من أمس',
        category: 'daily',
        createdAt: DateTime(2026, 1, 1, 10, 30),
      );
      await noteRepo.insert(yesterdayNote);

      // Insert a regular general note
      final userNotebookNote = NoteModel(
        id: 'user-note-1',
        type: 'general',
        targetId: null,
        content: 'ملاحظة عامة للمدرس',
        category: 'general',
        createdAt: DateTime(2026, 1, 1),
      );
      await noteRepo.insert(userNotebookNote);

      // Verify both are present in DB
      var allNotes = await noteRepo.getAll();
      expect(allNotes.length, 2);

      // Create provider and call loadData()
      final homeP = HomeProvider(noteRepo: noteRepo);
      // Wait for loadData - home note should start empty for today
      await homeP.loadData();
      expect(homeP.todayNote, '');

      // Verify yesterday's daily note is KEPT in the database and visible for the notes section!
      allNotes = await noteRepo.getAll();
      expect(allNotes.length, 2);
      final preservedYesterdayNote = allNotes.firstWhere((n) => n.id == 'old-note-1');
      expect(preservedYesterdayNote.content, 'ملاحظة قديمة من أمس');
      expect(preservedYesterdayNote.category, 'daily');
      expect(preservedYesterdayNote.createdAt, DateTime(2026, 1, 1, 10, 30));
    });

    test('Saving empty note removes it from database and SharedPreferences', () async {
      final homeP = HomeProvider(noteRepo: noteRepo);
      await homeP.saveTodayNote('ملاحظة سريعة');
      expect(homeP.todayNote, 'ملاحظة سريعة');

      await homeP.clearTodayNote();
      expect(homeP.todayNote, '');

      final now = DateTime.now();
      final todayKey = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final notes = await noteRepo.getByTarget('general', 'today_$todayKey');
      expect(notes.isEmpty, true);
    });
  });
}
