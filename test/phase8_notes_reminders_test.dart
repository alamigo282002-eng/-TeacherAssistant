import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/note_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/note_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 8: Reminders & Notes Center Tests', () {
    late Database db;
    late DatabaseHelper dbHelper;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late NoteRepository noteRepo;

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

      dbHelper = DatabaseHelper();
      DatabaseHelper.setMockDatabase(db);
      groupRepo = GroupRepository(db: dbHelper);
      studentRepo = StudentRepository(db: dbHelper);
      noteRepo = NoteRepository(db: dbHelper);
    });

    tearDown(() async {
      await db.close();
    });

    test('Create and retrieve general lesson ideas and teaching plans', () async {
      final note1 = NoteModel(
        id: 'n-gen-1',
        type: 'general',
        content: 'فكرة درس تجارب الكيمياء الحرارية باستخدام أمثلة واقعية',
        color: '#DCFCE7',
        isPinned: true,
        category: 'general',
        createdAt: DateTime.now(),
      );
      final note2 = NoteModel(
        id: 'n-gen-2',
        type: 'general',
        content: 'مراجعة واجبات الفصل الأول قبل بدء الوحدة الثانية',
        category: 'homework',
        createdAt: DateTime.now(),
      );

      await noteRepo.insert(note1);
      await noteRepo.insert(note2);

      final generalNotes = await noteRepo.getGeneralNotes();
      expect(generalNotes.length, 2);
      expect(generalNotes.any((n) => n.id == 'n-gen-1' && n.isPinned), isTrue);
    });

    test('Link note to a specific Class / Group', () async {
      final group = GroupModel(
        id: 'grp-notes',
        name: 'مجموعة النخبة',
        type: GroupType.center,
        subject: 'رياضيات',
        days: const [GroupDay(day: 'السبت', time: '12:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      final classNote = NoteModel(
        id: 'n-cls-1',
        type: 'group',
        targetId: group.id,
        content: 'تسليم كويز الجبر القادم يوم السبت والتأكيد على أولياء الأمور',
        category: 'exam',
        createdAt: DateTime.now(),
      );

      await noteRepo.insert(classNote);

      final groupNotes = await noteRepo.getByTarget('group', group.id);
      expect(groupNotes.length, 1);
      expect(groupNotes.first.content, contains('تسليم كويز الجبر'));
      expect(groupNotes.first.category, 'exam');
    });

    test('Link note to a specific Student and update content', () async {
      final student = StudentModel(
        id: 'st-notes',
        name: 'إبراهيم سامح',
        groupId: 'grp-any',
        phone: '0101',
        parentPhone: '0102',
        level: 1,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(student);

      final studentNote = NoteModel(
        id: 'n-std-1',
        type: 'student',
        targetId: student.id,
        content: 'يحتاج تركيز إضافي على مسائل الحركة المعجلة في خط مستقيم',
        category: 'behavior',
        createdAt: DateTime.now(),
      );

      await noteRepo.insert(studentNote);

      var fetched = await noteRepo.getByTarget('student', student.id);
      expect(fetched.length, 1);
      expect(fetched.first.content, contains('مسائل الحركة المعجلة'));

      // Update note
      final updated = studentNote.copyWith(
        content: 'تم إتقان مسائل الحركة المعجلة وتحسن الأداء بصورة ممتازة',
        color: '#DCFCE7',
        updatedAt: DateTime.now(),
      );
      await noteRepo.update(updated);

      fetched = await noteRepo.getByTarget('student', student.id);
      expect(fetched.first.content, contains('تم إتقان مسائل الحركة'));
      expect(fetched.first.color, '#DCFCE7');

      // Delete note
      await noteRepo.delete('n-std-1');
      fetched = await noteRepo.getByTarget('student', student.id);
      expect(fetched.isEmpty, isTrue);
    });
  });
}
