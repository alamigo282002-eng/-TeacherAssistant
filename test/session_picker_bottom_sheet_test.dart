import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/features/attendance/widgets/session_picker_bottom_sheet.dart';
import 'package:helper/features/settings/settings_provider.dart';

void main() {
  GroupModel buildGroup() {
    return GroupModel(
      id: 'g_test_1',
      name: 'مجموعة الأبطال',
      type: GroupType.center,
      days: const [
        GroupDay(day: 'الأحد', time: '17:00'),
        GroupDay(day: 'الثلاثاء', time: '17:00'),
      ],
      createdAt: DateTime.now(),
    );
  }

  testWidgets('SessionPickerBottomSheet renders grouped actions, Eastern Arabic subtitle & absent count', (tester) async {
    final group = buildGroup();
    final selectedDate = DateTime(2026, 9, 22);
    var openedAbsentees = false;
    var exportedPdf = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () {
                      SessionPickerBottomSheet.show(
                        context,
                        group: group,
                        selectedDate: selectedDate,
                        absentCount: 2,
                        onDateSelected: (_) {},
                        onMarkAllPresent: () {},
                        onMarkAllHomework: () {},
                        onExportPdf: () => exportedPdf = true,
                        onOpenAbsenteesSheet: () => openedAbsentees = true,
                      );
                    },
                    child: const Text('Open Sheet'),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('تحديد الحصة وإعداداتها'), findsOneWidget);
    expect(find.textContaining('مجموعة الأبطال'), findsOneWidget);
    expect(find.textContaining('٢٢ سبتمبر ٢٠٢٦'), findsOneWidget);
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.text('أدوات وإعدادات الحصة'), findsOneWidget);
    expect(find.text('واتساب الغائبين'), findsOneWidget);
    expect(find.text('٢ غائب'), findsOneWidget);
    expect(find.text('تصدير تقرير الحصة (PDF)'), findsOneWidget);
    expect(find.text('إلغاء الحصة'), findsOneWidget);

    // Old quick-action pills were removed in Task 3.
    expect(find.text('الكل حاضر'), findsNothing);
    expect(find.text('الواجب للكل'), findsNothing);

    await tester.tap(find.text('واتساب الغائبين'));
    await tester.pumpAndSettle();
    expect(openedAbsentees, isTrue);

    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تصدير تقرير الحصة (PDF)'));
    await tester.pumpAndSettle();
    expect(exportedPdf, isTrue);
  });

  testWidgets('SessionPickerBottomSheet disables WhatsApp absentees row when absentCount is 0', (tester) async {
    final group = buildGroup();
    final selectedDate = DateTime(2026, 9, 22);
    var openedAbsentees = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () {
                      SessionPickerBottomSheet.show(
                        context,
                        group: group,
                        selectedDate: selectedDate,
                        absentCount: 0,
                        onDateSelected: (_) {},
                        onMarkAllPresent: () {},
                        onMarkAllHomework: () {},
                        onExportPdf: () {},
                        onOpenAbsenteesSheet: () => openedAbsentees = true,
                      );
                    },
                    child: const Text('Open Sheet'),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('واتساب الغائبين'), findsOneWidget);
    expect(find.text('لا يوجد غائبون'), findsOneWidget);

    await tester.tap(find.text('واتساب الغائبين'));
    await tester.pumpAndSettle();
    expect(openedAbsentees, isFalse);
  });

  testWidgets('SessionPickerBottomSheet shows تحصيل الحصة only for per_session groups with callback', (tester) async {
    final perSessionGroup = GroupModel(
      id: 'g_session_1',
      name: 'مجموعة الفيزياء بالحصة',
      type: GroupType.center,
      paymentMode: 'per_session',
      sessionPrice: 75,
      days: const [
        GroupDay(day: 'الأحد', time: '17:00'),
        GroupDay(day: 'الثلاثاء', time: '17:00'),
      ],
      createdAt: DateTime.now(),
    );
    final selectedDate = DateTime(2026, 9, 22);
    var openedPayment = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  return ElevatedButton(
                    onPressed: () {
                      SessionPickerBottomSheet.show(
                        context,
                        group: perSessionGroup,
                        selectedDate: selectedDate,
                        absentCount: 0,
                        onDateSelected: (_) {},
                        onMarkAllPresent: () {},
                        onMarkAllHomework: () {},
                        onExportPdf: () {},
                        onOpenAbsenteesSheet: () {},
                        onOpenSessionPayment: () => openedPayment = true,
                      );
                    },
                    child: const Text('Open Sheet'),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Sheet'));
    await tester.pumpAndSettle();

    expect(find.text('تحصيل الحصة'), findsOneWidget);
    expect(find.text('٧٥ ج.م / طالب'), findsOneWidget);

    await tester.tap(find.text('تحصيل الحصة'));
    await tester.pumpAndSettle();
    expect(openedPayment, isTrue);
  });
}
