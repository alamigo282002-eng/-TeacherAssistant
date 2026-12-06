import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/payment_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/payment_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Phase 6: Financial Reports & Payment Management Tests', () {
    late Database db;
    late DatabaseHelper dbHelper;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late PaymentRepository paymentRepo;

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
              grade TEXT DEFAULT '',
              color_value INTEGER,
              notes TEXT DEFAULT '',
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
        },
      );

      dbHelper = DatabaseHelper();
      DatabaseHelper.setMockDatabase(db);
      groupRepo = GroupRepository(db: dbHelper);
      studentRepo = StudentRepository(db: dbHelper);
      paymentRepo = PaymentRepository(db: dbHelper);
    });

    tearDown(() async {
      DatabaseHelper.setMockDatabase(null);
      await db.close();
    });

    test('Financial calculations: Expected, Collected, Remaining, and Collection Rate', () async {
      final group = GroupModel(
        id: 'grp-fin-1',
        name: 'مجموعة التفوق',
        type: GroupType.center,
        subject: 'رياضيات',
        monthlyPrice: 300,
        days: const [GroupDay(day: 'السبت', time: '10:00')],
        createdAt: DateTime.now(),
      );
      await groupRepo.insert(group);

      // Student 1: Normal (300 due, paid 300)
      final s1 = StudentModel(
        id: 's-f1',
        name: 'كريم وائل',
        groupId: group.id,
        phone: '01011111111',
        parentPhone: '01022222222',
        level: 1,
        createdAt: DateTime.now(),
      );
      // Student 2: Partial (300 due, paid 100, remaining 200)
      final s2 = StudentModel(
        id: 's-f2',
        name: 'رنا حسام',
        groupId: group.id,
        phone: '01033333333',
        parentPhone: '01044444444',
        level: 1,
        createdAt: DateTime.now(),
      );
      // Student 3: Fixed discount of 50 (250 due, paid 0)
      final s3 = StudentModel(
        id: 's-f3',
        name: 'محمد شريف',
        groupId: group.id,
        phone: '01055555555',
        parentPhone: '01066666666',
        level: 1,
        discountType: 'fixed',
        discountAmount: 50,
        discountReason: 'خصم تفوق',
        createdAt: DateTime.now(),
      );
      // Student 4: Fully Exempt (0 due, paid 0)
      final s4 = StudentModel(
        id: 's-f4',
        name: 'أمل سامي',
        groupId: group.id,
        phone: '01077777777',
        parentPhone: '01088888888',
        level: 1,
        discountType: 'exempt',
        discountReason: 'حالة خاصة',
        createdAt: DateTime.now(),
      );

      await studentRepo.insert(s1);
      await studentRepo.insert(s2);
      await studentRepo.insert(s3);
      await studentRepo.insert(s4);

      // Insert Payments for month 9 / 2026
      await paymentRepo.upsert(PaymentModel(
        id: 'p-1',
        studentId: s1.id,
        groupId: group.id,
        month: 9,
        year: 2026,
        amount: 300,
        totalDue: 300,
        type: PaymentType.full,
        date: DateTime(2026, 9, 2),
      ));
      await paymentRepo.upsert(PaymentModel(
        id: 'p-2',
        studentId: s2.id,
        groupId: group.id,
        month: 9,
        year: 2026,
        amount: 100,
        totalDue: 300,
        type: PaymentType.partial,
        date: DateTime(2026, 9, 5),
      ));

      final provider = FinanceProvider(
        groupRepo: groupRepo,
        studentRepo: studentRepo,
        paymentRepo: paymentRepo,
      );

      await provider.loadForMonth(9, 2026);

      // Expected: s1 (300) + s2 (300) + s3 (250) + s4 (0) = 850
      expect(provider.totalExpected, 850.0);

      // Collected: s1 (300) + s2 (100) = 400
      expect(provider.totalCollected, 400.0);

      // Remaining: 850 - 400 = 450
      expect(provider.totalRemaining, 450.0);

      // Collection Rate: 400 / 850 ≈ 0.4705 (47%)
      expect(provider.overallRate, closeTo(400 / 850, 0.01));
    });

    test('Filter tab logic: unpaid, paid, and discounts/exemptions', () async {
      final summary = GroupPaymentSummary(
        groupId: 'g-test',
        groupName: 'فصل الاختبار',
        monthlyPrice: 200,
        studentStatuses: [
          // 1. Paid student
          StudentPaymentStatus(
            student: StudentModel(
              id: 's-paid', name: 'علي حسن', groupId: 'g-test',
              phone: '0101', parentPhone: '0102', level: 1, createdAt: DateTime.now(),
            ),
            amountPaid: 200,
            paymentType: PaymentType.full,
          ),
          // 2. Unpaid student
          StudentPaymentStatus(
            student: StudentModel(
              id: 's-unpaid', name: 'أحمد سعيد', groupId: 'g-test',
              phone: '0103', parentPhone: '0104', level: 1, createdAt: DateTime.now(),
            ),
            amountPaid: 0,
            paymentType: PaymentType.unpaid,
          ),
          // 3. Discount student (partially paid)
          StudentPaymentStatus(
            student: StudentModel(
              id: 's-disc', name: 'مريم جاد', groupId: 'g-test',
              phone: '0105', parentPhone: '0106', level: 1,
              discountType: 'fixed', discountAmount: 50, createdAt: DateTime.now(),
            ),
            amountPaid: 50,
            paymentType: PaymentType.partial,
          ),
          // 4. Exempt student
          StudentPaymentStatus(
            student: StudentModel(
              id: 's-exempt', name: 'ياسين كريم', groupId: 'g-test',
              phone: '0107', parentPhone: '0108', level: 1,
              discountType: 'exempt', createdAt: DateTime.now(),
            ),
            amountPaid: 0,
            paymentType: PaymentType.unpaid,
          ),
        ],
      );

      // Unpaid Tab: should show unpaid & partial students (excluding exempts)
      final unpaid = summary.studentStatuses
          .where((s) => s.paymentType != PaymentType.full && !s.student.isExempt)
          .toList();
      expect(unpaid.length, 2);
      expect(unpaid.map((s) => s.student.id), containsAll(['s-unpaid', 's-disc']));

      // Paid Tab: should show fully paid or exempt students
      final paid = summary.studentStatuses
          .where((s) => s.paymentType == PaymentType.full || s.student.isExempt)
          .toList();
      expect(paid.length, 2);
      expect(paid.map((s) => s.student.id), containsAll(['s-paid', 's-exempt']));

      // Discounts Tab: should show students with discounts or exemptions
      final discounts = summary.studentStatuses
          .where((s) => s.student.hasDiscount || s.student.isExempt)
          .toList();
      expect(discounts.length, 2);
      expect(discounts.map((s) => s.student.id), containsAll(['s-disc', 's-exempt']));
    });

    test('Recording student payment with date, amount, and payment type', () async {
      final student = StudentModel(
        id: 'st-rec',
        name: 'طارق عبد الله',
        groupId: 'grp-rec',
        phone: '01000000000',
        parentPhone: '01000000001',
        level: 1,
        createdAt: DateTime.now(),
      );
      await studentRepo.insert(student);

      final payDate = DateTime(2026, 9, 10, 14, 30);
      final payment = PaymentModel(
        id: 'pay-rec-1',
        studentId: student.id,
        groupId: 'grp-rec',
        month: 9,
        year: 2026,
        amount: 250,
        totalDue: 250,
        type: PaymentType.full,
        date: payDate,
      );

      await paymentRepo.upsert(payment);

      final retrieved = await paymentRepo.getForStudent(student.id, 9, 2026);
      expect(retrieved, isNotNull);
      expect(retrieved!.amount, 250);
      expect(retrieved.type, PaymentType.full);
      expect(retrieved.totalDue, 250);
    });
  });
}
