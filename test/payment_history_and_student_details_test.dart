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
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:helper/features/finance/payment_history_screen.dart';
import 'package:helper/features/finance/student_financial_details_screen.dart';
import 'package:helper/features/finance/widgets/payment_method_selector.dart';

class _FakeFinanceProvider extends ChangeNotifier implements FinanceProvider {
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
    return PaymentSaveResult.recorded;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Database> _openInMemoryFinanceDb() async {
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
  return db;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Widget wrapWithApp(Widget child, {FinanceProvider? provider}) {
    final core = MaterialApp(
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
    );
    if (provider == null) return core;
    return ChangeNotifierProvider<FinanceProvider>.value(
      value: provider,
      child: core,
    );
  }

  group('PaymentHistoryScreen Task 4 Refactor', () {
    testWidgets(
      'formats Arabic 12h timestamps, removes tiny people icon, aligns chevron beside amount, and tones summary',
      (tester) async {
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        late Database db;
        final createdAt = DateTime(2026, 11, 25);
        final group = GroupModel(
          id: 'g1',
          name: 'مجموعة التفوق',
          type: GroupType.center,
          days: const [GroupDay(day: 'الأربعاء', time: '17:00')],
          paymentMode: 'monthly',
          monthlyPrice: 200,
          createdAt: createdAt,
        );
        final student = StudentModel(
          id: 's1',
          name: 'زياد أحمد',
          phone: '01000000020',
          parentPhone: '01000000021',
          level: 5,
          groupId: 'g1',
          createdAt: createdAt,
        );

        await tester.runAsync(() async {
          db = await _openInMemoryFinanceDb();
          await db.insert(AppConstants.tableGroups, group.toMap());
          await db.insert(AppConstants.tableStudents, student.toMap());
          await db.insert(AppConstants.tablePayments, {
            'id': 'p1',
            'student_id': student.id,
            'group_id': group.id,
            'month': 11,
            'year': 2026,
            'amount': 602.0,
            'total_due': 602.0,
            'type': PaymentType.full.label,
            'date': createdAt.toIso8601String(),
          });
          final txDates = [
            (id: 'tx1', dt: DateTime(2026, 11, 25, 8, 19), amt: 202.0, note: 'دفعة 25 نوفمبر 2026'),
            (id: 'tx2', dt: DateTime(2026, 11, 23, 23, 28), amt: 150.0, note: 'حصة 23 نوفمبر 2026'),
            (id: 'tx3', dt: DateTime(2026, 11, 20, 14, 5), amt: 150.0, note: ''),
            (id: 'tx4', dt: DateTime(2026, 11, 18, 9, 30), amt: 100.0, note: ''),
          ];
          for (final item in txDates) {
            await db.insert(AppConstants.tablePaymentTransactions, {
              'id': item.id,
              'payment_id': 'p1',
              'student_id': student.id,
              'amount': item.amt,
              'date': item.dt.toIso8601String(),
              'payment_method': 'cash',
              'note': item.note,
              'created_at': item.dt.toIso8601String(),
            });
          }
        });

        try {
          await tester.pumpWidget(wrapWithApp(const PaymentHistoryScreen()));
          for (var i = 0; i < 40; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
            await tester.pump();
            if (find.text('زياد أحمد').evaluate().isNotEmpty) break;
          }
          await tester.pump(const Duration(milliseconds: 100));

          // 1. Arabic 12h dates & Eastern numerals
          expect(find.text('٢٥ نوفمبر ٢٠٢٦ · ٨:١٩ ص'), findsOneWidget);
          expect(find.text('٢٣ نوفمبر ٢٠٢٦ · ١١:٢٨ م'), findsOneWidget);
          expect(find.text('ملاحظة: حصة ٢٣ نوفمبر ٢٠٢٦'), findsOneWidget);
          expect(find.textContaining('2026/'), findsNothing);
          expect(find.textContaining('08:19'), findsNothing);
          expect(find.textContaining('23:28'), findsNothing);

          // 2. Calm summary strip with grouped numbers & RTL sign fix
          expect(find.text('المحصل: ٦٠٢ ج.م'), findsOneWidget);
          expect(find.text('٤ عمليات · متوسط: ١٥٠ ج.م'), findsOneWidget);
          expect(find.textContaining('+٦٠٢'), findsNothing);

          // 3. No tiny people icon in group chip
          expect(find.byIcon(Icons.groups_rounded), findsNothing);
          expect(find.text('المجموعة: الكل'), findsOneWidget);

          // 4. Amount & 18px chevron_left_rounded side-by-side in a Row
          final chevron = find.byIcon(Icons.chevron_left_rounded);
          expect(chevron, findsNWidgets(4));
          final chevronIcon = tester.widget<Icon>(chevron.first);
          expect(chevronIcon.size, 18);
          expect(find.byIcon(Icons.arrow_forward_ios_rounded), findsNothing);
          final amountFinder = find.text('٢٠٢ ج.م');
          expect(amountFinder, findsOneWidget);
          final amountRect = tester.getRect(amountFinder);
          final chevronRect = tester.getRect(chevron.first);
          expect((amountRect.center.dy - chevronRect.center.dy).abs(), lessThan(8.0));
          expect(tester.takeException(), isNull);
        } finally {
          await tester.runAsync(() async {
            await db.close();
            DatabaseHelper.setMockDatabase(null);
          });
        }
      },
    );
  });

  group('StudentFinancialDetailsScreen Task 4 Refactor', () {
    testWidgets(
      'removes neon mint summary card, fixes segmented tabs, formats transactions, and polishes payment dialog',
      (tester) async {
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        late Database db;
        final now = DateTime.now();
        final createdAt = DateTime(now.year, now.month, 1, 8, 19);
        final group = GroupModel(
          id: 'g2',
          name: 'مجموعة الكيمياء',
          type: GroupType.center,
          days: const [GroupDay(day: 'الأربعاء', time: '17:00')],
          paymentMode: 'monthly',
          monthlyPrice: 500000,
          createdAt: createdAt,
        );
        final student = StudentModel(
          id: 's2',
          name: 'كريم محمد',
          phone: '01000000030',
          parentPhone: '01000000031',
          level: 5,
          groupId: 'g2',
          createdAt: createdAt,
        );

        await tester.runAsync(() async {
          db = await _openInMemoryFinanceDb();
          await db.insert(AppConstants.tableGroups, group.toMap());
          await db.insert(AppConstants.tableStudents, student.toMap());
          await db.insert(AppConstants.tablePayments, {
            'id': 'p2',
            'student_id': student.id,
            'group_id': group.id,
            'month': now.month,
            'year': now.year,
            'amount': 500000.0,
            'total_due': 500000.0,
            'type': PaymentType.full.label,
            'date': createdAt.toIso8601String(),
          });
          await db.insert(AppConstants.tablePaymentTransactions, {
            'id': 'tx_s2',
            'payment_id': 'p2',
            'student_id': student.id,
            'amount': 500000.0,
            'date': createdAt.toIso8601String(),
            'payment_method': 'cash',
            'note': 'سداد كامل',
            'created_at': createdAt.toIso8601String(),
          });
        });

        try {
          await tester.pumpWidget(
            wrapWithApp(
              StudentFinancialDetailsScreen(student: student, initialGroupId: group.id),
              provider: _FakeFinanceProvider(),
            ),
          );
          for (var i = 0; i < 40; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
            await tester.pump();
            if (find.text('مسدد بالكامل').evaluate().isNotEmpty) break;
          }
          await tester.pump(const Duration(milliseconds: 100));

          // 1. Calm cardBorder on summary card & thousand separators
          final lightTheme = AppTheme.lightTheme();
          final expectedBorder = lightTheme.extension<CustomThemeColors>()!.cardBorder;
          final settledBadge = find.text('مسدد بالكامل');
          expect(settledBadge, findsOneWidget);
          expect(find.text('٥٠٠,٠٠٠ ج.م'), findsWidgets);
          expect(find.text('٠ ج.م'), findsOneWidget);
          expect(find.text('مدفوع بالكامل'), findsOneWidget);
          expect(find.text('المدفوع: ٥٠٠,٠٠٠ ج.م / ٥٠٠,٠٠٠ ج.م'), findsOneWidget);

          final summaryCard = tester.widget<Container>(
            find.ancestor(of: settledBadge, matching: find.byType(Container)).at(1),
          );
          final summaryDec = summaryCard.decoration as BoxDecoration;
          expect(summaryDec.border, Border.all(color: expectedBorder));

          // 2. Warm segmented TabBar with transparent divider
          final tabBar = tester.widget<TabBar>(find.byType(TabBar));
          expect(tabBar.dividerColor, Colors.transparent);

          // 3. Switch to Transactions tab and verify 12h timestamp & non-neon checkmark circle
          await tester.tap(find.text('سجل المعاملات (١)'));
          await tester.pumpAndSettle();

          final expectedTxDate =
              '${ArabicNumbers.convert(createdAt.day)} ${AppDateUtils.arabicMonthName(createdAt.month)} ${ArabicNumbers.convert(createdAt.year)} · ${ArabicNumbers.formatTime(createdAt)}';
          expect(find.text(expectedTxDate), findsOneWidget);
          expect(find.textContaining('الساعة 08:19'), findsNothing);
          final checkCircle = tester.widget<CircleAvatar>(
            find.ancestor(
              of: find.byIcon(Icons.check_circle_outline_rounded),
              matching: find.byType(CircleAvatar),
            ).first,
          );
          expect(checkCircle.backgroundColor, isNot(const Color(0xFFDCFCE7)));

          // 4. Open Add Payment dialog and verify warm month box, payments icon, Arabic date, & balanced buttons
          await tester.tap(find.text('تسجيل دفعة'));
          await tester.pumpAndSettle();

          expect(find.text('تسجيل دفعة للطالب'), findsOneWidget);
          expect(find.byIcon(Icons.monetization_on_outlined), findsNothing);
          expect(
            find.descendant(
              of: find.byType(TextField),
              matching: find.byIcon(Icons.payments_outlined),
            ),
            findsOneWidget,
          );
          expect(find.byType(PaymentMethodSelector), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(PaymentMethodSelector),
              matching: find.text('نقداً'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byType(PaymentMethodSelector),
              matching: find.text('فودافون كاش'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byType(PaymentMethodSelector),
              matching: find.text('إنستاباي'),
            ),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byType(PaymentMethodSelector),
              matching: find.text('تحويل بنكي'),
            ),
            findsOneWidget,
          );
          expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
          expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);

          final today = DateTime.now();
          final expectedDateText =
              'تاريخ الدفع: ${ArabicNumbers.convert(today.day)} ${AppDateUtils.arabicMonthName(today.month)} ${ArabicNumbers.convert(today.year)}';
          expect(find.text(expectedDateText), findsOneWidget);

          final saveBtn = find.widgetWithText(ElevatedButton, 'حفظ وتأكيد الدفعة');
          final cancelBtn = find.widgetWithText(OutlinedButton, 'إلغاء');
          expect(saveBtn, findsOneWidget);
          expect(cancelBtn, findsOneWidget);
          expect(tester.getRect(saveBtn).center.dy, closeTo(tester.getRect(cancelBtn).center.dy, 2.0));

          await tester.tap(cancelBtn);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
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
