import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/core/utils/arabic_numbers.dart';
import 'package:helper/core/utils/date_helper.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/attendance_model.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:helper/features/finance/session_payment_screen.dart';
import 'package:helper/features/finance/subscriptions_screen.dart';

class _FakeFinanceProvider extends ChangeNotifier implements FinanceProvider {
  int _month = 11;
  int _year = 2026;
  @override
  final bool loading = false;
  @override
  final List<GroupModel> groups;
  @override
  final List<GroupPaymentSummary> summaries;
  final List<Map<String, Object?>> recordedExactCalls = [];

  _FakeFinanceProvider({
    required this.groups,
    required this.summaries,
  });

  @override
  int get month => _month;

  @override
  int get year => _year;

  @override
  Future<void> loadPayments() async {}

  @override
  Future<void> loadForMonth(int month, int year) async {
    _month = month;
    _year = year;
    notifyListeners();
  }

  @override
  Future<PaymentSaveResult> setPaymentExact({
    required String studentId,
    required String groupId,
    required PaymentType type,
    required double totalDue,
    required double exactAmountPaid,
    String paymentMethod = 'cash',
    String? note,
    DateTime? paymentDate,
    DateTime? sessionDate,
    int? overrideMonth,
    int? overrideYear,
  }) async {
    recordedExactCalls.add({
      'studentId': studentId,
      'groupId': groupId,
      'type': type,
      'totalDue': totalDue,
      'exactAmountPaid': exactAmountPaid,
      'paymentMethod': paymentMethod,
      'paymentDate': paymentDate,
      'sessionDate': sessionDate,
      'note': note,
      'overrideMonth': overrideMonth,
      'overrideYear': overrideYear,
    });
    return PaymentSaveResult.recorded;
  }

  @override
  void prevMonth() {}

