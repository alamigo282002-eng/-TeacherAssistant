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
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/payment_model.dart';
import 'package:helper/data/models/payment_transaction_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/data/repositories/attendance_repository.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/payment_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:helper/features/finance/session_payment_screen.dart';
import 'package:helper/features/finance/student_financial_details_screen.dart';
import 'package:helper/features/finance/subscriptions_screen.dart';
import 'package:helper/features/groups/group_profile_screen.dart';
import 'package:helper/features/groups/groups_provider.dart';
import 'package:helper/features/settings/settings_provider.dart';

Future<Database> _createTestDb() async {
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

class _FakeGroupsProvider extends ChangeNotifier implements GroupsProvider {
  @override
  final List<GroupModel> groups;
  _FakeGroupsProvider(this.groups);
  @override
  Future<void> loadGroups({bool silent = false}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSettingsProvider extends ChangeNotifier implements SettingsProvider {
  @override
  String get teacherName => 'المعلم';
  @override
  String get templatePayment => 'تذكير سداد {amount}';
  @override
  String get templatePaymentReceipt => 'تم استلام {paid}';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingFinanceProvider extends ChangeNotifier implements FinanceProvider {
  @override
  int get month => 12;
  @override
  int get year => 2026;
  @override
  bool get loading => false;
  @override
  final List<GroupModel> groups;
  @override
  final List<GroupPaymentSummary> summaries;
  final List<Map<String, Object?>> calls = [];

  _RecordingFinanceProvider({
    required this.groups,
    required this.summaries,
  });

  @override
  Future<void> loadPayments() async {}

  @override
  Future<void> loadForMonth(int month, int year) async {}

  @override
  Future<PaymentSaveResult> setPaymentExact({
    required String studentId,
    required String groupId,
    required PaymentType type,
    required double totalDue,
    required double exactAmountPaid,
    int? overrideMonth,
    int? overrideYear,
    DateTime? paymentDate,
    DateTime? sessionDate,
    String paymentMethod = 'cash',
    String? note,
  }) async {
    calls.add({
      'studentId': studentId,
      'groupId': groupId,
      'type': type,
      'totalDue': totalDue,
      'exactAmountPaid': exactAmountPaid,
      'paymentDate': paymentDate,
      'sessionDate': sessionDate,
      'note': note,
    });
    return PaymentSaveResult.recorded;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapWithProviders(
  Widget child, {
  required FinanceProvider financeProvider,
  GroupsProvider? groupsProvider,
  SettingsProvider? settingsProvider,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<FinanceProvider>.value(value: financeProvider),
      ChangeNotifierProvider<GroupsProvider>.value(
        value: groupsProvider ?? _FakeGroupsProvider(financeProvider.groups),
      ),
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settingsProvider ?? _FakeSettingsProvider(),
      ),
    ],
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('ar', null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets(
    'GroupProfileScreen ignores stale monthlyPrice (1000) on per_session groups and handles zero-session & advance credit cleanly',
    (tester) async {
      final db = (await tester.runAsync(_createTestDb))!;
      try {
        final sessionDate = DateTime(2026, 12, 1);
        final group = GroupModel(
          id: 'g_daily',
          name: 'مجموعه يوميا',
          type: GroupType.center,
          days: const [GroupDay(day: 'الثلاثاء', time: '17:00')],
          paymentMode: 'per_session',
          monthlyPrice: 1000, // Estimated monthly amount saved by AddEditGroupScreen
          sessionPrice: 50,
          createdAt: sessionDate,
        );

        final sAbsent = StudentModel(
          id: 's_ahmad',
          name: 'احمد',
          phone: '',
          parentPhone: '',
          level: 5,
          groupId: group.id,
          paymentMode: 'per_session',
          createdAt: sessionDate,
        );
        final sPaid = StudentModel(
          id: 's_11',
          name: 'طالب ١١',
          phone: '',
          parentPhone: '',
          level: 5,
          groupId: group.id,
          paymentMode: 'per_session',
          createdAt: sessionDate,
        );
        final sSurplus = StudentModel(
          id: 's_44',
          name: 'طالب ٤٤',
          phone: '',
          parentPhone: '',
          level: 5,
          groupId: group.id,
          paymentMode: 'per_session',
          createdAt: sessionDate,
        );

        final fp = FinanceProvider();
        await tester.runAsync(() async {
          await GroupRepository().insert(group);
          final stuRepo = StudentRepository();
          await stuRepo.insert(sAbsent);
          await stuRepo.insert(sPaid);
          await stuRepo.insert(sSurplus);

          final attRepo = AttendanceRepository();
          await attRepo.upsert(AttendanceModel(
            id: AttendanceModel.generateId(sAbsent.id, sessionDate),
            studentId: sAbsent.id,
            groupId: group.id,
            date: sessionDate,
            status: AttendanceStatus.absent,
          ));
          await attRepo.upsert(AttendanceModel(
            id: AttendanceModel.generateId(sPaid.id, sessionDate),
            studentId: sPaid.id,
            groupId: group.id,
            date: sessionDate,
            status: AttendanceStatus.present,
          ));
          await attRepo.upsert(AttendanceModel(
            id: AttendanceModel.generateId(sSurplus.id, sessionDate),
            studentId: sSurplus.id,
            groupId: group.id,
            date: sessionDate,
            status: AttendanceStatus.absent,
          ));

          final nowTs = DateTime.now();
          final payRepo = PaymentRepository();
          await payRepo.recordTransaction(
            PaymentModel(
              id: 'p_11',
              studentId: sPaid.id,
              groupId: group.id,
              month: 12,
              year: 2026,
              amount: 50,
              totalDue: 50,
              type: PaymentType.full,
              date: sessionDate,
            ),
            PaymentTransactionModel(
              id: 't_11',
              paymentId: 'p_11',
              studentId: sPaid.id,
              amount: 50,
              date: nowTs,
              note: 'دفع حصة',
              createdAt: nowTs,
            ),
          );
          await payRepo.recordTransaction(
            PaymentModel(
              id: 'p_44',
              studentId: sSurplus.id,
              groupId: group.id,
              month: 12,
              year: 2026,
              amount: 50,
              totalDue: 0,
              type: PaymentType.full,
              date: sessionDate,
            ),
            PaymentTransactionModel(
              id: 't_44',
              paymentId: 'p_44',
              studentId: sSurplus.id,
              amount: 50,
              date: nowTs,
              note: 'سداد كامل',
              createdAt: nowTs,
            ),
          );

          await fp.loadForMonth(12, 2026);
        });

        await tester.pumpWidget(
          _wrapWithProviders(
            GroupProfileScreen(group: group),
            financeProvider: fp,
          ),
        );
        await _pumpUntilFound(tester, find.text('احمد'));
        for (var i = 0; i < 25; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump();
        }
        await tester.pump(const Duration(seconds: 1));

        expect(find.textContaining('١,٠٠٠'), findsNothing);
        expect(find.textContaining('٩٥٠'), findsNothing);
        expect(find.text('لا توجد حصص'), findsOneWidget);
        expect(find.text('لا توجد حصص مسجلة'), findsOneWidget);
        expect(find.text('رصيد مقدم'), findsOneWidget);
        expect(find.text('مدفوع ٥٠ ج.م · بدون حصص مستحقة'), findsOneWidget);
        expect(find.text('تم الدفع ✓'), findsOneWidget);
      } finally {
        await tester.runAsync(() async {
          await db.close();
          DatabaseHelper.setMockDatabase(null);
        });
      }
    },
  );

  testWidgets(
    'SessionPaymentScreen uses live transaction timestamps even when sessionDate is midnight, and PaymentRepository orders undo first',
    (tester) async {
      final db = (await tester.runAsync(_createTestDb))!;
      try {
        final midnightSession = DateTime(2026, 12, 1);
        final group = GroupModel(
          id: 'g_sess_time',
          name: 'مجموعه يوميا',
          type: GroupType.center,
          days: const [],
          paymentMode: 'per_session',
          monthlyPrice: 1000,
          sessionPrice: 50,
          createdAt: midnightSession,
        );
        final student = StudentModel(
          id: 's_time',
          name: 'عمر حسن',
          phone: '',
          parentPhone: '',
          level: 5,
          groupId: group.id,
          paymentMode: 'per_session',
          createdAt: midnightSession,
        );

        await tester.runAsync(() async {
          await GroupRepository().insert(group);
          await StudentRepository().insert(student);
          await AttendanceRepository().upsert(AttendanceModel(
            id: AttendanceModel.generateId(student.id, midnightSession),
            studentId: student.id,
            groupId: group.id,
            date: midnightSession,
            status: AttendanceStatus.present,
          ));
        });

        final fakeProvider = _RecordingFinanceProvider(
          groups: [group],
          summaries: [
            GroupPaymentSummary(
              groupId: group.id,
              groupName: group.name,
              paymentMode: 'per_session',
              monthlyPrice: 1000,
              sessionPrice: 50,
              studentStatuses: [
                StudentPaymentStatus(
                  student: student,
                  paymentType: PaymentType.unpaid,
                  amountPaid: 0,
                  attendedSessionsCount: 1,
                  customDue: 50,
                ),
              ],
            ),
          ],
        );

        final beforeTap = DateTime.now();
        await tester.pumpWidget(
          _wrapWithProviders(
            SessionPaymentScreen(group: group, sessionDate: midnightSession),
            financeProvider: fakeProvider,
          ),
        );
        await _pumpUntilFound(tester, find.text('عمر حسن'));

        await tester.tap(find.text('سداد الحصة'));
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump();
          if (fakeProvider.calls.isNotEmpty) break;
        }
        await tester.pump(const Duration(seconds: 2));

        expect(fakeProvider.calls.length, 1);
        final recordedPaymentDate = fakeProvider.calls.first['paymentDate'] as DateTime;
        expect(fakeProvider.calls.first['sessionDate'], midnightSession);
        expect(
          recordedPaymentDate.isAfter(beforeTap.subtract(const Duration(seconds: 2))),
          isTrue,
        );

        // Verify tie-breaker ordering on PaymentRepository history
        await tester.runAsync(() async {
          final payRepo = PaymentRepository();
          final sameMoment = DateTime(2026, 12, 1, 15, 40);
          await payRepo.recordTransaction(
            PaymentModel(
              id: 'p_hist',
              studentId: student.id,
              groupId: group.id,
              month: 12,
              year: 2026,
              amount: 50,
              totalDue: 50,
              type: PaymentType.full,
              date: sameMoment,
            ),
            PaymentTransactionModel(
              id: 'tx_1_pay',
              paymentId: 'p_hist',
              studentId: student.id,
              amount: 50,
              date: sameMoment,
              note: 'دفع حصة',
              createdAt: sameMoment,
            ),
          );
          await payRepo.recordTransaction(
            PaymentModel(
              id: 'p_hist',
              studentId: student.id,
              groupId: group.id,
              month: 12,
              year: 2026,
              amount: 0,
              totalDue: 50,
              type: PaymentType.unpaid,
              date: sameMoment,
            ),
            PaymentTransactionModel(
              id: 'tx_2_undo',
              paymentId: 'p_hist',
              studentId: student.id,
              amount: -50,
              date: sameMoment,
              note: 'إلغاء سداد حصة',
              createdAt: sameMoment.add(const Duration(seconds: 10)),
            ),
          );

          final rows = await payRepo.getTransactionsWithDetails(studentId: student.id);
          expect(rows.length, 2);
          expect(rows.first['id'], 'tx_2_undo');
          expect((rows.first['amount'] as num).toDouble(), -50.0);
        });
      } finally {
        await tester.runAsync(() async {
          await db.close();
          DatabaseHelper.setMockDatabase(null);
        });
      }
    },
  );

  testWidgets(
    'StudentFinancialDetailsScreen and SubscriptionsScreen label advance credit clearly instead of fully settled when totalDue is zero',
    (tester) async {
      final db = (await tester.runAsync(_createTestDb))!;
      try {
        final dec1 = DateTime(2026, 12, 1);
        final group = GroupModel(
          id: 'g_adv',
          name: 'مجموعه يوميا',
          type: GroupType.center,
          days: const [],
          paymentMode: 'per_session',
          monthlyPrice: 1000,
          sessionPrice: 50,
          createdAt: dec1,
        );
        final student = StudentModel(
          id: 's_adv',
          name: 'طالب ٤٤',
          phone: '',
          parentPhone: '',
          level: 5,
          groupId: group.id,
          paymentMode: 'per_session',
          createdAt: dec1,
        );

        final fp = FinanceProvider();
        await tester.runAsync(() async {
          await GroupRepository().insert(group);
          await StudentRepository().insert(student);
          final nowTs = DateTime.now();
          await PaymentRepository().recordTransaction(
            PaymentModel(
              id: 'p_adv',
              studentId: student.id,
              groupId: group.id,
              month: 12,
              year: 2026,
              amount: 50,
              totalDue: 0,
              type: PaymentType.full,
              date: dec1,
            ),
            PaymentTransactionModel(
              id: 't_adv',
              paymentId: 'p_adv',
              studentId: student.id,
              amount: 50,
              date: nowTs,
              note: 'سداد كامل',
              createdAt: nowTs,
            ),
          );
          await fp.loadForMonth(12, 2026);
        });

        await tester.pumpWidget(
          _wrapWithProviders(
            StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
            financeProvider: fp,
          ),
        );
        await _pumpUntilFound(tester, find.text('رصيد مقدم ٥٠ ج.م'));

        expect(find.text('رصيد مقدم ٥٠ ج.م'), findsOneWidget);
        expect(find.text('مدفوع بدون حصص'), findsOneWidget);
        expect(find.text('المدفوع: ٥٠ ج.م (بدون حصص مستحقة)'), findsOneWidget);
        expect(find.text('مسدد بالكامل'), findsNothing);
        expect(find.text('مدفوع بالكامل'), findsNothing);

        await tester.pumpWidget(
          _wrapWithProviders(
            SubscriptionsScreen(initialGroupId: group.id),
            financeProvider: fp,
          ),
        );
        await _pumpUntilFound(tester, find.text('طالب ٤٤'));
        expect(find.text('رصيد مقدم'), findsOneWidget);
      } finally {
        await tester.runAsync(() async {
          await db.close();
          DatabaseHelper.setMockDatabase(null);
        });
      }
    },
  );
}
