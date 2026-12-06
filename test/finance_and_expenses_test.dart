import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/expense_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/repositories/expense_repository.dart';
import 'package:helper/features/finance/finance_provider.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('ExpenseModel & ExpenseRepository Tests', () {
    late Database db;
    late DatabaseHelper dbHelper;
    late ExpenseRepository expenseRepo;

    setUp(() async {
      db = await openDatabase(
        inMemoryDatabasePath,
        version: 1,
        onCreate: (db, version) async {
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
      expenseRepo = ExpenseRepository(db: dbHelper);
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('ExpenseModel serialization and deserialization preserves all fields', () {
      final now = DateTime(2026, 9, 27, 10, 30);
      final expense = ExpenseModel(
        id: 'exp-1',
        title: 'إيجار قاعة أكتوبر',
        amount: 1500.0,
        category: ExpenseCategory.general,
        groupId: 'grp-1',
        groupName: 'مجموعة الأبطال',
        date: now,
        notes: 'تم الدفع نقداً لإدارة السنتر',
        createdAt: now,
      );

      final map = expense.toMap();
      expect(map['title'], 'إيجار قاعة أكتوبر');
      expect(map['amount'], 1500.0);
      expect(map['category'], 'general');
      expect(map['group_id'], 'grp-1');

      final restored = ExpenseModel.fromMap(map);
      expect(restored.id, 'exp-1');
      expect(restored.amount, 1500.0);
      expect(restored.category, ExpenseCategory.general);
      expect(restored.groupName, 'مجموعة الأبطال');
    });

    test('ExpenseRepository inserts, retrieves, updates, and deletes expenses correctly', () async {
      final exp1 = ExpenseModel(
        id: 'e-1',
        title: 'تصوير مذكرات',
        amount: 350.0,
        category: ExpenseCategory.general,
        date: DateTime(2026, 9, 15),
        createdAt: DateTime.now(),
      );

      final exp2 = ExpenseModel(
        id: 'e-2',
        title: 'هدايا تفوق',
        amount: 200.0,
        category: ExpenseCategory.other,
        date: DateTime(2026, 9, 20),
        createdAt: DateTime.now(),
      );

      await expenseRepo.insert(exp1);
      await expenseRepo.insert(exp2);

      final septExpenses = await expenseRepo.getByMonth(9, 2026);
      expect(septExpenses.length, 2);

      final total = await expenseRepo.getTotalForMonth(9, 2026);
      expect(total, 550.0);

      // Update exp1
      final updated = exp1.copyWith(amount: 400.0);
      await expenseRepo.update(updated);

      final newTotal = await expenseRepo.getTotalForMonth(9, 2026);
      expect(newTotal, 600.0);

      // Delete exp2
      await expenseRepo.delete(exp2.id);
      final remaining = await expenseRepo.getByMonth(9, 2026);
      expect(remaining.length, 1);
      expect(remaining.first.id, 'e-1');
    });
  });

  group('Per-Session Attendance & Financial Integration Tests', () {
    test('StudentPaymentStatus calculates effective due and remaining based on attended sessions', () {
      final student = StudentModel(
        id: 's-1',
        name: 'عمرو دياب',
        groupId: 'grp-sess',
        phone: '01011111111',
        parentPhone: '01022222222',
        level: 1,
        paymentMode: 'per_session',
        createdAt: DateTime.now(),
      );

      // Session price is 50 EGP, student attended 4 sessions => due is 200 EGP
      const sessionPrice = 50.0;
      const attendedCount = 4;
      final customDue = student.calculateDueAmount(attendedCount * sessionPrice);

      final status = StudentPaymentStatus(
        student: student,
        paymentType: PaymentType.partial,
        amountPaid: 150.0,
        attendedSessionsCount: attendedCount,
        customDue: customDue,
      );

      expect(status.effectiveDue(sessionPrice), 200.0);
      expect(status.remaining(sessionPrice), 50.0);
      expect(status.isPaid(sessionPrice), isFalse);

      // When paid in full
      status.amountPaid = 200.0;
      status.paymentType = PaymentType.full;
      expect(status.remaining(sessionPrice), 0.0);
      expect(status.isPaid(sessionPrice), isTrue);
    });

    test('Student with customDue is NOT considered paid if attendance increases', () {
      final student = StudentModel(
        id: 's-2',
        name: 'كريم محمود',
        groupId: 'grp-sess',
        phone: '01011111112',
        parentPhone: '01022222223',
        level: 1,
        paymentMode: 'per_session',
        createdAt: DateTime.now(),
      );

      // Student paid 50 for 1 session earlier and was marked full
      final status = StudentPaymentStatus(
        student: student,
        paymentType: PaymentType.full,
        amountPaid: 50.0,
        attendedSessionsCount: 2, // Now attended 2 sessions
        customDue: 100.0, // Now owes 100
      );

      // Since customDue is 100 and amountPaid is 50, isPaid should be false
      expect(status.isPaid(50.0), isFalse);
      expect(status.remaining(50.0), 50.0);
    });

    test('GroupPaymentSummary paidCount and unpaidCount accurately reflect per-session statuses', () {
      final s1 = StudentModel(
        id: 's-a',
        name: 'طالب 1',
        groupId: 'g-1',
        phone: '0100',
        parentPhone: '0101',
        level: 1,
        paymentMode: 'per_session',
        createdAt: DateTime.now(),
      );
      final s2 = StudentModel(
        id: 's-b',
        name: 'طالب 2 (معفي)',
        groupId: 'g-1',
        phone: '0102',
        parentPhone: '0103',
        level: 1,
        discountType: 'exempt',
        paymentMode: 'per_session',
        createdAt: DateTime.now(),
      );
      final s3 = StudentModel(
        id: 's-c',
        name: 'طالب 3 (غير مسدد)',
        groupId: 'g-1',
        phone: '0104',
        parentPhone: '0105',
        level: 1,
        paymentMode: 'per_session',
        createdAt: DateTime.now(),
      );

      final summary = GroupPaymentSummary(
        groupId: 'g-1',
        groupName: 'مجموعة الحصة',
        paymentMode: 'per_session',
        monthlyPrice: 0,
        sessionPrice: 40.0,
        studentStatuses: [
          StudentPaymentStatus(
            student: s1,
            paymentType: PaymentType.full,
            amountPaid: 80.0,
            attendedSessionsCount: 2,
            customDue: 80.0,
          ),
          StudentPaymentStatus(
            student: s2,
            paymentType: PaymentType.unpaid,
            amountPaid: 0.0,
            attendedSessionsCount: 2,
            customDue: 0.0,
          ),
          StudentPaymentStatus(
            student: s3,
            paymentType: PaymentType.unpaid,
            amountPaid: 0.0,
            attendedSessionsCount: 2,
            customDue: 80.0,
          ),
        ],
      );

      expect(summary.totalCount, 3);
      expect(summary.paidCount, 2); // s1 (paid) + s2 (exempt)
      expect(summary.unpaidCount, 1); // s3 (unpaid)
      expect(summary.expected, 160.0);
      expect(summary.collected, 80.0);
      expect(summary.remaining, 80.0);
      expect(summary.collectionRate, 0.5);
    });

    test('Per-session payment states: unpaid, partial, and full settlement', () {
      final student = StudentModel(
        id: 's-test',
        name: 'طالب تجريبي',
        groupId: 'g-test',
        phone: '0100',
        parentPhone: '0101',
        level: 1,
        paymentMode: 'per_session',
        createdAt: DateTime.now(),
      );

      // Case 1: لم يدفع شيئاً (حضر 0 حصص، سعر الحصة 30) -> غير مسدد، المتبقي 30
      final unpaidStatus = StudentPaymentStatus(
        student: student,
        paymentType: PaymentType.unpaid,
        amountPaid: 0.0,
        attendedSessionsCount: 0,
      );
      expect(unpaidStatus.effectiveDue(30.0), 30.0);
      expect(unpaidStatus.remaining(30.0), 30.0);
      expect(unpaidStatus.isPaid(30.0), isFalse);

      // Case 2: دفع جزء (حضر حصتين، المستحق 60، دفع 25) -> غير مسدد، المتبقي 35
      final partialStatus = StudentPaymentStatus(
        student: student,
        paymentType: PaymentType.partial,
        amountPaid: 25.0,
        attendedSessionsCount: 2,
        customDue: 60.0,
      );
      expect(partialStatus.effectiveDue(30.0), 60.0);
      expect(partialStatus.remaining(30.0), 35.0);
      expect(partialStatus.isPaid(30.0), isFalse);

      // Case 3: دفع بالكامل (حضر حصتين، المستحق 60، دفع 60) -> مسدد، المتبقي 0
      final fullStatus = StudentPaymentStatus(
        student: student,
        paymentType: PaymentType.full,
        amountPaid: 60.0,
        attendedSessionsCount: 2,
        customDue: 60.0,
      );
      expect(fullStatus.effectiveDue(30.0), 60.0);
      expect(fullStatus.remaining(30.0), 0.0);
      expect(fullStatus.isPaid(30.0), isTrue);
    });
  });
}
