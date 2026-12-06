// اختبار ثبات السداد — MOD-05 (FIN-01)
//
// يقيس ما الذي يجب أن يحدث في جدولي المالية:
//   payments            → رصيد الشهر (مصدر الحقيقة)
//   payment_transactions → سجل الحركات (ما يراه المعلم)
//
// القواعد:
//   1. حفظ نفس المبلغ مرتين  ⇒ حركة واحدة فقط، والرصيد يبقى كما هو.
//   2. زيادة المبلغ           ⇒ حركة بقيمة الفرق فقط (لا المبلغ كاملًا).
//   3. إلغاء السداد          ⇒ حركة سالبة بقيمة ما سُدِّد، والرصيد صفر.
//   4. الحارس موجود داخل معاملة SQLite (لا يعتمد على منعٍ في الذاكرة).
//
// ملاحظة (ARCH-07): كل كتابة محلية تُتبع بمزامنة سحابية تنادي `FirebaseFirestore.instance`
// وهو غير مهيّأ في بيئة الاختبار ⇒ الاستثناء يُ thrown بعد نجاح كتابة SQLite.
// لذلك نتحقق من **حالة قاعدة البيانات** (وهي العقد الحقيقي)، ونلتقط الاستثناء.
// اختبار الـ enumexists في آخر الملف عبر مستودع بديل بلا مزامنة.
//
// التشغيل: C:/flutter/bin/flutter test test/finance_payment_idempotency_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/payment_model.dart';
import 'package:helper/data/models/payment_transaction_model.dart';
import 'package:helper/data/repositories/payment_repository.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const studentId = 'stu-idem';
const groupId = 'grp-idem';

Future<Database> createSchema(Database db) async {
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
  return db;
}

/// يحفظ مبلغًا معيّنًا لشهر ثابت (سبتمبر 2026) دون الاعتماد على `DateTime.now()`.
Future<void> save(
  FinanceProvider provider, {
  required double amount,
  required PaymentType type,
  double due = 500,
  DateTime? date,
}) async {
  try {
    await provider.setPaymentExact(
      studentId: studentId,
      groupId: groupId,
      type: type,
      totalDue: due,
      exactAmountPaid: amount,
      overrideMonth: 9,
      overrideYear: 2026,
      paymentDate: date ?? DateTime(2026, 9, 15),
    );
  } catch (_) {
    // ARCH-07 (Firebase غير مهيّأ) — الكتابة في SQLite تتم قبل المزامنة،
    // فالبيانات محفوظة ونتحقق منها من القاعدة مباشرة.
  }
}

Future<List<Map<String, dynamic>>> movements(Database db) => db.query(
      AppConstants.tablePaymentTransactions,
      where: 'student_id = ?',
      whereArgs: [studentId],
    );

Future<double> balance(Database db) async {
  final rows = await db.query(
    AppConstants.tablePayments,
    where: 'student_id = ?',
    whereArgs: [studentId],
  );
  return (rows.first['amount'] as num).toDouble();
}

/// مستودع بديل: يقرأ نتيجة الحارس من القاعدة نفسها بعد كتابة SQLite،
/// فيتحقق من قيمة `PaymentSaveResult` التي يرجعها الـ Provider دون مزامنة سحابية.
class _OfflinePaymentRepository extends PaymentRepository {
  _OfflinePaymentRepository({required this.db}) : super(db: DatabaseHelper());

  final Database db;

  @override
  Future<PaymentRecordResult> recordTransaction(
    PaymentModel payment,
    PaymentTransactionModel transaction,
  ) async {
    final before = await _movementTotal();
    try {
      return await super.recordTransaction(payment, transaction);
    } catch (_) {
      // ARCH-07: المزامنة السحابية ترمي بعد نجاح كتابة SQLite ⇒ الفرق محسوب من القاعدة
      return PaymentRecordResult(
        paymentId: payment.id,
        transactionId: null,
        movementAmount: (await _movementTotal()) - before,
      );
    }
  }

