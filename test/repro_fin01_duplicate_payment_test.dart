// اختبار إعادة إنتاج — FIN-01 (ROADMAP.md → MOD-05)
//
// الخلاصة: إعادة حفظ نفس مبلغ السداد تُنشئ معاملةً ثانية في جدول
// `payment_transactions` (سجل الحركات)، بينما يبقى جدول `payments`
// (الرصيد الشهري) صحيحًا — فالتكرار في السجل فقط، لا في أرقام المالية.
//
//   lib/features/finance/finance_provider.dart:369-377   ← حساب قيمة المعاملة
//   lib/data/repositories/payment_repository.dart:142-149  ← تحديث صف payments (لا تضاعف)
//   lib/data/repositories/payment_repository.dart:152-157  ← إدراج صف معاملة جديد دائمًا
//
// التشغيل: C:/flutter/bin/flutter test test/repro_fin01_duplicate_payment_test.dart
// النتيجة المتوقعة الآن: اختبار واحد ينجح (الرصيد) وواحد يفشل (السجل مكرّر).
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/repositories/payment_repository.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const studentId = 'stu-fin01';
const groupId = 'grp-fin01';

Future<Database> openTestDb() async {
  final db = await openDatabase(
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
          profile_id TEXT NOT NULL DEFAULT '',
          created_at TEXT NOT NULL,
          FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id)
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
          date TEXT NOT NULL,
          FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id),
          FOREIGN KEY (group_id) REFERENCES ${AppConstants.tableGroups}(id)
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
          created_at TEXT NOT NULL,
          FOREIGN KEY (payment_id) REFERENCES ${AppConstants.tablePayments}(id),
          FOREIGN KEY (student_id) REFERENCES ${AppConstants.tableStudents}(id)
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
  DatabaseHelper.setMockDatabase(db);
  await db.insert(AppConstants.tableGroups, {
    'id': groupId,
    'name': 'مجموعة الاختبار',
    'type': 'حضوري',
    'subject': 'رياضيات',
    'created_at': '2026-09-01T00:00:00.000',
  });
  await db.insert(AppConstants.tableStudents, {
    'id': studentId,
    'name': 'طالب الاختبار',
    'group_id': groupId,
    'created_at': '2026-09-01T00:00:00.000',
  });
  return db;
}

/// يحفظ نفس مبلغ السداد مرتين (تسلسلًا) — كما يفعل المعلم عند تعديل السداد.
Future<void> saveTwice(FinanceProvider provider) async {
  for (var i = 0; i < 2; i++) {
    try {
      await provider.setPaymentExact(
        studentId: studentId,
        groupId: groupId,
        type: PaymentType.full,
        totalDue: 500,
        exactAmountPaid: 500,
        overrideMonth: 9,
        overrideYear: 2026,
        paymentDate: DateTime(2026, 9, 15),
      );
    } catch (_) {
      // ARCH-07 (Firebase غير مهيّأ) — نتجاهله هنا لأننا نختبر تكرار المعاملة فقط:
      // الكتابة في SQLite تتم قبل استدعاء المزامنة، فالبيانات محفوظة.
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('FIN-01/أ: الرصيد الشهري (payments) يبقى 500 — لا تضاعف في أرقام المالية', () async {
    final db = await openTestDb();
    final provider = FinanceProvider(paymentRepo: PaymentRepository(db: DatabaseHelper()));
    await saveTwice(provider);

    final payments = await db.query(
      AppConstants.tablePayments,
      where: 'student_id = ?',
      whereArgs: [studentId],
    );
    final balance = (payments.first['amount'] as num).toDouble();

    expect(payments.length, 1, reason: 'يجب أن يبقى صف دفع واحد لكل (طالب + مجموعة + شهر)');
    expect(balance, 500.0, reason: 'الرصيد الشهري يجب أن يبقى 500 — لا يتضاعف');

    await db.close();
    DatabaseHelper.setMockDatabase(null);
  });

  test('FIN-01/ب: سجل الحركات (payment_transactions) لا يتكرر عند إعادة الحفظ', () async {
    final db = await openTestDb();
    final provider = FinanceProvider(paymentRepo: PaymentRepository(db: DatabaseHelper()));
    await saveTwice(provider);

    final txns = await db.query(
      AppConstants.tablePaymentTransactions,
      where: 'student_id = ?',
      whereArgs: [studentId],
    );
    final logTotal = txns.fold<double>(0, (s, t) => s + (t['amount'] as num).toDouble());

    expect(
      txns.length,
      1,
      reason: 'FIN-01 مُؤكد: حفظ نفس المبلغ مرتين أنشأ ${txns.length} حركة في السجل '
          '(المتوقع 1) بمجموع $logTotal — بينما الرصيد الشهري ما زال 500. '
          'أي أن «سجل المدفوعات» يعرض 1000 والمالية تُظهر 500.',
    );

    await db.close();
    DatabaseHelper.setMockDatabase(null);
  });
}
