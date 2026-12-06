import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/utils/pdf_generator.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:helper/features/certificates/certificate_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 7: Certificates & Leaderboard Honor Board Tests', () {
    late Database db;
    late DatabaseHelper dbHelper;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;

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
    });

    tearDown(() async {
      await db.close();
    });

    test('Automatic student ranking by points for Leaderboard honor board', () async {
      final group = GroupModel(
        id: 'g-honors',
        name: 'فصل الأوائل',
        type: GroupType.center,
        subject: 'كيمياء',
        days: const [GroupDay(day: 'الخميس', time: '16:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      final s1 = StudentModel(
        id: 'st-rank-1', name: 'أحمد المتفوق', groupId: group.id,
        phone: '0101', parentPhone: '0102', level: 1, points: 150, createdAt: DateTime.now(),
      );
      final s2 = StudentModel(
        id: 'st-rank-2', name: 'يوسف العبقري', groupId: group.id,
        phone: '0103', parentPhone: '0104', level: 1, points: 280, createdAt: DateTime.now(),
      );
      final s3 = StudentModel(
        id: 'st-rank-3', name: 'سارة الذكية', groupId: group.id,
        phone: '0105', parentPhone: '0106', level: 1, points: 210, createdAt: DateTime.now(),
      );
      final s4 = StudentModel(
        id: 'st-rank-4', name: 'نور النشيطة', groupId: group.id,
        phone: '0107', parentPhone: '0108', level: 1, points: 90, createdAt: DateTime.now(),
      );

      await studentRepo.insert(s1);
      await studentRepo.insert(s2);
      await studentRepo.insert(s3);
      await studentRepo.insert(s4);

      final top = await studentRepo.getTopByPoints(limit: 10);
      expect(top.length, 4);

      // Rank 1: yusuf (280 pts)
      expect(top[0].id, 'st-rank-2');
      expect(top[0].points, 280);

      // Rank 2: sarah (210 pts)
      expect(top[1].id, 'st-rank-3');
      expect(top[1].points, 210);

      // Rank 3: ahmed (150 pts)
      expect(top[2].id, 'st-rank-1');
      expect(top[2].points, 150);

      // Rank 4: noor (90 pts)
      expect(top[3].id, 'st-rank-4');
      expect(top[3].points, 90);
    });

    test('CertificateData builds with full Arabic metadata and templates', () {
      final cert = CertificateData(
        studentName: 'محمود أحمد إبراهيم',
        certificateTitle: 'شـهـادة تـقـديـر وتـفـوّق',
        groupName: 'الصف الثالث الثانوي - سنتر الأوائل',
        subject: 'اللغة العربية',
        teacherName: 'أ. أحمد علي',
        rankOrGrade: 'المركز الأول 🥇',
        reason: 'الحصول على الدرجة النهائية والالتزام المتميز بالحضور',
        quranVerse: '﴿ يَرْفَعِ اللَّهُ الَّذِينَ آمَنُوا مِنكُمْ وَالَّذِينَ أُوتُوا الْعِلْمَ دَرَجَاتٍ ﴾',
        dateStr: '2026/09/10',
        themeKey: 'gold',
      );

      expect(cert.studentName, 'محمود أحمد إبراهيم');
      expect(cert.certificateTitle, 'شـهـادة تـقـديـر وتـفـوّق');
      expect(cert.rankOrGrade, contains('المركز الأول'));
      expect(cert.quranVerse, contains('يَرْفَعِ'));
      expect(cert.themeKey, 'gold');
    });

    test('PdfGenerator generates valid Arabic Certificate PDF bytes', () async {
      final cert = CertificateData(
        studentName: 'سارة محمد حسن',
        certificateTitle: 'شـهـادة تـفـوق وتـكـريـم',
        groupName: 'مجموعة النخبة',
        subject: 'الفيزياء',
        teacherName: 'أ. محمود رضوان',
        rankOrGrade: 'الدرجة النهائية 💯',
        dateStr: '2026/09/10',
        themeKey: 'emerald',
      );

      final bytes = await PdfGenerator.generateCertificatePdfBytes(cert);
      expect(bytes, isNotEmpty);
      expect(bytes.length, greaterThan(1000));
    });
  });
}