  Future<double> _movementTotal() async {
    final rows = await db.query(
      AppConstants.tablePaymentTransactions,
      where: 'student_id = ?',
      whereArgs: [studentId],
    );
    return rows.fold<double>(0, (sum, r) => sum + (r['amount'] as num).toDouble());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Database db;

  setUp(() async {
    db = await openDatabase(
      inMemoryDatabasePath,
      version: AppConstants.dbVersion,
      onCreate: (db, version) async => createSchema(db),
    );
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
    DatabaseHelper.setMockDatabase(db);
  });

  tearDown(() async {
    DatabaseHelper.setMockDatabase(null);
    await db.close();
  });

  test('حفظ نفس المبلغ مرتين يُنتج حركة واحدة والرصيد صحيح', () async {
    final provider = FinanceProvider(paymentRepo: PaymentRepository(db: DatabaseHelper()));

    await save(provider, amount: 500, type: PaymentType.full);
    await save(provider, amount: 500, type: PaymentType.full);

    final txns = await movements(db);
    expect(txns.length, 1, reason: 'سجل الحركات يجب أن يحتوي حركة واحدة فقط');
    expect((txns.first['amount'] as num).toDouble(), 500.0);
    expect(await balance(db), 500.0, reason: 'الرصيد الشهري يبقى 500');
  });

  test('حفظ بلا تغيير لا يزيح تاريخ السداد المسجَّل', () async {
    final provider = FinanceProvider(paymentRepo: PaymentRepository(db: DatabaseHelper()));

    await save(provider, amount: 500, type: PaymentType.full, date: DateTime(2026, 9, 15));
    // إعادة الحفظ بنفس المبلغ في تاريخ لاحق ⇒ لا حركة جديدة ولا تزيح للتاريخ
    await save(provider, amount: 500, type: PaymentType.full, date: DateTime(2026, 9, 20));

    final rows = await db.query(
      AppConstants.tablePayments,
      where: 'student_id = ?',
      whereArgs: [studentId],
    );
    final storedDate = DateTime.parse(rows.first['date'] as String);

    expect((await movements(db)).length, 1, reason: 'لا حركة جديدة');
    expect(
      storedDate.year,
      2026,
    );
    expect(storedDate.month, 9);
    expect(storedDate.day, 15, reason: 'تاريخ السداد يبقى 15/9 لا 20/9');
  });

  test('زيادة المبلغ تُنتج حركة بالفرق فقط', () async {
    final provider = FinanceProvider(paymentRepo: PaymentRepository(db: DatabaseHelper()));

    await save(provider, amount: 300, type: PaymentType.partial);
    await save(provider, amount: 500, type: PaymentType.full);

    final txns = await movements(db);
    expect(txns.length, 2);
    expect((txns.first['amount'] as num).toDouble(), 300.0);
    expect(
      (txns.last['amount'] as num).toDouble(),
      200.0,
      reason: 'الحركة الثانية = الفرق (500 - 300) لا المبلغ كاملًا',
    );
    expect(await balance(db), 500.0);
  });

  test('إلغاء السداد يُنتج حركة سالبة والرصيد صفر', () async {
    final provider = FinanceProvider(paymentRepo: PaymentRepository(db: DatabaseHelper()));

    await save(provider, amount: 500, type: PaymentType.full);
    await save(provider, amount: 0, type: PaymentType.unpaid);

    final txns = await movements(db);
    expect(txns.length, 2);
    expect((txns.first['amount'] as num).toDouble(), 500.0);
    expect((txns.last['amount'] as num).toDouble(), -500.0);
    expect(await balance(db), 0.0);

    // إلغاء مكرّر ⇒ لا حركة ثالثة
    await save(provider, amount: 0, type: PaymentType.unpaid);
    expect((await movements(db)).length, 2);
  });

  test('مجموع الحركات يساوي الرصيد الشهري دائمًا (لا تفاوت بين السجلين)', () async {
    final provider = FinanceProvider(paymentRepo: PaymentRepository(db: DatabaseHelper()));

    await save(provider, amount: 200, type: PaymentType.partial);
    await save(provider, amount: 200, type: PaymentType.partial); // تكرار
    await save(provider, amount: 500, type: PaymentType.full);
    await save(provider, amount: 500, type: PaymentType.full); // تكرار
    await save(provider, amount: 0, type: PaymentType.unpaid);

    final txns = await movements(db);
    final logTotal = txns.fold<double>(0, (sum, t) => sum + (t['amount'] as num).toDouble());
    final paid = await balance(db);

    expect(logTotal, paid, reason: 'مجموع الحركات يجب أن يساوي الرصيد بلا تفاوت');
    expect(paid, 0.0);
  });

  test('الـ Provider يبلّغ «لم يتغيّر المبلغ» بدل نجاح كاذب', () async {
    // مستودع بديل بلا مزامنة سحابية حتى لا يرمي ARCH-07 استثناءً
    final repo = _OfflinePaymentRepository(db: db);
    final provider = FinanceProvider(paymentRepo: repo);

    final first = await provider.setPaymentExact(
      studentId: studentId,
      groupId: groupId,
      type: PaymentType.full,
      totalDue: 500,
      exactAmountPaid: 500,
      overrideMonth: 9,
      overrideYear: 2026,
      paymentDate: DateTime(2026, 9, 15),
    );
    final second = await provider.setPaymentExact(
      studentId: studentId,
      groupId: groupId,
      type: PaymentType.full,
      totalDue: 500,
      exactAmountPaid: 500,
      overrideMonth: 9,
      overrideYear: 2026,
      paymentDate: DateTime(2026, 9, 15),
    );

    expect(first, PaymentSaveResult.recorded);
    expect(
      second,
      PaymentSaveResult.unchanged,
      reason: 'إعادة حفظ نفس المبلغ ⇒ لم تتغيّر الحالة (لا نجاح كاذب في الواجهة)',
    );
  });

  test('سجل المعاملات والإحصاءات لا تتكرر عند نقل الطالب إلى مجموعة أخرى (P0-2a)', () async {
    const groupBId = 'grp-transfer-b';
    await db.insert(AppConstants.tableGroups, {
      'id': groupBId,
      'name': 'المجموعة الثانية',
      'type': 'سنتر',
      'subject': 'فيزياء',
      'created_at': DateTime.now().toIso8601String(),
    });

    final repo = PaymentRepository(db: DatabaseHelper());
    final payment = PaymentModel(
      id: 'pay-grp-a',
      studentId: studentId,
      groupId: groupId,
      month: 10,
      year: 2026,
      amount: 300,
      totalDue: 300,
      type: PaymentType.full,
      date: DateTime(2026, 10, 5),
    );
    final tx = PaymentTransactionModel(
      id: 'tx-grp-a',
      paymentId: payment.id,
      studentId: studentId,
      amount: 300,
      date: DateTime(2026, 10, 5),
      createdAt: DateTime(2026, 10, 5),
    );
    await repo.recordTransaction(payment, tx);

    // نقل الطالب للمجموعة الثانية مع بقاء دفعة أكتوبر مرتبطة بالمجموعة الأولى
    await db.update(
      AppConstants.tableStudents,
      {'group_id': groupBId},
      where: 'id = ?',
      whereArgs: [studentId],
    );

    final rows = await repo.getTransactionsWithDetails();
    expect(rows.length, 1, reason: 'المعاملة يجب أن تظهر مرة واحدة فقط لا مرتين');
    expect(rows.first['group_id'], groupId);
    expect(rows.first['group_name'], 'مجموعة الاختبار');

    final stats = await repo.getTransactionStats();
    expect(stats.count, 1);
    expect(stats.totalAmount, 300.0);

    final filteredA = await repo.getTransactionsWithDetails(groupId: groupId);
    final filteredB = await repo.getTransactionsWithDetails(groupId: groupBId);
    expect(filteredA.length, 1);
    expect(filteredB, isEmpty);
  });

  test('bulkRecordTransactions تمنع تكرار الحركات وتربط كل معاملة بمجموعتها بدقة (P0-2b)', () async {
    const groupBId = 'grp-bulk-b';
    await db.insert(AppConstants.tableGroups, {
      'id': groupBId,
      'name': 'مجموعة ب',
      'type': 'سنتر',
      'subject': 'كيمياء',
      'created_at': DateTime.now().toIso8601String(),
    });

    final repo = PaymentRepository(db: DatabaseHelper());
    final p1 = PaymentModel(
      id: 'p-bulk-1',
      studentId: studentId,
      groupId: groupId,
      month: 11,
      year: 2026,
      amount: 200,
      totalDue: 200,
      type: PaymentType.full,
      date: DateTime(2026, 11, 1),
    );
    final p2 = PaymentModel(
      id: 'p-bulk-2',
      studentId: studentId,
      groupId: groupBId,
      month: 11,
      year: 2026,
      amount: 350,
      totalDue: 350,
      type: PaymentType.full,
      date: DateTime(2026, 11, 1),
    );
    final t1 = PaymentTransactionModel(
      id: 'tx-bulk-1',
      paymentId: p1.id,
      studentId: studentId,
      amount: 200,
      date: DateTime(2026, 11, 1),
      createdAt: DateTime(2026, 11, 1),
    );
    final t2 = PaymentTransactionModel(
      id: 'tx-bulk-2',
      paymentId: p2.id,
      studentId: studentId,
      amount: 350,
      date: DateTime(2026, 11, 1),
      createdAt: DateTime(2026, 11, 1),
    );

    final firstResults = await repo.bulkRecordTransactions([p1, p2], [t1, t2]);
    expect(firstResults.every((r) => r.hasMovement), isTrue);

    final secondResults = await repo.bulkRecordTransactions(
      [p1, p2],
      [
        t1.copyWith(id: 'tx-bulk-1-dup'),
        t2.copyWith(id: 'tx-bulk-2-dup'),
      ],
    );
    expect(
      secondResults.every((r) => !r.hasMovement),
      isTrue,
      reason: 'إعادة السداد الجماعي بنفس القيم يجب ألا تكتب حركات مكررة',
    );

    final allTxns = await movements(db);
    expect(allTxns.length, 2);
    final txForP1 = allTxns.where((r) => r['payment_id'] == p1.id).toList();
    final txForP2 = allTxns.where((r) => r['payment_id'] == p2.id).toList();
    expect(txForP1.length, 1);
    expect(txForP2.length, 1);
    expect((txForP1.first['amount'] as num).toDouble(), 200.0);
    expect((txForP2.first['amount'] as num).toDouble(), 350.0);
  });
}
