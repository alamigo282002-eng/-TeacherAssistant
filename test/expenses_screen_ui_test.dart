import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/data/models/expense_model.dart';
import 'package:helper/features/finance/expenses_screen.dart';
import 'package:helper/features/finance/finance_provider.dart';

class _FakeFinanceProvider extends ChangeNotifier implements FinanceProvider {
  int _month = 11;
  int _year = 2026;
  @override
  double totalCollected;
  @override
  final List<ExpenseModel> expenses;

  _FakeFinanceProvider({
    required this.totalCollected,
    required this.expenses,
  });

  @override
  int get month => _month;

  @override
  int get year => _year;

  @override
  double get totalExpenses => expenses.fold(0.0, (sum, e) => sum + e.amount);

  @override
  Future<void> addExpense(ExpenseModel expense) async {
    expenses.add(expense);
    notifyListeners();
  }

  @override
  Future<void> updateExpense(ExpenseModel expense) async {
    final idx = expenses.indexWhere((e) => e.id == expense.id);
    if (idx != -1) {
      expenses[idx] = expense;
      notifyListeners();
    }
  }

  @override
  Future<void> deleteExpense(String id) async {
    expenses.removeWhere((e) => e.id == id);
    notifyListeners();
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

  Widget buildHarness(_FakeFinanceProvider provider, {ThemeData? theme}) {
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
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: ExpensesScreen(),
        ),
      ),
    );
  }

  group('ExpensesScreen Task 3 Refactor', () {
    testWidgets(
      'removes AppBar +, formats 500,000 and Eastern dates, removes infinity icon & neon chips',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final expenseDate = DateTime(2026, 11, 25);
        final provider = _FakeFinanceProvider(
          totalCollected: 50,
          expenses: [
            ExpenseModel(
              id: 'e1',
              title: 'إيجار القاعة الرئيسية',
              amount: 500000,
              category: ExpenseCategory.general,
              date: expenseDate,
              createdAt: expenseDate,
            ),
          ],
        );

        await tester.pumpWidget(buildHarness(provider));
        await tester.pumpAndSettle();

        // 1. Only a single Add action (FAB), none inside AppBar
        final appBarFinder = find.byType(AppBar);
        expect(appBarFinder, findsOneWidget);
        expect(
          find.descendant(of: appBarFinder, matching: find.byIcon(Icons.add_rounded)),
          findsNothing,
        );
        expect(find.widgetWithText(FloatingActionButton, 'تسجيل مصروف'), findsOneWidget);

        // 2. Total expenses & card amount use grouped Eastern Arabic currency
        expect(find.text('٥٠٠,٠٠٠ ج.م'), findsNWidgets(2));
        expect(find.text('حركة صرف واحدة'), findsOneWidget);

        // 3. Eastern Arabic date format with zero Western digits
        expect(find.text('· الأربعاء، ٢٥ نوفمبر ٢٠٢٦'), findsOneWidget);
        expect(find.textContaining('25'), findsNothing);
        expect(find.textContaining('2026'), findsNothing);

        // 4. "الكل" filter chip has no infinity icon
        expect(find.byIcon(Icons.all_inclusive_rounded), findsNothing);
        final allChipText = find.text('الكل (١)');
        expect(allChipText, findsOneWidget);
        final allChipContainer = find.ancestor(
          of: allChipText,
          matching: find.byType(AnimatedContainer),
        );
        expect(
          find.descendant(of: allChipContainer, matching: find.byType(Icon)),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'empty state renders clean zero currency and no emojis or dollar icons',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final provider = _FakeFinanceProvider(
          totalCollected: 50,
          expenses: [],
        );

        await tester.pumpWidget(buildHarness(provider));
        await tester.pumpAndSettle();

        expect(find.text('٠ ج.م'), findsOneWidget);
        expect(find.text('٠ حركة صرف'), findsOneWidget);
        expect(find.text('لا توجد مصروفات مسجلة'), findsOneWidget);
        expect(find.byIcon(Icons.attach_money_rounded), findsNothing);
      },
    );

    testWidgets(
      'Add Expense sheet & Insufficient Balance dialog remove emojis/dollar icons and stack full-width actions',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final provider = _FakeFinanceProvider(
          totalCollected: 50,
          expenses: [],
        );

        await tester.pumpWidget(buildHarness(provider));
        await tester.pumpAndSettle();

        // Open Add Expense bottom sheet via FAB (tap outer AppScaleButton GestureDetector)
        await tester.tap(
          find.ancestor(
            of: find.byType(FloatingActionButton),
            matching: find.byType(GestureDetector),
          ).first,
        );
        await tester.pumpAndSettle();

        // Check dollar icon replaced by Icons.payments_outlined and hintText '٠'
        expect(find.byIcon(Icons.attach_money_rounded), findsNothing);
        expect(find.byIcon(Icons.payments_outlined), findsOneWidget);
        expect(find.text('٠'), findsWidgets);

        // Check emoji-free presets & button
        expect(find.text('النهاردة'), findsOneWidget);
        expect(find.text('أمس'), findsOneWidget);
        expect(find.text('يوم آخر'), findsOneWidget);
        expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget);
        expect(find.text('حفظ المصروف'), findsOneWidget);
        expect(find.textContaining('📅'), findsNothing);
        expect(find.textContaining('⏳'), findsNothing);
        expect(find.textContaining('🗓️'), findsNothing);
        expect(find.textContaining('💾'), findsNothing);

        // Check selected "عام" chip uses calm primary tint (not neon 0xFF10B981)
        final primaryCol = AppTheme.lightTheme().colorScheme.primary;
        final generalChipBox = tester.widget<AnimatedContainer>(
          find.ancestor(
            of: find.text('عام'),
            matching: find.byType(AnimatedContainer),
          ).last,
        );
        final generalDec = generalChipBox.decoration as BoxDecoration;
        expect(generalDec.color, primaryCol.withValues(alpha: 0.12));

        // Open Add Category dialog and verify balanced full-width RTL buttons
        await tester.tap(find.text('إضافة تصنيف').last);
        await tester.pumpAndSettle();
        expect(find.text('إضافة تصنيف جديد'), findsOneWidget);
        final addCatBtn = find.widgetWithText(ElevatedButton, 'إضافة التصنيف');
        final cancelCatBtn = find.widgetWithText(OutlinedButton, 'إلغاء');
        expect(addCatBtn, findsOneWidget);
        expect(cancelCatBtn, findsOneWidget);
        expect(
          tester.getSize(addCatBtn).width,
          closeTo(tester.getSize(cancelCatBtn).width, 2.0),
        );
        await tester.tap(cancelCatBtn);
        await tester.pumpAndSettle();

        // Enter title & insufficient amount (500000 > 50 available)
        await tester.enterText(
          find.widgetWithText(TextField, 'بند المصروف'),
          'أجهزة عرض',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'المبلغ (ج.م)'),
          '500000',
        );
        await tester.tap(find.text('حفظ المصروف'));
        await tester.pumpAndSettle();

        // Verify Insufficient Balance dialog formatting & stacked full-width buttons
        expect(find.text('الرصيد المتوفر غير كافٍ'), findsOneWidget);
        expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
        expect(find.textContaining('٥٠٠,٠٠٠ ج.م'), findsOneWidget);
        expect(find.textContaining('٥٠ ج.م'), findsOneWidget);

        final proceedBtn = find.widgetWithText(ElevatedButton, 'متابعة الصرف بالدين');
        final editAmountBtn = find.widgetWithText(TextButton, 'تعديل المبلغ');
        expect(proceedBtn, findsOneWidget);
        expect(editAmountBtn, findsOneWidget);

        final proceedRect = tester.getRect(proceedBtn);
        final editRect = tester.getRect(editAmountBtn);
        expect(proceedRect.width, greaterThan(200));
        expect(editRect.width, closeTo(proceedRect.width, 1.0));
        expect(editRect.top, greaterThan(proceedRect.bottom - 0.1));

        // Confirm proceed with deficit and verify calm emoji-free SnackBar
        await tester.tap(proceedBtn);
        await tester.pumpAndSettle();

        expect(find.text('تم تسجيل المصروف بنجاح'), findsOneWidget);
        expect(find.textContaining('✅'), findsNothing);
        expect(provider.expenses.length, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
