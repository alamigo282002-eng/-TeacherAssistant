import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/core/utils/arabic_numbers.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:helper/features/finance/finance_screen.dart';

class _FakeFinanceProvider extends ChangeNotifier implements FinanceProvider {
  int _month = 11;
  int _year = 2026;
  @override
  double totalExpected;
  @override
  double totalCollected;
  @override
  double totalExpenses;
  @override
  final List<GroupPaymentSummary> summaries;
  final List<Map<String, Object?>> recordedCalls = [];

  _FakeFinanceProvider({
    required this.totalExpected,
    required this.totalCollected,
    required this.totalExpenses,
    this.summaries = const [],
  });

  void updateValues({
    required double expected,
    required double collected,
    required double expenses,
  }) {
    totalExpected = expected;
    totalCollected = collected;
    totalExpenses = expenses;
    notifyListeners();
  }

  @override
  int get month => _month;

  @override
  int get year => _year;

  @override
  double get totalRemaining =>
      (totalExpected - totalCollected) < 0 ? 0 : (totalExpected - totalCollected);

  @override
  double get netProfit => totalCollected - totalExpenses;

  @override
  double get overallRate =>
      totalExpected > 0 ? (totalCollected / totalExpected).clamp(0.0, 1.0) : 0.0;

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
    recordedCalls.add({
      'studentId': studentId,
      'groupId': groupId,
      'type': type,
      'totalDue': totalDue,
      'exactAmountPaid': exactAmountPaid,
      'paymentMethod': paymentMethod,
    });
    return PaymentSaveResult.recorded;
  }

  @override
  Future<void> loadForMonth(int month, int year) async {
    _month = month;
    _year = year;
    notifyListeners();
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
  });

  group('ArabicNumbers Thousand Separators', () {
    test('formats large currency amounts with commas and keeps small values clean', () {
      expect(ArabicNumbers.formatCurrency(0), '٠ ج.م');
      expect(ArabicNumbers.formatCurrency(50), '٥٠ ج.م');
      expect(ArabicNumbers.formatCurrency(150), '١٥٠ ج.م');
      expect(ArabicNumbers.formatCurrency(500000), '٥٠٠,٠٠٠ ج.م');
      expect(ArabicNumbers.formatCurrency(499950), '٤٩٩,٩٥٠ ج.م');
      expect(ArabicNumbers.formatCurrency(-499950), '-٤٩٩,٩٥٠ ج.م');
      expect(ArabicNumbers.formatGroupedNumber(12500), '١٢,٥٠٠');
    });
  });

  group('FinanceScreen Task 1 UI & Deficit Polish', () {
    Widget buildHarness(_FakeFinanceProvider provider, {ThemeData? theme}) {
      return ChangeNotifierProvider<FinanceProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: theme ?? AppTheme.lightTheme(),
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
          home: const FinanceScreen(),
        ),
      );
    }

    testWidgets('shows true negative deficit hero without misleading zero, removes emojis, and applies thousand separators',
        (tester) async {
      final provider = _FakeFinanceProvider(
        totalExpected: 50,
        totalCollected: 50,
        totalExpenses: 500000,
      );

      await tester.pumpWidget(buildHarness(provider));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Deficit hero shows true net (- ٤٩٩,٩٥٠) instead of '٠'
      expect(find.text('- ٤٩٩,٩٥٠'), findsOneWidget);
      expect(find.text('عجز مالي'), findsOneWidget);
      expect(find.byIcon(Icons.trending_down_rounded), findsOneWidget);

      // Emojis & duplicate deficit pill removed
      expect(find.textContaining('📈'), findsNothing);
      expect(find.textContaining('📉'), findsNothing);
      expect(find.textContaining('عجز:'), findsNothing);

      // 4-column breakdown with formatted currency + thousand separators
      expect(find.text('المتوقع'), findsOneWidget);
      expect(find.text('المقبوضات'), findsOneWidget);
      expect(find.text('المصروفات'), findsOneWidget);
      expect(find.text('المتبقي'), findsOneWidget);
      expect(find.text('٥٠٠,٠٠٠ ج.م'), findsOneWidget);
      expect(find.text('٥٠ ج.م'), findsNWidgets(2));
      expect(find.text('٠ ج.م'), findsOneWidget);

      // Hub section cards refined copy
      expect(find.text('١٠٠٪ معدل السداد'), findsOneWidget);
      expect(find.text('٥٠٠,٠٠٠ ج.م مصروفات'), findsOneWidget);
      expect(find.textContaining('منصرف'), findsNothing);

      // FAB icon & label
      expect(find.text('سداد سريع'), findsOneWidget);
      expect(find.byIcon(Icons.payments_rounded), findsNWidgets(2)); // hub card + FAB
    });

    testWidgets('surplus state & metric detail dialog use warm card surface, thousand separators & visible subtext tint',
        (tester) async {
      final provider = _FakeFinanceProvider(
        totalExpected: 500000,
        totalCollected: 500000,
        totalExpenses: 100000,
      );

      await tester.pumpWidget(buildHarness(provider));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('٤٠٠,٠٠٠'), findsOneWidget);
      expect(find.text('فائض مالي'), findsOneWidget);
      expect(find.byIcon(Icons.trending_up_rounded), findsOneWidget);

      // Tap 'المقبوضات' metric to open breakdown dialog
      await tester.tap(find.text('المقبوضات'));
      await tester.pumpAndSettle();

      expect(find.text('إجمالي المقبوضات'), findsOneWidget);
      expect(find.text('نسبة التحصيل: ١٠٠٪ من المتوقع'), findsOneWidget);

      // Dialog uses theme cardColor (#FAF6EA) instead of Colors.white
      final dialogContainers = tester.widgetList<Container>(find.byType(Container));
      expect(
        dialogContainers.any((c) {
          final dec = c.decoration as BoxDecoration?;
          return dec?.color == AppColors.lightCard &&
              dec?.borderRadius == BorderRadius.circular(24);
        }),
        isTrue,
      );

      // Subtext pill has subtle visible onSurface.withValues(alpha: 0.05) tint
      expect(
        dialogContainers.any((c) {
          final dec = c.decoration as BoxDecoration?;
          return dec?.borderRadius == BorderRadius.circular(12) &&
              dec?.color == AppColors.lightInk.withValues(alpha: 0.05);
        }),
        isTrue,
      );

      await tester.tap(find.text('إغلاق'));
      await tester.pumpAndSettle();
    });

    testWidgets('_QuickPaySearchSheet clarifies per_session labels and supports paymentMethod selection in light & dark themes',
        (tester) async {
      final now = DateTime(2026, 11, 25);
      final student = StudentModel(
        id: 's_q_1',
        name: 'عمر خالد',
        phone: '01001122334',
        parentPhone: '01001122335',
        level: 5,
        groupId: 'g_q_1',
        paymentMode: 'per_session',
        createdAt: now,
      );
      final provider = _FakeFinanceProvider(
        totalExpected: 120,
        totalCollected: 60,
        totalExpenses: 0,
        summaries: [
          GroupPaymentSummary(
            groupId: 'g_q_1',
            groupName: 'مجموعة الفيزياء',
            paymentMode: 'per_session',
            monthlyPrice: 0,
            sessionPrice: 60,
            studentStatuses: [
              StudentPaymentStatus(
                student: student,
                paymentType: PaymentType.partial,
                amountPaid: 60,
                attendedSessionsCount: 2,
                customDue: 120,
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(buildHarness(provider, theme: AppTheme.darkTheme()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('سداد سريع'));
      await tester.pumpAndSettle();

      expect(find.textContaining('متبقي الشهر: ٦٠ ج.م'), findsOneWidget);
      expect(find.text('سداد الشهر (٦٠ ج.م)'), findsOneWidget);

      await tester.tap(find.text('عمر خالد'));
      await tester.pumpAndSettle();

      expect(find.text('سداد الشهر: عمر خالد'), findsOneWidget);
      expect(find.text('نقداً'), findsOneWidget);
      expect(find.text('فودافون كاش'), findsOneWidget);
      expect(find.text('إنستاباي'), findsOneWidget);
      expect(find.text('تحويل بنكي'), findsOneWidget);

      await tester.tap(find.text('تحويل بنكي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد السداد'));
      await tester.pumpAndSettle();

      expect(provider.recordedCalls.length, 1);
      expect(provider.recordedCalls.single['paymentMethod'], 'bank_transfer');
      expect(provider.recordedCalls.single['exactAmountPaid'], 60.0);
      expect(tester.takeException(), isNull);
    });
  });
}