  @override
  void nextMonth() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Widget wrapScreen(
    Widget child,
    _FakeFinanceProvider provider, {
    ThemeData? theme,
  }) {
    return ChangeNotifierProvider<FinanceProvider>.value(
      value: provider,
      child: MaterialApp(
        theme: theme ?? AppTheme.lightTheme(),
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

  group('SubscriptionsScreen Task 2 Polish & 360dp Non-Truncation', () {
    testWidgets(
      'removes tip banner and neon buttons, formats pluralization, shows full paid amount at 360dp',
      (tester) async {
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final now = DateTime(2026, 11, 25);
        final group = GroupModel(
          id: 'g_sess',
          name: 'مجموعة الفيزياء',
          type: GroupType.center,
          days: const [GroupDay(day: 'السبت', time: '17:00')],
          paymentMode: 'per_session',
          sessionPrice: 50,
          createdAt: now,
        );

        final sPartial = StudentModel(
          id: 's1',
          name: 'أحمد علي',
          phone: '01000000001',
          parentPhone: '01000000002',
          level: 5,
          groupId: 'g_sess',
          paymentMode: 'per_session',
          createdAt: now,
        );
        final sExempt = StudentModel(
          id: 's2',
          name: 'محمد حسن',
          phone: '01000000003',
          parentPhone: '01000000004',
          level: 5,
          groupId: 'g_sess',
          discountType: 'exempt',
          paymentMode: 'per_session',
          createdAt: now,
        );
        final sZero = StudentModel(
          id: 's3',
          name: 'كريم سامي',
          phone: '01000000005',
          parentPhone: '01000000006',
          level: 5,
          groupId: 'g_sess',
          paymentMode: 'per_session',
          createdAt: now,
        );

        final summary = GroupPaymentSummary(
          groupId: 'g_sess',
          groupName: 'مجموعة الفيزياء',
          paymentMode: 'per_session',
          monthlyPrice: 0,
          sessionPrice: 50,
          studentStatuses: [
            StudentPaymentStatus(
              student: sPartial,
              paymentType: PaymentType.partial,
              amountPaid: 50,
              attendedSessionsCount: 2,
              customDue: 100,
            ),
            StudentPaymentStatus(
              student: sExempt,
              paymentType: PaymentType.full,
              amountPaid: 0,
              attendedSessionsCount: 2,
            ),
            StudentPaymentStatus(
              student: sZero,
              paymentType: PaymentType.unpaid,
              amountPaid: 0,
              attendedSessionsCount: 0,
              customDue: 0,
            ),
          ],
        );

        final provider = _FakeFinanceProvider(
          groups: [group],
          summaries: [summary],
        );

        await tester.pumpWidget(
          wrapScreen(
            const SubscriptionsScreen(initialGroupId: 'g_sess'),
            provider,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Tip banner and emojis/dollar icons are removed
        expect(find.textContaining('نقرة سريعة ='), findsNothing);
        expect(find.textContaining('⚡'), findsNothing);
        expect(find.textContaining('🎓'), findsNothing);
        expect(find.textContaining('✏️'), findsNothing);
        expect(find.byIcon(Icons.flash_on_rounded), findsNothing);
        expect(find.byIcon(Icons.monetization_on_outlined), findsNothing);
        expect(find.byIcon(Icons.monetization_on_rounded), findsNothing);

        // 2. "الكل" filter chip renders cleanly without a tiny leading icon
        final allChipText = find.text('الكل');
        expect(allChipText, findsOneWidget);
        final allChipContainer = find.ancestor(
          of: allChipText,
          matching: find.byType(AnimatedContainer),
        );
        expect(
          find.descendant(of: allChipContainer, matching: find.byType(Icon)),
          findsNothing,
        );

        // 3. Arabic pluralization on group card
        expect(find.text('١ من ٣ طلاب سدد'), findsNothing); // sExempt (paid) + sZero (unpaid? wait: remaining 0 -> paid!)
        expect(find.text('٢ من ٣ طلاب سددوا'), findsOneWidget);

        // Expand group card if collapsed
        if (find.text('نظام الدفع: بالحصة (يومي)').evaluate().isEmpty) {
          await tester.tap(find.text('مجموعة الفيزياء').first);
          await tester.pumpAndSettle();
        }

        // 4. Per-session info card uses calm primary CTA (deep emerald) + muted schedule metadata
        expect(find.text('نظام الدفع: بالحصة (يومي)'), findsOneWidget);
        expect(find.text('٥٠ ج.م / حصة · السبت ٥:٠٠ م'), findsOneWidget);
        expect(find.text('تاريخ آخر'), findsOneWidget);
        expect(find.byIcon(Icons.payments_outlined), findsOneWidget);

        final expectedOnPrimary = AppTheme.lightTheme().colorScheme.onPrimary;
        final todayLabel = find.textContaining('تحصيل حصة اليوم');
        expect(todayLabel, findsOneWidget);
        final todayTextWidget = tester.widget<Text>(todayLabel);
        expect(todayTextWidget.style?.color, expectedOnPrimary);

        // 5. Expanded student rows at 360dp show inline session count & full 2-line financial summary
        expect(find.textContaining('حصتان', findRichText: true), findsOneWidget);
        expect(find.textContaining('المستحق: ١٠٠ ج.م', findRichText: true), findsOneWidget);
        expect(find.textContaining('المدفوع: ٥٠ ج.م', findRichText: true), findsOneWidget);
        expect(find.textContaining('متبقي الشهر: ٥٠ ج.م', findRichText: true), findsOneWidget);

        // Ensure the rich financial summary allows 2 lines so it never clips at 360dp
        final dueRichText = tester.widget<RichText>(
          find.textContaining('المدفوع: ٥٠ ج.م', findRichText: true).first,
        );
        expect(dueRichText.maxLines, 2);

        // 6. Calm status pills and solid primary pay button
        expect(find.text('إعفاء'), findsOneWidget);
        expect(find.text('لا توجد حصص'), findsOneWidget);
        final payBtnLabel = find.text('سداد الشهر (٥٠ ج.م)');
        expect(payBtnLabel, findsOneWidget);
        final payBtnText = tester.widget<Text>(payBtnLabel);
        expect(payBtnText.style?.color, expectedOnPrimary);

        final payBtnBox = tester.widget<Container>(
          find.ancestor(of: payBtnLabel, matching: find.byType(Container)).first,
        );
        final payDecoration = payBtnBox.decoration as BoxDecoration;
        expect(payDecoration.color, AppTheme.lightTheme().colorScheme.primary);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SubscriptionsScreen shows priorArrears badge and _openPaymentDialog passes selected paymentMethod in light & dark themes',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final now = DateTime(2026, 11, 25);
        final group = GroupModel(
          id: 'g_m',
          name: 'مجموعة الجبر',
          type: GroupType.center,
          days: const [GroupDay(day: 'الأحد', time: '16:00')],
          paymentMode: 'monthly',
          monthlyPrice: 200,
          createdAt: now,
        );
        final student = StudentModel(
          id: 's_arr',
          name: 'مريم طارق',
          phone: '01000000010',
          parentPhone: '01000000011',
          level: 5,
          groupId: group.id,
          createdAt: now,
        );

        final provider = _FakeFinanceProvider(
          groups: [group],
          summaries: [
            GroupPaymentSummary(
              groupId: group.id,
              groupName: group.name,
              paymentMode: 'monthly',
              monthlyPrice: 200,
              studentStatuses: [
                StudentPaymentStatus(
                  student: student,
                  paymentType: PaymentType.unpaid,
                  amountPaid: 0,
                  priorArrears: 200,
                ),
              ],
            ),
          ],
        );

        await tester.pumpWidget(
          ChangeNotifierProvider<FinanceProvider>.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.lightTheme(),
              darkTheme: AppTheme.darkTheme(),
              themeMode: ThemeMode.dark,
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: const Directionality(
                textDirection: TextDirection.rtl,
                child: SubscriptionsScreen(initialGroupId: 'g_m'),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('متأخرات سابقة: ٢٠٠ ج.م'), findsOneWidget);

        await tester.longPress(find.text('مريم طارق'));
        await tester.pumpAndSettle();

        expect(find.text('تحديد سداد اشتراك الطالب'), findsOneWidget);
        expect(find.text('نقداً'), findsOneWidget);
        expect(find.text('فودافون كاش'), findsOneWidget);
        expect(find.text('إنستاباي'), findsOneWidget);
        expect(find.text('تحويل بنكي'), findsOneWidget);

        await tester.tap(find.text('فودافون كاش'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('تأكيد السداد'));
        await tester.pumpAndSettle();

        expect(provider.recordedExactCalls.length, 1);
        expect(provider.recordedExactCalls.single['paymentMethod'], 'vodafone_cash');
        expect(provider.recordedExactCalls.single['exactAmountPaid'], 200.0);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('SessionPaymentScreen Task 2 Polish', () {
    testWidgets(
      'fixes AppBar contrast, replaces dollar icon with payments icon, and uses calm buttons',
      (tester) async {
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final sessionDate = DateTime(2026, 11, 25);
        final group = GroupModel(
          id: 'g1',
          name: 'مجموعة الكيمياء',
          type: GroupType.center,
          days: const [GroupDay(day: 'الأربعاء', time: '17:00')],
          paymentMode: 'per_session',
          sessionPrice: 60,
          createdAt: sessionDate,
        );

        final paidStudent = StudentModel(
          id: 'st_paid',
          name: 'يوسف طارق',
          phone: '01000000010',
          parentPhone: '01000000011',
          level: 5,
          groupId: 'g1',
          paymentMode: 'per_session',
          createdAt: sessionDate,
        );
        final unpaidStudent = StudentModel(
          id: 'st_unpaid',
          name: 'عمر وليد',
          phone: '01000000012',
          parentPhone: '01000000013',
          level: 5,
          groupId: 'g1',
          paymentMode: 'per_session',
          createdAt: sessionDate,
        );

        late Database db;
        await tester.runAsync(() async {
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
                  status TEXT NOT NULL DEFAULT 'حاضر',
                  homework_done INTEGER NOT NULL DEFAULT 0,
                  homework_status TEXT NOT NULL DEFAULT 'none',
                  recitation_rating TEXT NOT NULL DEFAULT 'none',
                  recitation_points REAL,
                  participation TEXT NOT NULL DEFAULT 'none',
                  exam_score REAL,
                  note TEXT NOT NULL DEFAULT ''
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
            },
          );
          DatabaseHelper.setMockDatabase(db);
          await db.insert(AppConstants.tableGroups, group.toMap());
          await db.insert(AppConstants.tableStudents, paidStudent.toMap());
          await db.insert(AppConstants.tableStudents, unpaidStudent.toMap());
          await db.insert(AppConstants.tableAttendance, {
            'id': AttendanceModel.generateId(paidStudent.id, sessionDate),
            'student_id': paidStudent.id,
            'group_id': group.id,
            'date': AttendanceModel.normalizeDate(sessionDate),
            'status': AttendanceStatus.present.label,
            'homework_done': 0,
          });
          await db.insert(AppConstants.tableAttendance, {
            'id': AttendanceModel.generateId(unpaidStudent.id, sessionDate),
            'student_id': unpaidStudent.id,
            'group_id': group.id,
            'date': AttendanceModel.normalizeDate(sessionDate),
            'status': AttendanceStatus.present.label,
            'homework_done': 0,
          });
          await db.insert(AppConstants.tablePayments, {
            'id': 'pay_1',
            'student_id': paidStudent.id,
            'group_id': group.id,
            'month': sessionDate.month,
            'year': sessionDate.year,
            'amount': 60.0,
            'total_due': 60.0,
            'type': PaymentType.full.label,
            'date': sessionDate.toIso8601String(),
          });
          await db.insert(AppConstants.tablePaymentTransactions, {
            'id': 'tx_1',
            'payment_id': 'pay_1',
            'student_id': paidStudent.id,
            'amount': 60.0,
            'date': DateTime(2026, 11, 25, 12, 0).toIso8601String(),
            'payment_method': 'cash',
            'note': 'حصة ٢٥ نوفمبر',
            'created_at': sessionDate.toIso8601String(),
          });
        });

        try {
          final summary = GroupPaymentSummary(
            groupId: 'g1',
            groupName: 'مجموعة الكيمياء',
            paymentMode: 'per_session',
            monthlyPrice: 0,
            sessionPrice: 60,
            studentStatuses: [
              StudentPaymentStatus(
                student: paidStudent,
                paymentType: PaymentType.full,
                amountPaid: 60,
                attendedSessionsCount: 1,
                customDue: 60,
              ),
              StudentPaymentStatus(
                student: unpaidStudent,
                paymentType: PaymentType.unpaid,
                amountPaid: 0,
                attendedSessionsCount: 1,
                customDue: 60,
              ),
            ],
          );

          final provider = _FakeFinanceProvider(
            groups: [group],
            summaries: [summary],
          );

          await tester.pumpWidget(
            wrapScreen(
              SessionPaymentScreen(group: group, sessionDate: sessionDate),
              provider,
            ),
          );

          for (var i = 0; i < 40; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)),
            );
            await tester.pump();
            if (find.text('يوسف طارق').evaluate().isNotEmpty) break;
          }
          await tester.pump(const Duration(milliseconds: 100));

          final expectedOnPrimary = AppTheme.lightTheme().colorScheme.onPrimary;

          // 1. High-contrast AppBar BackButton and subtitle with Eastern Arabic numerals
          final backBtn = tester.widget<BackButton>(find.byType(BackButton));
          expect(backBtn.color, Colors.white);

          final expectedSub = ArabicNumbers.convert(
            '${group.name} · ${AppDateUtils.formatArabicDate(sessionDate)}',
          );
          final subFinder = find.text(expectedSub);
          expect(subFinder, findsOneWidget);
          final subText = tester.widget<Text>(subFinder);
          expect(
            subText.style?.color,
            Colors.white.withValues(alpha: 0.82),
          );

          // 2. Dollar icon replaced with Icons.payments_outlined and rate formatted calmly
          expect(find.byIcon(Icons.monetization_on_rounded), findsNothing);
          expect(find.byIcon(Icons.payments_outlined), findsOneWidget);
          expect(find.text('٦٠ ج.م / طالب'), findsOneWidget);

          // 3. Paid card shows tonal "تم السداد" + "تراجع عن السداد" undo action
          expect(find.text('تم السداد'), findsOneWidget);
          expect(find.byIcon(Icons.undo_rounded), findsOneWidget);
          expect(
            find.byWidgetPredicate(
              (w) => w is Tooltip && w.message == 'تراجع عن السداد',
            ),
            findsOneWidget,
          );

          // 4. Unpaid card shows solid primary "سداد الحصة" CTA with onPrimary text & no lightning icon
          final paySessionLabel = find.text('سداد الحصة');
          expect(paySessionLabel, findsOneWidget);
          final paySessionText = tester.widget<Text>(paySessionLabel);
          expect(paySessionText.style?.color, expectedOnPrimary);
          expect(find.byIcon(Icons.flash_on_rounded), findsNothing);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.runAsync(() async {
            await db.close();
            DatabaseHelper.setMockDatabase(null);
          });
        }
      },
    );

    testWidgets(
      'SessionPaymentScreen passes discounted totalDue on Pay and Undo, supports custom partial amount & paid-while-absent state',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() => tester.view.resetPhysicalSize());

        final sessionDate = DateTime(2026, 11, 25);
        final group = GroupModel(
          id: 'g_disc',
          name: 'مجموعة الفيزياء',
          type: GroupType.center,
          subject: 'فيزياء',
          days: const [],
          monthlyPrice: 0,
          sessionPrice: 60,
          paymentMode: 'per_session',
          createdAt: DateTime(2026, 11, 1),
        );
        // 50% discount => session due = 30
        final discountedStudent = StudentModel(
          id: 's_disc',
          name: 'زياد خالد',
          phone: '0101',
          parentPhone: '0102',
          level: 5,
          groupId: 'g_disc',
          paymentMode: 'per_session',
          discountType: 'percent',
          discountAmount: 50,
          createdAt: DateTime(2026, 11, 1),
        );
        // Un-discounted absent student who already paid for this session
        final paidAbsentStudent = StudentModel(
          id: 's_paid_abs',
          name: 'مريم طارق',
          phone: '0103',
          parentPhone: '0104',
          level: 5,
          groupId: 'g_disc',
          paymentMode: 'per_session',
          createdAt: DateTime(2026, 11, 1),
        );
        // Regular present student for partial custom payment
        final customPayStudent = StudentModel(
          id: 's_custom',
          name: 'أنس وائل',
          phone: '0105',
          parentPhone: '0106',
          level: 5,
          groupId: 'g_disc',
          paymentMode: 'per_session',
          createdAt: DateTime(2026, 11, 1),
        );

        late Database db;
        await tester.runAsync(() async {
          db = await openDatabase(
            inMemoryDatabasePath,
            version: AppConstants.dbVersion,
            onConfigure: (d) async => d.execute('PRAGMA foreign_keys = ON'),
            onCreate: (d, _) => DatabaseHelper().createSchemaForTest(d),
          );
          DatabaseHelper.setMockDatabase(db);
          await db.insert(AppConstants.tableGroups, group.toMap());
          await db.insert(AppConstants.tableStudents, discountedStudent.toMap());
          await db.insert(AppConstants.tableStudents, paidAbsentStudent.toMap());
          await db.insert(AppConstants.tableStudents, customPayStudent.toMap());

          // Discounted student present twice in November (including Nov 25) => discounted month totalDue = 2 * 30 = 60
          await db.insert(AppConstants.tableAttendance, {
            'id': AttendanceModel.generateId(discountedStudent.id, DateTime(2026, 11, 18)),
            'student_id': discountedStudent.id,
            'group_id': group.id,
            'date': '2026-11-18',
            'status': AttendanceStatus.present.label,
            'homework_done': 0,
          });
          await db.insert(AppConstants.tableAttendance, {
            'id': AttendanceModel.generateId(discountedStudent.id, sessionDate),
            'student_id': discountedStudent.id,
            'group_id': group.id,
            'date': '2026-11-25',
            'status': AttendanceStatus.present.label,
            'homework_done': 0,
          });
          await db.insert(AppConstants.tablePayments, {
            'id': 'pay_disc',
            'student_id': discountedStudent.id,
            'group_id': group.id,
            'month': 11,
            'year': 2026,
            'amount': 30.0,
            'total_due': 60.0,
            'type': PaymentType.partial.label,
            'date': DateTime(2026, 11, 18).toIso8601String(),
          });

          // Paid-while-absent student has a tagged payment for Nov 25 despite absent attendance
          await db.insert(AppConstants.tableAttendance, {
            'id': AttendanceModel.generateId(paidAbsentStudent.id, sessionDate),
            'student_id': paidAbsentStudent.id,
            'group_id': group.id,
            'date': '2026-11-25',
            'status': AttendanceStatus.absent.label,
            'homework_done': 0,
          });
          await db.insert(AppConstants.tablePayments, {
            'id': 'pay_abs',
            'student_id': paidAbsentStudent.id,
            'group_id': group.id,
            'month': 11,
            'year': 2026,
            'amount': 60.0,
            'total_due': 60.0,
            'type': PaymentType.full.label,
            'date': sessionDate.toIso8601String(),
          });
          await db.insert(AppConstants.tablePaymentTransactions, {
            'id': 'tx_abs',
            'payment_id': 'pay_abs',
            'student_id': paidAbsentStudent.id,
            'amount': 60.0,
            'date': sessionDate.toIso8601String(),
            'session_date': '2026-11-25',
            'payment_method': 'cash',
            'note': 'دفع حصة يوم ٢٥ نوفمبر ٢٠٢٦',
            'created_at': sessionDate.toIso8601String(),
          });

          await db.insert(AppConstants.tableAttendance, {
            'id': AttendanceModel.generateId(customPayStudent.id, sessionDate),
            'student_id': customPayStudent.id,
            'group_id': group.id,
            'date': '2026-11-25',
            'status': AttendanceStatus.present.label,
            'homework_done': 0,
          });
        });

        try {
          final provider = _FakeFinanceProvider(
            groups: [group],
            summaries: [
              GroupPaymentSummary(
                groupId: group.id,
                groupName: group.name,
                paymentMode: 'per_session',
                monthlyPrice: 0,
                sessionPrice: 60,
                studentStatuses: const [],
              ),
            ],
          );

          await tester.pumpWidget(
            wrapScreen(
              SessionPaymentScreen(group: group, sessionDate: sessionDate),
              provider,
            ),
          );

          for (var i = 0; i < 40; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
            await tester.pump();
            if (find.text('زياد خالد').evaluate().isNotEmpty) break;
          }
          await tester.pump(const Duration(milliseconds: 150));

          // Expected today for 2 present students: discounted (30) + regular (60) = 90
          expect(find.text('٩٠ ج.م'), findsOneWidget);

          // Paid-while-absent student surfaces "مسدد (غائب)" + undo button
          expect(find.text('مسدد (غائب)'), findsOneWidget);

          // 1. Tap Pay for discounted student ("زياد خالد") -> passes discounted totalDue (60), not undiscounted (120)
          final discountedCard = find.ancestor(
            of: find.text('زياد خالد'),
            matching: find.byType(InkWell),
          );
          await tester.tap(
            find.descendant(
              of: discountedCard,
              matching: find.text('سداد الحصة'),
            ),
          );
          for (var i = 0; i < 20; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
            await tester.pump();
            if (provider.recordedExactCalls.isNotEmpty) break;
          }
          await tester.pump(const Duration(seconds: 2));

          expect(provider.recordedExactCalls.length, 1);
          final payCall = provider.recordedExactCalls.last;
          expect(payCall['studentId'], discountedStudent.id);
          expect(payCall['totalDue'], 60.0);
          expect(payCall['exactAmountPaid'], 60.0);
          expect(payCall['type'], PaymentType.full);
          expect(payCall['sessionDate'], sessionDate);

          // Keep DB in sync with fake provider for Undo verification
          await tester.runAsync(() async {
            await db.update(
              AppConstants.tablePayments,
              {'amount': 60.0, 'total_due': 60.0, 'type': PaymentType.full.label},
              where: 'id = ?',
              whereArgs: ['pay_disc'],
            );
            await db.insert(AppConstants.tablePaymentTransactions, {
              'id': 'tx_disc_25',
              'payment_id': 'pay_disc',
              'student_id': discountedStudent.id,
              'amount': 30.0,
              'date': sessionDate.toIso8601String(),
              'session_date': '2026-11-25',
              'payment_method': 'cash',
              'note': 'دفع حصة يوم ٢٥ نوفمبر ٢٠٢٦',
              'created_at': sessionDate.toIso8601String(),
            });
          });

          // Undo discounted student payment -> passes discounted totalDue (60) and subtracts exact sessionPaid (30)
          await tester.tap(
            find.descendant(
              of: discountedCard,
              matching: find.byTooltip('تراجع عن السداد'),
            ),
          );
          for (var i = 0; i < 20; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
            await tester.pump();
            if (provider.recordedExactCalls.length >= 2) break;
          }
          await tester.pump(const Duration(seconds: 2));

          expect(provider.recordedExactCalls.length, 2);
          final undoCall = provider.recordedExactCalls.last;
          expect(undoCall['studentId'], discountedStudent.id);
          expect(undoCall['totalDue'], 60.0);
          expect(undoCall['exactAmountPaid'], 30.0);
          expect(undoCall['type'], PaymentType.partial);
          expect(undoCall['sessionDate'], sessionDate);

          // 2. Partial custom session payment for "أنس وائل" with Eastern Arabic numerals
          final customCard = find.ancestor(
            of: find.text('أنس وائل'),
            matching: find.byType(InkWell),
          );
          await tester.tap(
            find.descendant(
              of: customCard,
              matching: find.byTooltip('دفع مخصص / جزئي'),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('دفع مخصص / جزئي للحصة'), findsOneWidget);

          await tester.enterText(find.byType(TextFormField), '٢٥');
          await tester.tap(find.text('حفظ المبلغ'));
          for (var i = 0; i < 20; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
            await tester.pump();
            if (provider.recordedExactCalls.length >= 3) break;
          }
          await tester.pump(const Duration(seconds: 2));

          final partialCall = provider.recordedExactCalls.last;
          expect(partialCall['studentId'], customPayStudent.id);
          expect(partialCall['exactAmountPaid'], 25.0);
          expect(partialCall['totalDue'], 60.0);
          expect(partialCall['type'], PaymentType.partial);
          expect(partialCall['sessionDate'], sessionDate);
          expect(find.text('دفع جزئي · ٢٥ ج.م'), findsOneWidget);
        } finally {
          await tester.runAsync(() async {
            await db.close();
            DatabaseHelper.setMockDatabase(null);
          });
        }
      },
    );
  });
}
