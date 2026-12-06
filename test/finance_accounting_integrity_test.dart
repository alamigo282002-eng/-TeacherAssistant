import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/attendance_model.dart';
import 'package:helper/data/models/expense_model.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/payment_model.dart';
import 'package:helper/data/models/payment_transaction_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/repositories/attendance_repository.dart';
import 'package:helper/data/repositories/expense_repository.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/payment_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:helper/features/finance/payment_history_screen.dart';
import 'package:helper/features/finance/session_payment_screen.dart';
import 'package:helper/features/finance/student_financial_details_screen.dart';
import 'package:helper/features/finance/subscriptions_screen.dart';

Future<Database> _createTestDatabase() async {
  final db = await openDatabase(
    inMemoryDatabasePath,
    version: AppConstants.dbVersion,
    onConfigure: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    },
    onCreate: (db, version) async {
      await DatabaseHelper().createSchemaForTest(db);
    },
  );
  DatabaseHelper.setMockDatabase(db);
  return db;
}

Widget _wrapScreen(Widget child, FinanceProvider provider) {
  return ChangeNotifierProvider<FinanceProvider>.value(
    value: provider,
    child: MaterialApp(
      theme: AppTheme.lightTheme(),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: child,
      ),
    ),
  );
}

Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    if (finder.evaluate().isNotEmpty) break;
  }
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _pumpAsyncWork(WidgetTester tester, {int ticks = 25}) async {
  for (var i = 0; i < ticks; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Requirement 1: Historical Collected Revenue in FinanceProvider', () {
    late Database db;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late PaymentRepository paymentRepo;
    late ExpenseRepository expenseRepo;
    late FinanceProvider provider;

    setUp(() async {
      db = await _createTestDatabase();
      groupRepo = GroupRepository();
      studentRepo = StudentRepository();
      paymentRepo = PaymentRepository();
      expenseRepo = ExpenseRepository();
      provider = FinanceProvider(
        paymentRepo: paymentRepo,
        groupRepo: groupRepo,
        studentRepo: studentRepo,
        expenseRepo: expenseRepo,
      );
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('preserves archived students and paused/ended groups in totalCollected without distorting totalExpected or totalRemaining', () async {
      const targetMonth = 9;
      const targetYear = 2026;
      final createdAt = DateTime(2026, 9, 1);

      final activeGroup = GroupModel(
        id: 'grp-active',
        name: 'المجموعة النشطة',
        type: GroupType.center,
        days: const [GroupDay(day: 'السبت', time: '16:00')],
        monthlyPrice: 200,
        status: GroupStatus.active,
        createdAt: createdAt,
      );
      final pausedGroup = GroupModel(
        id: 'grp-paused',
        name: 'المجموعة المتوقفة',
        type: GroupType.center,
        days: const [GroupDay(day: 'الأحد', time: '16:00')],
        monthlyPrice: 300,
        status: GroupStatus.paused,
        createdAt: createdAt,
      );
      final endedGroup = GroupModel(
        id: 'grp-ended',
        name: 'المجموعة المنتهية',
        type: GroupType.center,
        days: const [GroupDay(day: 'الاثنين', time: '16:00')],
        monthlyPrice: 250,
        status: GroupStatus.ended,
        createdAt: createdAt,
      );

      await groupRepo.insert(activeGroup);
      await groupRepo.insert(pausedGroup);
      await groupRepo.insert(endedGroup);

      // Active student 1: overpaid 250 against 200 due -> 0 remaining
      final sActivePaid = StudentModel(
        id: 's-act-1',
        name: 'طالب نشط مسدد',
        phone: '0101',
        parentPhone: '0102',
        level: 5,
        groupId: activeGroup.id,
        status: StudentStatus.active,
        createdAt: createdAt,
      );
      // Active student 2: unpaid 0 against 200 due -> 200 remaining
      final sActiveUnpaid = StudentModel(
        id: 's-act-2',
        name: 'طالب نشط متبقي عليه',
        phone: '0103',
        parentPhone: '0104',
        level: 5,
        groupId: activeGroup.id,
        status: StudentStatus.active,
        createdAt: createdAt,
      );
      // Archived student in active group: paid 180 in target month
      final sArchived = StudentModel(
        id: 's-arch-1',
        name: 'طالب مؤرشف',
        phone: '0105',
        parentPhone: '0106',
        level: 5,
        groupId: activeGroup.id,
        status: StudentStatus.archived,
        createdAt: createdAt,
      );
      // Student in paused group: paid 300 in target month
      final sPausedGrp = StudentModel(
        id: 's-paused-1',
        name: 'طالب مجموعة متوقفة',
        phone: '0107',
        parentPhone: '0108',
        level: 5,
        groupId: pausedGroup.id,
        status: StudentStatus.active,
        createdAt: createdAt,
      );
      // Student in ended group: paid 250 in target month
      final sEndedGrp = StudentModel(
        id: 's-ended-1',
        name: 'طالب مجموعة منتهية',
        phone: '0109',
        parentPhone: '0110',
        level: 5,
        groupId: endedGroup.id,
        status: StudentStatus.active,
        createdAt: createdAt,
      );

      await studentRepo.insert(sActivePaid);
      await studentRepo.insert(sActiveUnpaid);
      await studentRepo.insert(sArchived);
      await studentRepo.insert(sPausedGrp);
      await studentRepo.insert(sEndedGrp);

      await paymentRepo.upsert(PaymentModel(
        id: 'p-1',
        studentId: sActivePaid.id,
        groupId: activeGroup.id,
        month: targetMonth,
        year: targetYear,
        amount: 250,
        totalDue: 200,
        type: PaymentType.full,
        date: DateTime(2026, 9, 5),
      ));
      await paymentRepo.upsert(PaymentModel(
        id: 'p-2',
        studentId: sArchived.id,
        groupId: activeGroup.id,
        month: targetMonth,
        year: targetYear,
        amount: 180,
        totalDue: 200,
        type: PaymentType.partial,
        date: DateTime(2026, 9, 6),
      ));
      await paymentRepo.upsert(PaymentModel(
        id: 'p-3',
        studentId: sPausedGrp.id,
        groupId: pausedGroup.id,
        month: targetMonth,
        year: targetYear,
        amount: 300,
        totalDue: 300,
        type: PaymentType.full,
        date: DateTime(2026, 9, 7),
      ));
      await paymentRepo.upsert(PaymentModel(
        id: 'p-4',
        studentId: sEndedGrp.id,
        groupId: endedGroup.id,
        month: targetMonth,
        year: targetYear,
        amount: 250,
        totalDue: 250,
        type: PaymentType.full,
        date: DateTime(2026, 9, 8),
      ));

      await expenseRepo.insert(ExpenseModel(
        id: 'exp-1',
        title: 'إيجار القاعة',
        amount: 400,
        category: ExpenseCategory.general,
        date: DateTime(2026, 9, 10),
        createdAt: DateTime(2026, 9, 10),
      ));

      await provider.loadForMonth(targetMonth, targetYear);

      // Active expected: sActivePaid (200) + sActiveUnpaid (200) = 400
      expect(provider.totalExpected, 400.0);
      // Active collected: 250
      expect(provider.activeCollected, 250.0);
      // Archived + paused + ended collected: 180 + 300 + 250 = 730
      expect(provider.archivedOrPausedCollected, 730.0);
      // Total collected across entire DB: 250 + 180 + 300 + 250 = 980
      expect(provider.totalCollected, 980.0);
      // Active remaining MUST equal sActiveUnpaid's unpaid 200 (not distorted by overpayment or archived revenue)
      expect(provider.totalRemaining, 200.0);
      // Net profit = 980 - 400 = 580
      expect(provider.netProfit, 580.0);
    });

    test('archivedOrPausedCollected is 0 when all revenue belongs to active students in active groups', () async {
      const targetMonth = 10;
      const targetYear = 2026;
      final group = GroupModel(
        id: 'grp-only-active',
        name: 'مجموعة نشطة',
        type: GroupType.center,
        days: const [],
        monthlyPrice: 200,
        createdAt: DateTime(2026, 10, 1),
      );
      await groupRepo.insert(group);
      final student = StudentModel(
        id: 's-only-act',
        name: 'طالب نشط',
        phone: '010',
        parentPhone: '011',
        level: 5,
        groupId: group.id,
        createdAt: DateTime(2026, 10, 1),
      );
      await studentRepo.insert(student);
      await paymentRepo.upsert(PaymentModel(
        id: 'p-act',
        studentId: student.id,
        groupId: group.id,
        month: targetMonth,
        year: targetYear,
        amount: 200,
        totalDue: 200,
        type: PaymentType.full,
        date: DateTime(2026, 10, 5),
      ));

      await provider.loadForMonth(targetMonth, targetYear);
      expect(provider.totalCollected, 200.0);
      expect(provider.activeCollected, 200.0);
      expect(provider.archivedOrPausedCollected, 0.0);
      expect(provider.totalRemaining, 0.0);
    });
  });

  group('Requirement 3 & 4: FIN-06, Per-Session Summary, and Transactional FIFO Settlement', () {
    late Database db;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late PaymentRepository paymentRepo;
    late AttendanceRepository attendanceRepo;
    late FinanceProvider provider;

    setUp(() async {
      db = await _createTestDatabase();
      groupRepo = GroupRepository();
      studentRepo = StudentRepository();
      paymentRepo = PaymentRepository();
      attendanceRepo = AttendanceRepository();
      provider = FinanceProvider(
        paymentRepo: paymentRepo,
        groupRepo: groupRepo,
        studentRepo: studentRepo,
        attendanceRepo: attendanceRepo,
      );
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('FIN-06: row with total_due == 0 && amount == 0 does NOT suppress expected monthly fee', () async {
      final now = DateTime.now();
      final mOld = DateTime(now.year, now.month - 2, 1);
      final mMid = DateTime(now.year, now.month - 1, 1);
      final mCur = DateTime(now.year, now.month, 1);

      final group = GroupModel(
        id: 'grp-fin06',
        name: 'مجموعة الرياضيات',
        type: GroupType.center,
        days: const [],
        monthlyPrice: 200,
        createdAt: mOld,
      );
      await groupRepo.insert(group);

      final student = StudentModel(
        id: 's-fin06',
        name: 'طالب المتأخرات',
        phone: '010',
        parentPhone: '011',
        level: 5,
        groupId: group.id,
        createdAt: mOld,
      );
      await studentRepo.insert(student);

      // Simulate a cancelled/reset zero-value row in the oldest month (FIN-06)
      await paymentRepo.upsert(PaymentModel(
        id: 'p-zero-old',
        studentId: student.id,
        groupId: group.id,
        month: mOld.month,
        year: mOld.year,
        amount: 0.0,
        totalDue: 0.0,
        type: PaymentType.unpaid,
        date: mOld,
      ));
      // Middle month partially paid (50 out of 200)
      await paymentRepo.upsert(PaymentModel(
        id: 'p-mid-part',
        studentId: student.id,
        groupId: group.id,
        month: mMid.month,
        year: mMid.year,
        amount: 50.0,
        totalDue: 200.0,
        type: PaymentType.partial,
        date: mMid,
      ));
      // Current month has no row yet

      final summary = await paymentRepo.getStudentFinancialSummary(student.id);
      // Expected: mOld (200) + mMid (200) + mCur (200) = 600
      expect(summary['totalDue'], 600.0);
      expect(summary['totalPaid'], 50.0);
      expect(summary['remaining'], 550.0);
      expect(summary['isFullySettled'], isFalse);

      // FIFO settles all 3 months chronologically without violating UNIQUE constraint on mOld
      final results = await provider.settleStudentArrearsFIFO(studentId: student.id);
      expect(results.length, 3);
      expect(results.every((r) => r.hasMovement), isTrue);

      final pOldAfter = await paymentRepo.getByStudentGroupMonth(
        student.id,
        group.id,
        mOld.month,
        mOld.year,
      );
      final pMidAfter = await paymentRepo.getByStudentGroupMonth(
        student.id,
        group.id,
        mMid.month,
        mMid.year,
      );
      final pCurAfter = await paymentRepo.getByStudentGroupMonth(
        student.id,
        group.id,
        mCur.month,
        mCur.year,
      );

      expect(pOldAfter?.amount, 200.0);
      expect(pOldAfter?.totalDue, 200.0);
      expect(pOldAfter?.type, PaymentType.full);
      expect(pOldAfter?.id, 'p-zero-old'); // Updates existing zero row safely

      expect(pMidAfter?.amount, 200.0);
      expect(pMidAfter?.totalDue, 200.0);
      expect(pMidAfter?.type, PaymentType.full);

      expect(pCurAfter?.amount, 200.0);
      expect(pCurAfter?.totalDue, 200.0);
      expect(pCurAfter?.type, PaymentType.full);

      final txns = await db.query(
        AppConstants.tablePaymentTransactions,
        where: 'student_id = ?',
        whereArgs: [student.id],
      );
      expect(txns.length, 3);
      final txnAmounts = txns.map((r) => (r['amount'] as num).toDouble()).toList();
      expect(txnAmounts, [200.0, 150.0, 200.0]);

      final summaryAfter = await paymentRepo.getStudentFinancialSummary(student.id);
      expect(summaryAfter['remaining'], 0.0);
      expect(summaryAfter['isFullySettled'], isTrue);

      // Idempotency (FIN-01): second FIFO call writes zero transactions
      final secondResults = await provider.settleStudentArrearsFIFO(studentId: student.id);
      expect(secondResults, isEmpty);
    });

    test('partial FIFO settlement allocates oldest months first and stops cleanly', () async {
      final now = DateTime.now();
      final m1 = DateTime(now.year, now.month - 2, 1);
      final m2 = DateTime(now.year, now.month - 1, 1);
      final m3 = DateTime(now.year, now.month, 1);

      final group = GroupModel(
        id: 'grp-fifo-partial',
        name: 'مجموعة الفيزياء',
        type: GroupType.center,
        days: const [],
        monthlyPrice: 200,
        createdAt: m1,
      );
      await groupRepo.insert(group);
      final student = StudentModel(
        id: 's-fifo-part',
        name: 'سارة',
        phone: '010',
        parentPhone: '011',
        level: 5,
        groupId: group.id,
        createdAt: m1,
      );
      await studentRepo.insert(student);

      // Pay 250 out of 600 -> M1 gets 200 (full), M2 gets 50 (partial), M3 remains unrecorded
      final results = await paymentRepo.settleStudentArrearsFIFO(
        studentId: student.id,
        amount: 250.0,
      );
      expect(results.length, 2);

      final p1 = await paymentRepo.getByStudentGroupMonth(student.id, group.id, m1.month, m1.year);
      final p2 = await paymentRepo.getByStudentGroupMonth(student.id, group.id, m2.month, m2.year);
      final p3 = await paymentRepo.getByStudentGroupMonth(student.id, group.id, m3.month, m3.year);

      expect(p1?.amount, 200.0);
      expect(p1?.type, PaymentType.full);
      expect(p2?.amount, 50.0);
      expect(p2?.totalDue, 200.0);
      expect(p2?.type, PaymentType.partial);
      expect(p3, isNull);

      final summary = await paymentRepo.getStudentFinancialSummary(student.id);
      expect(summary['totalDue'], 600.0);
      expect(summary['totalPaid'], 250.0);
      expect(summary['remaining'], 350.0);
    });

    test('per_session summary sums attended sessions across months and returns 0 when 0 sessions exist (LOGIC-01)', () async {
      final now = DateTime.now();
      final prevMonth = DateTime(now.year, now.month - 1, 5);
      final curMonth = DateTime(now.year, now.month, 5);

      final group = GroupModel(
        id: 'grp-sess-sum',
        name: 'مجموعة الحصة',
        type: GroupType.center,
        days: const [],
        paymentMode: 'per_session',
        sessionPrice: 50,
        createdAt: prevMonth,
      );
      await groupRepo.insert(group);

      final student = StudentModel(
        id: 's-sess-sum',
        name: 'زياد',
        phone: '010',
        parentPhone: '011',
        level: 5,
        groupId: group.id,
        paymentMode: 'per_session',
        createdAt: prevMonth,
      );
      await studentRepo.insert(student);

      // 1. With 0 attended sessions and 0 payments -> 0 due (not 50!)
      final emptySummary = await paymentRepo.getStudentFinancialSummary(student.id);
      expect(emptySummary['totalDue'], 0.0);
      expect(emptySummary['totalPaid'], 0.0);
      expect(emptySummary['remaining'], 0.0);

      // 2. Add 2 present + 1 absent in prevMonth, and 3 present + 1 cancelled in curMonth
      await attendanceRepo.upsertBatch([
        AttendanceModel(
          id: AttendanceModel.generateId(student.id, prevMonth),
          studentId: student.id,
          groupId: group.id,
          date: prevMonth,
          status: AttendanceStatus.present,
        ),
        AttendanceModel(
          id: AttendanceModel.generateId(student.id, prevMonth.add(const Duration(days: 2))),
          studentId: student.id,
          groupId: group.id,
          date: prevMonth.add(const Duration(days: 2)),
          status: AttendanceStatus.present,
        ),
        AttendanceModel(
          id: AttendanceModel.generateId(student.id, prevMonth.add(const Duration(days: 4))),
          studentId: student.id,
          groupId: group.id,
          date: prevMonth.add(const Duration(days: 4)),
          status: AttendanceStatus.absent,
        ),
        AttendanceModel(
          id: AttendanceModel.generateId(student.id, curMonth),
          studentId: student.id,
          groupId: group.id,
          date: curMonth,
          status: AttendanceStatus.present,
        ),
        AttendanceModel(
          id: AttendanceModel.generateId(student.id, curMonth.add(const Duration(days: 1))),
          studentId: student.id,
          groupId: group.id,
          date: curMonth.add(const Duration(days: 1)),
          status: AttendanceStatus.present,
        ),
        AttendanceModel(
          id: AttendanceModel.generateId(student.id, curMonth.add(const Duration(days: 2))),
          studentId: student.id,
          groupId: group.id,
          date: curMonth.add(const Duration(days: 2)),
          status: AttendanceStatus.present,
        ),
        AttendanceModel(
          id: AttendanceModel.generateId(student.id, curMonth.add(const Duration(days: 3))),
          studentId: student.id,
          groupId: group.id,
          date: curMonth.add(const Duration(days: 3)),
          status: AttendanceStatus.cancelled,
        ),
      ]);

      final populatedSummary = await paymentRepo.getStudentFinancialSummary(student.id);
      // prevMonth: 2 * 50 = 100; curMonth: 3 * 50 = 150 => 250 totalDue!
      expect(populatedSummary['totalDue'], 250.0);
      expect(populatedSummary['totalPaid'], 0.0);
      expect(populatedSummary['remaining'], 250.0);

      // FIFO settle all per-session arrears chronologically
      await provider.settleStudentArrearsFIFO(studentId: student.id);
      final pPrev = await paymentRepo.getByStudentGroupMonth(student.id, group.id, prevMonth.month, prevMonth.year);
      final pCur = await paymentRepo.getByStudentGroupMonth(student.id, group.id, curMonth.month, curMonth.year);
      expect(pPrev?.amount, 100.0);
      expect(pPrev?.totalDue, 100.0);
      expect(pCur?.amount, 150.0);
      expect(pCur?.totalDue, 150.0);
    });
  });

  group('Requirement 2 & 3 (UI Integration): StudentFinancialDetailsScreen Flows', () {
    late Database db;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late PaymentRepository paymentRepo;
    late AttendanceRepository attendanceRepo;
    late FinanceProvider provider;

    setUp(() async {
      db = await _createTestDatabase();
      groupRepo = GroupRepository();
      studentRepo = StudentRepository();
      paymentRepo = PaymentRepository();
      attendanceRepo = AttendanceRepository();
      provider = FinanceProvider(
        paymentRepo: paymentRepo,
        groupRepo: groupRepo,
        studentRepo: studentRepo,
        attendanceRepo: attendanceRepo,
      );
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    testWidgets('Add Payment Mode adds to existingPaid, accepts Eastern Arabic digits, and Edit Mode sets final total', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final group = GroupModel(
        id: 'grp-ui-1',
        name: 'مجموعة التميز',
        type: GroupType.center,
        days: const [],
        monthlyPrice: 200,
        createdAt: DateTime(now.year, now.month, 1),
      );
      final student = StudentModel(
        id: 'stu-ui-1',
        name: 'أحمد حسن',
        phone: '0100',
        parentPhone: '0101',
        level: 5,
        groupId: group.id,
        createdAt: DateTime(now.year, now.month, 1),
      );

      await tester.runAsync(() async {
        await groupRepo.insert(group);
        await studentRepo.insert(student);
        await paymentRepo.recordTransaction(
          PaymentModel(
            id: 'pay-init',
            studentId: student.id,
            groupId: group.id,
            month: now.month,
            year: now.year,
            amount: 100.0,
            totalDue: 200.0,
            type: PaymentType.partial,
            date: now,
          ),
          PaymentTransactionModel(
            id: 'tx-init',
            paymentId: 'pay-init',
            studentId: student.id,
            amount: 100.0,
            date: now,
            createdAt: now,
          ),
        );
        await provider.loadForMonth(now.month, now.year);
      });

      await tester.pumpWidget(
        _wrapScreen(
          StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
          provider,
        ),
      );
      await _pumpUntilFound(tester, find.text('متبقي ١٠٠ ج.م'));

      // 1. Open Add Payment Mode via main button
      await tester.tap(find.text('تسجيل دفعة'));
      await tester.pumpAndSettle();

      expect(find.text('تسجيل دفعة للطالب'), findsOneWidget);
      expect(find.text('تسجيل دفعة جديدة'), findsOneWidget);
      expect(find.text('المدفوع حالياً: ١٠٠ ج.م · المتبقي: ١٠٠ ج.م'), findsOneWidget);

      // Verify autofocus is true and Eastern Arabic digits are accepted
      final amountField = tester.widget<TextField>(find.byType(TextField).first);
      expect(amountField.autofocus, isTrue);

      await tester.enterText(find.byType(TextField).first, '٥٠');
      await tester.pump();
      expect(amountField.controller!.text, '٥٠');

      await tester.tap(find.widgetWithText(ElevatedButton, 'حفظ وتأكيد الدفعة'));
      await _pumpAsyncWork(tester);

      // Verify DB has 150 (100 + 50), NOT 50! And transaction delta is +50!
      late PaymentModel? paymentAfterAdd;
      late List<Map<String, dynamic>> txnsAfterAdd;
      await tester.runAsync(() async {
        paymentAfterAdd = await paymentRepo.getByStudentGroupMonth(
          student.id,
          group.id,
          now.month,
          now.year,
        );
        txnsAfterAdd = await db.query(
          AppConstants.tablePaymentTransactions,
          where: 'student_id = ?',
          whereArgs: [student.id],
          orderBy: 'created_at ASC',
        );
      });

      expect(paymentAfterAdd?.amount, 150.0);
      expect(paymentAfterAdd?.type, PaymentType.partial);
      expect(txnsAfterAdd.length, 2);
      expect((txnsAfterAdd.last['amount'] as num).toDouble(), 50.0);
      expect(provider.totalCollected, 150.0);

      // 2. Open Edit Month Total Mode via pen icon
      await tester.tap(find.byIcon(Icons.edit_note_rounded));
      await tester.pumpAndSettle();

      expect(find.text('تعديل إجمالي سداد الشهر'), findsOneWidget);
      expect(find.text('إجمالي المدفوع لهذا الشهر'), findsOneWidget);

      final editField = tester.widget<TextField>(find.byType(TextField).first);
      expect(editField.controller!.text, '150'); // Pre-filled existingPaid

      await tester.enterText(find.byType(TextField).first, '١٧٥');
      await tester.pump();

      await tester.tap(find.widgetWithText(ElevatedButton, 'حفظ تعديل الشهر'));
      await _pumpAsyncWork(tester);

      late PaymentModel? paymentAfterEdit;
      late List<Map<String, dynamic>> txnsAfterEdit;
      await tester.runAsync(() async {
        paymentAfterEdit = await paymentRepo.getByStudentGroupMonth(
          student.id,
          group.id,
          now.month,
          now.year,
        );
        txnsAfterEdit = await db.query(
          AppConstants.tablePaymentTransactions,
          where: 'student_id = ?',
          whereArgs: [student.id],
          orderBy: 'created_at ASC',
        );
      });

      expect(paymentAfterEdit?.amount, 175.0);
      expect(txnsAfterEdit.length, 3);
      expect((txnsAfterEdit.last['amount'] as num).toDouble(), 25.0);
      expect(provider.totalCollected, 175.0);

      // 3. Verify inputFormatters allows Eastern Arabic digits + comma + dot, and Edit Mode allows 0 reset
      await tester.tap(find.byIcon(Icons.edit_note_rounded));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '١,٢٥٠.٥');
      await tester.pump();
      final formattedField = tester.widget<TextField>(find.byType(TextField).first);
      expect(formattedField.controller!.text, '١,٢٥٠.٥');

      await tester.enterText(find.byType(TextField).first, '٠');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'حفظ تعديل الشهر'));
      await _pumpAsyncWork(tester);

      late PaymentModel? paymentAfterReset;
      await tester.runAsync(() async {
        paymentAfterReset = await paymentRepo.getByStudentGroupMonth(
          student.id,
          group.id,
          now.month,
          now.year,
        );
      });
      expect(paymentAfterReset?.amount, 0.0);
      expect(paymentAfterReset?.type, PaymentType.unpaid);
      expect(provider.totalCollected, 0.0);
    });

    testWidgets('per_session student computes actual attended totalDue instead of single sessionPrice and handles zero sessions cleanly', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final group = GroupModel(
        id: 'grp-ui-sess',
        name: 'مجموعة الحصص',
        type: GroupType.center,
        days: const [],
        paymentMode: 'per_session',
        sessionPrice: 50,
        createdAt: DateTime(now.year, now.month, 1),
      );
      final student = StudentModel(
        id: 'stu-ui-sess',
        name: 'عمر خالد',
        phone: '0100',
        parentPhone: '0101',
        level: 5,
        groupId: group.id,
        paymentMode: 'per_session',
        createdAt: DateTime(now.year, now.month, 1),
      );

      await tester.runAsync(() async {
        await groupRepo.insert(group);
        await studentRepo.insert(student);
        await provider.loadForMonth(now.month, now.year);
      });

      // First verify 0 sessions -> 0 totalDue (not 50!) and neutral "لا توجد مستحقات" badge
      await tester.pumpWidget(
        _wrapScreen(
          StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
          provider,
        ),
      );
      await _pumpUntilFound(tester, find.text('لا توجد مستحقات'));
      expect(find.text('مسدد بالكامل'), findsNothing);
      expect(find.text('٥٠ ج.م'), findsNothing);

      // Now add 4 attended sessions in the current month -> 200 due
      await tester.runAsync(() async {
        for (int i = 1; i <= 4; i++) {
          final dt = DateTime(now.year, now.month, i);
          await attendanceRepo.upsert(AttendanceModel(
            id: AttendanceModel.generateId(student.id, dt),
            studentId: student.id,
            groupId: group.id,
            date: dt,
            status: AttendanceStatus.present,
          ));
        }
      });

      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await _pumpUntilFound(tester, find.text('متبقي ٢٠٠ ج.م'));
      expect(find.text('٢٠٠ ج.م'), findsWidgets);

      // Record 100 via Add Payment Mode
      await tester.tap(find.text('تسجيل دفعة'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '100');
      await tester.tap(find.widgetWithText(ElevatedButton, 'حفظ وتأكيد الدفعة'));
      await _pumpAsyncWork(tester);

      late PaymentModel? payment;
      await tester.runAsync(() async {
        payment = await paymentRepo.getByStudentGroupMonth(
          student.id,
          group.id,
          now.month,
          now.year,
        );
      });

      expect(payment?.totalDue, 200.0); // Actual attended (4 * 50), NOT single sessionPrice 50!
      expect(payment?.amount, 100.0);
      expect(payment?.type, PaymentType.partial);
    });

    testWidgets('Settle Full Remaining button allocates multi-month arrears FIFO and refreshes both screen and provider', (tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final m1 = DateTime(now.year, now.month - 2, 1);
      final m2 = DateTime(now.year, now.month - 1, 1);
      final m3 = DateTime(now.year, now.month, 1);

      final group = GroupModel(
        id: 'grp-ui-fifo',
        name: 'مجموعة المتأخرات',
        type: GroupType.center,
        days: const [],
        monthlyPrice: 200,
        createdAt: m1,
      );
      final student = StudentModel(
        id: 'stu-ui-fifo',
        name: 'يوسف محمد',
        phone: '0100',
        parentPhone: '0101',
        level: 5,
        groupId: group.id,
        createdAt: m1,
      );

      await tester.runAsync(() async {
        await groupRepo.insert(group);
        await studentRepo.insert(student);
        await provider.loadForMonth(now.month, now.year);
      });

      await tester.pumpWidget(
        _wrapScreen(
          StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
          provider,
        ),
      );
      await _pumpUntilFound(tester, find.text('٦٠٠ ج.م'));

      await tester.tap(find.text('سداد المتبقي'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'تأكيد السداد'));
      await _pumpAsyncWork(tester, ticks: 40);

      expect(find.text('مسدد بالكامل'), findsOneWidget);
      expect(provider.totalCollected, 200.0); // Current month (m3) received 200, not 600!
      expect(provider.totalRemaining, 0.0);

      late List<PaymentModel> payments;
      await tester.runAsync(() async {
        payments = await paymentRepo.getByStudent(student.id);
      });

      expect(payments.length, 3);
      for (final p in payments) {
        expect(p.amount, 200.0);
        expect(p.totalDue, 200.0);
        expect(p.type, PaymentType.full);
      }
      expect(
        payments.map((p) => '${p.year}-${p.month}').toSet(),
        {'${m1.year}-${m1.month}', '${m2.year}-${m2.month}', '${m3.year}-${m3.month}'},
      );
    });
  });

  group('Hotfix: Status & total_due Consistency Across Summary, Monthly Ledger, and Cancellation', () {
    late Database db;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late PaymentRepository paymentRepo;
    late AttendanceRepository attendanceRepo;
    late FinanceProvider provider;

    setUp(() async {
      db = await _createTestDatabase();
      groupRepo = GroupRepository();
      studentRepo = StudentRepository();
      paymentRepo = PaymentRepository();
      attendanceRepo = AttendanceRepository();
      provider = FinanceProvider(
        paymentRepo: paymentRepo,
        groupRepo: groupRepo,
        studentRepo: studentRepo,
        attendanceRepo: attendanceRepo,
      );
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('getStudentFinancialSummary resolves real effectiveDue for 0/0 rows even earlier than student.createdAt and keeps total_due on cancellation', () async {
      final now = DateTime.now();
      final mEarlier = DateTime(now.year, now.month - 1, 1);
      final mCurrent = DateTime(now.year, now.month, 1);

      final group = GroupModel(
        id: 'grp-hotfix-repo',
        name: 'مجموعة الفيزياء',
        type: GroupType.center,
        days: const [],
        monthlyPrice: 250,
        createdAt: mEarlier,
      );
      await groupRepo.insert(group);

      // Student created in current month, yet has a legacy 0/0 row in previous month
      final student = StudentModel(
        id: 'stu-hotfix-repo',
        name: 'أحمد سامي',
        phone: '0100',
        parentPhone: '0101',
        level: 5,
        groupId: group.id,
        discountType: 'fixed',
        discountAmount: 50, // effective monthly fee = 200
        createdAt: mCurrent,
      );
      await studentRepo.insert(student);

      await paymentRepo.upsert(PaymentModel(
        id: 'p-legacy-zero',
        studentId: student.id,
        groupId: group.id,
        month: mEarlier.month,
        year: mEarlier.year,
        amount: 0.0,
        totalDue: 0.0,
        type: PaymentType.unpaid,
        date: mEarlier,
      ));

      final summary = await paymentRepo.getStudentFinancialSummary(student.id);
      // mEarlier (200 from 0/0 fallback) + mCurrent (200 unrecorded) = 400
      expect(summary['totalDue'], 400.0);
      expect(summary['totalPaid'], 0.0);
      expect(summary['remaining'], 400.0);
      expect(summary['isFullySettled'], isFalse);

      // Cancelling a payment via cancelPayment (even without loaded _summaries) or setPaymentExact(totalDue: 0)
      // MUST preserve total_due = student.calculateDueAmount(group.monthlyPrice) = 200 (never 0).
      await provider.setPaymentExact(
        studentId: student.id,
        groupId: group.id,
        type: PaymentType.full,
        totalDue: 200.0,
        exactAmountPaid: 200.0,
        overrideMonth: mCurrent.month,
        overrideYear: mCurrent.year,
      );
      await provider.cancelPayment(
        student.id,
        group.id,
        overrideMonth: mCurrent.month,
        overrideYear: mCurrent.year,
      );

      final cancelledRow = await paymentRepo.getByStudentGroupMonth(
        student.id,
        group.id,
        mCurrent.month,
        mCurrent.year,
      );
      expect(cancelledRow?.amount, 0.0);
      expect(cancelledRow?.totalDue, 200.0);
      expect(cancelledRow?.type, PaymentType.unpaid);

      // Even if a caller passes totalDue: 0 on unpaid reset, repository preserves 200
      await provider.setPaymentExact(
        studentId: student.id,
        groupId: group.id,
        type: PaymentType.unpaid,
        totalDue: 0.0,
        exactAmountPaid: 0.0,
        overrideMonth: mEarlier.month,
        overrideYear: mEarlier.year,
      );
      final healedRow = await paymentRepo.getByStudentGroupMonth(
        student.id,
        group.id,
        mEarlier.month,
        mEarlier.year,
      );
      expect(healedRow?.totalDue, 200.0);
      expect(healedRow?.amount, 0.0);
    });

    testWidgets('Monthly student with 0/0 row earlier than createdAt shows consistent top card & monthly row totals and badges', (tester) async {
      tester.view.physicalSize = const Size(360, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final mPrev = DateTime(now.year, now.month - 1, 1);
      final mCur = DateTime(now.year, now.month, 1);

      final group = GroupModel(
        id: 'grp-hotfix-monthly',
        name: 'مجموعة الرياضيات',
        type: GroupType.center,
        days: const [],
        paymentMode: 'monthly',
        monthlyPrice: 200,
        createdAt: mPrev,
      );
      final student = StudentModel(
        id: 'stu-hotfix-monthly',
        name: 'سيف الدين',
        phone: '0100',
        parentPhone: '0101',
        level: 5,
        groupId: group.id,
        createdAt: mCur, // created this month, yet has 0/0 row for previous month
      );

      await tester.runAsync(() async {
        await groupRepo.insert(group);
        await studentRepo.insert(student);
        await paymentRepo.upsert(PaymentModel(
          id: 'p-prev-0-0',
          studentId: student.id,
          groupId: group.id,
          month: mPrev.month,
          year: mPrev.year,
          amount: 0.0,
          totalDue: 0.0,
          type: PaymentType.unpaid,
          date: mPrev,
        ));
      });

      await tester.pumpWidget(
        _wrapScreen(
          StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
          provider,
        ),
      );
      await _pumpUntilFound(tester, find.text('متبقي ٤٠٠ ج.م'));

      // Top summary card: 400 due (200 prev + 200 cur), 0 paid, 400 remaining, badge "متبقي ٤٠٠ ج.م"
      expect(find.text('مسدد بالكامل'), findsNothing);
      expect(find.text('لا توجد مستحقات'), findsNothing);
      expect(find.text('متبقي ٤٠٠ ج.م'), findsOneWidget);
      expect(find.text('٤٠٠ ج.م'), findsNWidgets(2));
      expect(find.text('٠ ج.م'), findsOneWidget);

      // Monthly ledger row: effectiveDue = 200 (not 0!), badge "غير مدفوع", text "المدفوع: ٠ ج.م / ٢٠٠ ج.م"
      expect(find.text('غير مدفوع'), findsOneWidget);
      expect(find.text('المدفوع: ٠ ج.م / ٢٠٠ ج.م'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Per-session student with 0/0 row shows neutral "لا توجد مستحقات" top badge and "لا توجد حصص" monthly badge', (tester) async {
      tester.view.physicalSize = const Size(360, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final group = GroupModel(
        id: 'grp-hotfix-sess-zero',
        name: 'مجموعة الحصة',
        type: GroupType.center,
        days: const [],
        paymentMode: 'per_session',
        sessionPrice: 60,
        createdAt: DateTime(now.year, now.month, 1),
      );
      final student = StudentModel(
        id: 'stu-hotfix-sess-zero',
        name: 'نور علي',
        phone: '0100',
        parentPhone: '0101',
        level: 5,
        groupId: group.id,
        paymentMode: 'per_session',
        createdAt: DateTime(now.year, now.month, 1),
      );

      await tester.runAsync(() async {
        await groupRepo.insert(group);
        await studentRepo.insert(student);
        await paymentRepo.upsert(PaymentModel(
          id: 'p-sess-0-0',
          studentId: student.id,
          groupId: group.id,
          month: now.month,
          year: now.year,
          amount: 0.0,
          totalDue: 0.0,
          type: PaymentType.unpaid,
          date: now,
        ));
      });

      await tester.pumpWidget(
        _wrapScreen(
          StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
          provider,
        ),
      );
      await _pumpUntilFound(tester, find.text('لا توجد مستحقات'));

      expect(find.text('لا توجد مستحقات'), findsOneWidget);
      expect(find.text('مسدد بالكامل'), findsNothing);
      expect(find.text('لا توجد حصص'), findsOneWidget);
      expect(find.text('غير مدفوع'), findsNothing);
      expect(find.text('المدفوع: ٠ ج.م / ٠ ج.م'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Exempt student with 0/0 row shows "معفى" on both top summary card and monthly ledger row', (tester) async {
      tester.view.physicalSize = const Size(360, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final group = GroupModel(
        id: 'grp-hotfix-exempt',
        name: 'مجموعة الكيمياء',
        type: GroupType.center,
        days: const [],
        paymentMode: 'monthly',
        monthlyPrice: 200,
        createdAt: DateTime(now.year, now.month, 1),
      );
      final student = StudentModel(
        id: 'stu-hotfix-exempt',
        name: 'مريم طارق',
        phone: '0100',
        parentPhone: '0101',
        level: 5,
        groupId: group.id,
        discountType: 'exempt',
        createdAt: DateTime(now.year, now.month, 1),
      );

      await tester.runAsync(() async {
        await groupRepo.insert(group);
        await studentRepo.insert(student);
        await paymentRepo.upsert(PaymentModel(
          id: 'p-exempt-0-0',
          studentId: student.id,
          groupId: group.id,
          month: now.month,
          year: now.year,
          amount: 0.0,
          totalDue: 0.0,
          type: PaymentType.unpaid,
          date: now,
        ));
      });

      await tester.pumpWidget(
        _wrapScreen(
          StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
          provider,
        ),
      );
      await _pumpUntilFound(tester, find.text('معفى'));

      expect(find.text('معفى'), findsNWidgets(2));
      expect(find.text('مسدد بالكامل'), findsNothing);
      expect(find.text('غير مدفوع'), findsNothing);
      expect(find.text('المدفوع: ٠ ج.م / ٠ ج.م'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Monthly ledger derives badge from (amount, effectiveDue) instead of stale payment.type', (tester) async {
      tester.view.physicalSize = const Size(360, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final m1 = DateTime(now.year, now.month - 2, 1);
      final m2 = DateTime(now.year, now.month - 1, 1);
      final m3 = DateTime(now.year, now.month, 1);

      final group = GroupModel(
        id: 'grp-hotfix-stale-type',
        name: 'مجموعة الأحياء',
        type: GroupType.center,
        days: const [],
        paymentMode: 'monthly',
        monthlyPrice: 200,
        createdAt: m1,
      );
      final student = StudentModel(
        id: 'stu-hotfix-stale-type',
        name: 'آدم محمود',
        phone: '0100',
        parentPhone: '0101',
        level: 5,
        groupId: group.id,
        createdAt: m1,
      );

      await tester.runAsync(() async {
        await groupRepo.insert(group);
        await studentRepo.insert(student);
        // m1: paid 200/200 yet stale type = unpaid
        await paymentRepo.upsert(PaymentModel(
          id: 'p-stale-1',
          studentId: student.id,
          groupId: group.id,
          month: m1.month,
          year: m1.year,
          amount: 200.0,
          totalDue: 200.0,
          type: PaymentType.unpaid,
          date: m1,
        ));
        // m2: paid 100/200 yet stale type = full
        await paymentRepo.upsert(PaymentModel(
          id: 'p-stale-2',
          studentId: student.id,
          groupId: group.id,
          month: m2.month,
          year: m2.year,
          amount: 100.0,
          totalDue: 200.0,
          type: PaymentType.full,
          date: m2,
        ));
        // m3: paid 0/200 yet stale type = full
        await paymentRepo.upsert(PaymentModel(
          id: 'p-stale-3',
          studentId: student.id,
          groupId: group.id,
          month: m3.month,
          year: m3.year,
          amount: 0.0,
          totalDue: 200.0,
          type: PaymentType.full,
          date: m3,
        ));
      });

      await tester.pumpWidget(
        _wrapScreen(
          StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
          provider,
        ),
      );
      await _pumpUntilFound(tester, find.text('متبقي ٣٠٠ ج.م'));

      expect(find.text('مدفوع بالكامل'), findsOneWidget);
      expect(find.text('دفع جزئي'), findsOneWidget);
      expect(find.text('غير مدفوع'), findsOneWidget);
      expect(find.text('المدفوع: ٢٠٠ ج.م / ٢٠٠ ج.م'), findsOneWidget);
      expect(find.text('المدفوع: ١٠٠ ج.م / ٢٠٠ ج.م'), findsOneWidget);
      expect(find.text('المدفوع: ٠ ج.م / ٢٠٠ ج.م'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SubscriptionsScreen "إلغاء السداد" keeps monthly total_due instead of saving 0', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final group = GroupModel(
        id: 'grp-sub-cancel',
        name: 'مجموعة الجبر',
        type: GroupType.center,
        days: const [],
        paymentMode: 'monthly',
        monthlyPrice: 250,
        createdAt: DateTime(now.year, now.month, 1),
      );
      final student = StudentModel(
        id: 'stu-sub-cancel',
        name: 'هشام عادل',
        phone: '0100',
        parentPhone: '0101',
        level: 5,
        groupId: group.id,
        discountType: 'fixed',
        discountAmount: 50, // due = 200
        createdAt: DateTime(now.year, now.month, 1),
      );

      await tester.runAsync(() async {
        await groupRepo.insert(group);
        await studentRepo.insert(student);
        await paymentRepo.recordTransaction(
          PaymentModel(
            id: 'p-sub-1',
            studentId: student.id,
            groupId: group.id,
            month: now.month,
            year: now.year,
            amount: 200.0,
            totalDue: 200.0,
            type: PaymentType.full,
            date: now,
          ),
          PaymentTransactionModel(
            id: 'tx-sub-1',
            paymentId: 'p-sub-1',
            studentId: student.id,
            amount: 200.0,
            date: now,
            createdAt: now,
          ),
        );
        await provider.loadForMonth(now.month, now.year);
      });

      await tester.pumpWidget(
        _wrapScreen(
          SubscriptionsScreen(initialGroupId: group.id, groupName: group.name),
          provider,
        ),
      );
      await _pumpUntilFound(tester, find.text('هشام عادل'));

      // Tap the paid student tile to open the adjustment dialog, then tap "إلغاء السداد"
      await tester.tap(find.text('هشام عادل'));
      await tester.pumpAndSettle();
      expect(find.text('إلغاء السداد'), findsOneWidget);

      await tester.tap(find.text('إلغاء السداد'));
      await _pumpAsyncWork(tester);

      late PaymentModel? paymentAfterCancel;
      await tester.runAsync(() async {
        paymentAfterCancel = await paymentRepo.getByStudentGroupMonth(
          student.id,
          group.id,
          now.month,
          now.year,
        );
      });

      expect(paymentAfterCancel?.amount, 0.0);
      expect(paymentAfterCancel?.totalDue, 200.0);
      expect(paymentAfterCancel?.type, PaymentType.unpaid);
    });

    testWidgets(
      'per_session day lookup isolates by group_id and session_date, and undo subtracts only net sessionPaid',
      (tester) async {
        final db = await _createTestDatabase();
        addTearDown(() async {
          await db.close();
          DatabaseHelper.setMockDatabase(null);
        });

        final groupRepo = GroupRepository();
        final studentRepo = StudentRepository();
        final attendanceRepo = AttendanceRepository();
        final paymentRepo = PaymentRepository();
        final provider = FinanceProvider();

        final sessNov20 = DateTime(2026, 11, 20);
        final sessNov22 = DateTime(2026, 11, 22);

        final groupA = GroupModel(
          id: 'gA',
          name: 'مجموعة أ (حصة)',
          type: GroupType.center,
          paymentMode: 'per_session',
          sessionPrice: 60,
          monthlyPrice: 0,
          days: const [
            GroupDay(day: 'الجمعة', time: '16:00'),
            GroupDay(day: 'الأحد', time: '16:00'),
            GroupDay(day: 'الثلاثاء', time: '16:00'),
          ],
          createdAt: DateTime(2026, 9, 1),
        );
        final groupB = GroupModel(
          id: 'gB',
          name: 'مجموعة ب',
          type: GroupType.center,
          days: const [],
          paymentMode: 'per_session',
          sessionPrice: 80,
          monthlyPrice: 0,
          createdAt: DateTime(2026, 9, 1),
        );
        final student = StudentModel(
          id: 's_iso',
          name: 'طارق عماد',
          phone: '0100',
          parentPhone: '0101',
          level: 5,
          groupId: groupA.id,
          paymentMode: 'per_session',
          createdAt: DateTime(2026, 9, 1),
        );
        final zeroAttStudent = StudentModel(
          id: 's_zero_sess',
          name: 'ندى أشرف',
          phone: '0102',
          parentPhone: '0103',
          level: 5,
          groupId: groupA.id,
          paymentMode: 'per_session',
          createdAt: DateTime(2026, 9, 1),
        );

        await tester.runAsync(() async {
          await groupRepo.insert(groupA);
          await groupRepo.insert(groupB);
          await studentRepo.insert(student);
          await studentRepo.insert(zeroAttStudent);

          // Attendance on Nov 20 & Nov 22 for student in groupA
          await attendanceRepo.upsert(
            AttendanceModel(
              id: AttendanceModel.generateId(student.id, sessNov20),
              studentId: student.id,
              groupId: groupA.id,
              date: sessNov20,
              status: AttendanceStatus.present,
            ),
          );
          await attendanceRepo.upsert(
            AttendanceModel(
              id: AttendanceModel.generateId(student.id, sessNov22),
              studentId: student.id,
              groupId: groupA.id,
              date: sessNov22,
              status: AttendanceStatus.present,
            ),
          );

          // Settling October arrears ON Nov 22 (same calendar date, different purpose/session_date=null)
          await paymentRepo.recordTransaction(
            PaymentModel(
              id: 'p_oct_arrears',
              studentId: student.id,
              groupId: groupA.id,
              month: 10,
              year: 2026,
              amount: 60.0,
              totalDue: 60.0,
              type: PaymentType.full,
              date: sessNov22,
            ),
            PaymentTransactionModel(
              id: 'tx_oct_arrears',
              paymentId: 'p_oct_arrears',
              studentId: student.id,
              amount: 60.0,
              date: sessNov22,
              sessionDate: null,
              note: 'تسوية متأخرات شهر ١٠',
              createdAt: sessNov22,
            ),
          );

          // Payment in Group B on Nov 22 (must NEVER count toward Group A!)
          await paymentRepo.recordTransaction(
            PaymentModel(
              id: 'p_groupB',
              studentId: student.id,
              groupId: groupB.id,
              month: 11,
              year: 2026,
              amount: 80.0,
              totalDue: 80.0,
              type: PaymentType.full,
              date: sessNov22,
            ),
            PaymentTransactionModel(
              id: 'tx_groupB',
              paymentId: 'p_groupB',
              studentId: student.id,
              amount: 80.0,
              date: sessNov22,
              sessionDate: '2026-11-22',
              note: 'دفع حصة يوم ٢٢ نوفمبر ٢٠٢٦',
              createdAt: sessNov22,
            ),
          );

          // Verify Nov 22 in Group A still shows 0 paid before today's session is collected
          expect(
            await paymentRepo.getTransactionsForDay(sessNov22, groupId: groupA.id),
            isEmpty,
          );
          expect(
            await paymentRepo.getSessionNetPaidByStudent(sessNov22, groupId: groupA.id),
            isEmpty,
          );

          // Pay Nov 20 (60) and Nov 22 (part 40) via FinanceProvider.setPaymentExact with sessionDate
          await provider.loadForMonth(11, 2026);
          await provider.setPaymentExact(
            studentId: student.id,
            groupId: groupA.id,
            type: PaymentType.partial,
            totalDue: 120.0,
            exactAmountPaid: 60.0,
            overrideMonth: 11,
            overrideYear: 2026,
            paymentDate: sessNov20,
            sessionDate: sessNov20,
            note: 'دفع حصة يوم ٢٠ نوفمبر ٢٠٢٦',
          );
          await provider.setPaymentExact(
            studentId: student.id,
            groupId: groupA.id,
            type: PaymentType.partial,
            totalDue: 120.0,
            exactAmountPaid: 100.0, // 60 (Nov 20) + 40 (Nov 22)
            overrideMonth: 11,
            overrideYear: 2026,
            paymentDate: sessNov22,
            sessionDate: sessNov22,
            note: 'دفع حصة يوم ٢٢ نوفمبر ٢٠٢٦ (دفع جزئي)',
          );
        });

        // Open SessionPaymentScreen for Nov 22 -> undo subtracts ONLY 40 (Nov 22 net paid), keeping 60 from Nov 20!
        await tester.pumpWidget(
          _wrapScreen(
            SessionPaymentScreen(group: groupA, sessionDate: sessNov22),
            provider,
          ),
        );
        await _pumpUntilFound(tester, find.text('دفع جزئي · ٤٠ ج.م'));
        expect(find.text('دفع جزئي · ٤٠ ج.م'), findsOneWidget);

        await tester.tap(find.byTooltip('تراجع عن السداد').first);
        await _pumpAsyncWork(tester);

        late PaymentModel? novMonthAfterUndo;
        late Map<String, double> nov20NetAfter;
        late Map<String, double> nov22NetAfter;
        late Map<String, dynamic> zeroSummary;

        await tester.runAsync(() async {
          novMonthAfterUndo = await paymentRepo.getByStudentGroupMonth(
            student.id,
            groupA.id,
            11,
            2026,
          );
          nov20NetAfter = await paymentRepo.getSessionNetPaidByStudent(
            sessNov20,
            groupId: groupA.id,
          );
          nov22NetAfter = await paymentRepo.getSessionNetPaidByStudent(
            sessNov22,
            groupId: groupA.id,
          );
          zeroSummary = await paymentRepo.getStudentFinancialSummary(zeroAttStudent.id);
        });

        expect(novMonthAfterUndo?.amount, 60.0);
        expect(nov20NetAfter[student.id], 60.0);
        expect(nov22NetAfter[student.id], isNull);
        // Zero-attendance per_session student never gets inflated by fallback * effectiveSessionRate
        expect(zeroSummary['totalDue'], 0.0);
      },
    );
  });

  group('Task 3: Payment Methods, Batched Arrears, and Expense Categories Migration', () {
    late Database db;
    late GroupRepository groupRepo;
    late StudentRepository studentRepo;
    late PaymentRepository paymentRepo;
    late AttendanceRepository attendanceRepo;
    late ExpenseRepository expenseRepo;
    late FinanceProvider provider;

    setUp(() async {
      db = await _createTestDatabase();
      groupRepo = GroupRepository();
      studentRepo = StudentRepository();
      paymentRepo = PaymentRepository();
      attendanceRepo = AttendanceRepository();
      expenseRepo = ExpenseRepository();
      provider = FinanceProvider(
        paymentRepo: paymentRepo,
        groupRepo: groupRepo,
        studentRepo: studentRepo,
        attendanceRepo: attendanceRepo,
        expenseRepo: expenseRepo,
      );
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('ExpenseRepository migrates legacy SharedPreferences categories to SQLite once idempotently and supports add/delete', () async {
      SharedPreferences.setMockInitialValues({
        ExpenseRepository.legacyCustomCategoriesPrefsKey: ['كهرباء', 'أوراق طباعة', 'كهرباء'],
      });

      final migrated = await expenseRepo.getCustomCategories();
      expect(migrated, ['كهرباء', 'أوراق طباعة']);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(ExpenseRepository.legacyCustomCategoriesPrefsKey), isNull);

      await expenseRepo.addCustomCategory('إنترنت');
      await expenseRepo.addCustomCategory('إنترنت'); // duplicate safely ignored
      expect(await expenseRepo.getCustomCategories(), ['كهرباء', 'أوراق طباعة', 'إنترنت']);

      await expenseRepo.deleteCustomCategory('كهرباء');
      expect(await expenseRepo.getCustomCategories(), ['أوراق طباعة', 'إنترنت']);
      // Deleted category stays deleted on subsequent loads
      expect(await expenseRepo.getCustomCategories(), ['أوراق طباعة', 'إنترنت']);
    });

    test('PaymentRepository.getPriorArrearsByStudent and FinanceProvider compute batched prior arrears across monthly, per_session, and exempt students', () async {
      final monthlyGroup = GroupModel(
        id: 'g_arr_m',
        name: 'مجموعة شهرية',
        type: GroupType.center,
        days: const [],
        paymentMode: 'monthly',
        monthlyPrice: 200,
        createdAt: DateTime(2026, 9, 1),
      );
      final sessionGroup = GroupModel(
        id: 'g_arr_s',
        name: 'مجموعة حصة',
        type: GroupType.center,
        days: const [GroupDay(day: 'السبت', time: '16:00')],
        paymentMode: 'per_session',
        sessionPrice: 60,
        monthlyPrice: 0,
        createdAt: DateTime(2026, 9, 1),
      );
      // Enrolled in Oct 2026: paid 50 in Oct (remaining 150), unrecorded Nov (200) -> 350 prior to Dec 2026
      final sMonthly = StudentModel(
        id: 's_arr_m',
        name: 'خالد سامي',
        phone: '0101',
        parentPhone: '0102',
        level: 5,
        groupId: monthlyGroup.id,
        createdAt: DateTime(2026, 10, 1),
      );
      // Attended 2 sessions in Nov (120), paid 60 -> 60 prior to Dec 2026
      final sSession = StudentModel(
        id: 's_arr_s',
        name: 'سلمى هاني',
        phone: '0103',
        parentPhone: '0104',
        level: 5,
        groupId: sessionGroup.id,
        paymentMode: 'per_session',
        createdAt: DateTime(2026, 10, 1),
      );
      final sExempt = StudentModel(
        id: 's_arr_ex',
        name: 'نور محمد',
        phone: '0105',
        parentPhone: '0106',
        level: 5,
        groupId: monthlyGroup.id,
        discountType: 'exempt',
        createdAt: DateTime(2026, 10, 1),
      );

      await groupRepo.insert(monthlyGroup);
      await groupRepo.insert(sessionGroup);
      await studentRepo.insert(sMonthly);
      await studentRepo.insert(sSession);
      await studentRepo.insert(sExempt);

      await paymentRepo.upsert(PaymentModel(
        id: 'p_oct_m',
        studentId: sMonthly.id,
        groupId: monthlyGroup.id,
        month: 10,
        year: 2026,
        amount: 50,
        totalDue: 200,
        type: PaymentType.partial,
        date: DateTime(2026, 10, 10),
      ));
      // Future/current Dec row should NOT be counted in prior arrears for Dec 2026
      await paymentRepo.upsert(PaymentModel(
        id: 'p_dec_m',
        studentId: sMonthly.id,
        groupId: monthlyGroup.id,
        month: 12,
        year: 2026,
        amount: 0,
        totalDue: 200,
        type: PaymentType.unpaid,
        date: DateTime(2026, 12, 1),
      ));

      await attendanceRepo.upsert(AttendanceModel(
        id: AttendanceModel.generateId(sSession.id, DateTime(2026, 11, 7)),
        studentId: sSession.id,
        groupId: sessionGroup.id,
        date: DateTime(2026, 11, 7),
        status: AttendanceStatus.present,
      ));
      await attendanceRepo.upsert(AttendanceModel(
        id: AttendanceModel.generateId(sSession.id, DateTime(2026, 11, 14)),
        studentId: sSession.id,
        groupId: sessionGroup.id,
        date: DateTime(2026, 11, 14),
        status: AttendanceStatus.present,
      ));
      await paymentRepo.upsert(PaymentModel(
        id: 'p_nov_s',
        studentId: sSession.id,
        groupId: sessionGroup.id,
        month: 11,
        year: 2026,
        amount: 60,
        totalDue: 120,
        type: PaymentType.partial,
        date: DateTime(2026, 11, 7),
      ));

      final arrears = await paymentRepo.getPriorArrearsByStudent(
        beforeMonth: 12,
        beforeYear: 2026,
      );
      expect(arrears[sMonthly.id], 350.0);
      expect(arrears[sSession.id], 60.0);
      expect(arrears[sExempt.id], isNull);

      await provider.loadForMonth(12, 2026);
      final monthlySummary = provider.summaries.firstWhere((g) => g.groupId == monthlyGroup.id);
      final monthlyStatus = monthlySummary.studentStatuses.firstWhere((s) => s.student.id == sMonthly.id);
      expect(monthlyStatus.priorArrears, 350.0);
    });

    testWidgets('StudentFinancialDetailsScreen records selected paymentMethod (instapay) and PaymentHistoryScreen filters it accurately', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final group = GroupModel(
        id: 'g_instapay',
        name: 'مجموعة الهندسة',
        type: GroupType.center,
        days: const [],
        paymentMode: 'monthly',
        monthlyPrice: 300,
        createdAt: DateTime(2026, 11, 1),
      );
      final student = StudentModel(
        id: 's_instapay',
        name: 'ياسين فؤاد',
        phone: '0109',
        parentPhone: '0110',
        level: 5,
        groupId: group.id,
        createdAt: DateTime(2026, 11, 1),
      );

      await tester.runAsync(() async {
        await groupRepo.insert(group);
        await studentRepo.insert(student);
        await provider.loadForMonth(11, 2026);
      });

      await tester.pumpWidget(
        _wrapScreen(
          StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
          provider,
        ),
      );
      await _pumpUntilFound(tester, find.text('تسجيل دفعة'));

      await tester.tap(find.text('تسجيل دفعة'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextField, 'مبلغ الدفعة الجديدة (ج.م)'), '300');
      await tester.tap(find.text('إنستاباي'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('حفظ وتأكيد الدفعة'));
      await _pumpAsyncWork(tester);
      await tester.pump(const Duration(milliseconds: 300));

      late List<Map<String, dynamic>> instapayRows;
      await tester.runAsync(() async {
        instapayRows = await paymentRepo.getTransactionsWithDetails(
          paymentMethod: 'instapay',
        );
      });

      expect(instapayRows.length, 1);
      expect(instapayRows.single['payment_method'], 'instapay');
      expect((instapayRows.single['amount'] as num).toDouble(), 300.0);

      // Verify PaymentHistoryScreen exposes "إنستاباي" filter chip and displays the transaction
      await tester.pumpWidget(
        _wrapScreen(const PaymentHistoryScreen(), provider),
      );
      await _pumpUntilFound(tester, find.text('ياسين فؤاد'));

      expect(find.widgetWithText(FilterChip, 'فودافون كاش'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'إنستاباي'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'تحويل بنكي'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'إنستاباي'));
      await _pumpAsyncWork(tester);
      expect(find.text('ياسين فؤاد'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'فودافون كاش'));
      await _pumpAsyncWork(tester);
      expect(find.text('ياسين فؤاد'), findsNothing);
    });
  });
}
