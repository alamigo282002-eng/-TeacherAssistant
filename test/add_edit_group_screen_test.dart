import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/widgets/app_button.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/features/groups/add_edit_group_screen.dart';
import 'package:helper/features/groups/groups_provider.dart';
import 'package:helper/features/settings/settings_provider.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('AddEditGroupScreen renders polished schedule rows, price icon, and sticky bottom bar in classic mode', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeGroupsProvider = _FakeGroupsProvider(groups: []);
    final fakeSettingsProvider = _FakeSettingsProvider(mySubjects: ['رياضيات', 'فيزياء'], groupFormStyle: 'classic');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GroupsProvider>.value(value: fakeGroupsProvider),
          ChangeNotifierProvider<SettingsProvider>.value(value: fakeSettingsProvider),
        ],
        child: const MaterialApp(
          home: AddEditGroupScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 1. Verify screen title
    expect(find.text('إضافة مجموعة جديدة'), findsOneWidget);

    // 2. Verify "مواعيد شائعة:" presets header exists (no "جداول ذكية مقترحة")
    expect(find.text('مواعيد شائعة:'), findsOneWidget);
    expect(find.text('جداول ذكية مقترحة:'), findsNothing);
    expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);

    // 3. Verify price field icon is Icons.payments_outlined (not calendar or clock)
    expect(find.byIcon(Icons.payments_outlined), findsOneWidget);

    // 4. Verify 2-row schedule session layout
    expect(find.byIcon(Icons.calendar_today_outlined), findsOneWidget); // Day dropdown prefix
    expect(find.byIcon(Icons.access_time_rounded), findsOneWidget); // Time picker prefix
    expect(find.byIcon(Icons.hourglass_bottom_rounded), findsOneWidget); // Duration picker prefix

    // 5. Verify sticky bottom action bar
    expect(find.text('إضافة المجموعة'), findsOneWidget);
    expect(find.text('إلغاء'), findsOneWidget);
  });

  testWidgets('AddEditGroupScreen renders cleanly in compact mode without nested box clutter', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeGroupsProvider = _FakeGroupsProvider(groups: []);
    final fakeSettingsProvider = _FakeSettingsProvider(mySubjects: ['رياضيات', 'كيمياء'], groupFormStyle: 'compact');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GroupsProvider>.value(value: fakeGroupsProvider),
          ChangeNotifierProvider<SettingsProvider>.value(value: fakeSettingsProvider),
        ],
        child: const MaterialApp(
          home: AddEditGroupScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // 1. Verify compact form sections
    expect(find.text('البيانات الأساسية للمجموعة'), findsOneWidget);
    expect(find.text('نوع المجموعة والمكان'), findsOneWidget);
    expect(find.text('نظام الدفع والمصروفات'), findsOneWidget);
    expect(find.text('الأيام والمواعيد'), findsOneWidget);

    // 2. Verify "مواعيد شائعة:" presets header exists in compact mode
    expect(find.text('مواعيد شائعة:'), findsOneWidget);

    // 3. Verify price field has payments_outlined icon
    expect(find.byIcon(Icons.payments_outlined), findsOneWidget);

    // 4. Verify sticky action bar is pinned at bottom
    expect(find.text('إضافة المجموعة'), findsOneWidget);
    expect(find.text('إلغاء'), findsOneWidget);
  });

  testWidgets('AddEditGroupScreen payment mode sheet formats Eastern Arabic currency and calm tints', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final fakeGroupsProvider = _FakeGroupsProvider(groups: []);
    final fakeSettingsProvider = _FakeSettingsProvider(mySubjects: ['رياضيات'], groupFormStyle: 'classic');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GroupsProvider>.value(value: fakeGroupsProvider),
          ChangeNotifierProvider<SettingsProvider>.value(value: fakeSettingsProvider),
        ],
        child: const MaterialApp(
          home: AddEditGroupScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Tap on payment mode selector to open bottom sheet
    await tester.tap(find.text('اشتراك شهري'));
    await tester.pumpAndSettle();

    // Verify sheet title and subtitle
    expect(find.text('طريقة ونظام الدفع'), findsOneWidget);
    expect(find.text('اختر كيفية محاسبة الطلاب في هذه المجموعة'), findsOneWidget);

    // Verify Eastern Arabic numerals and currency formats in options
    expect(find.text('تحصيل مبلغ ثابت مقدماً بداية كل شهر (مثل: ١٨٠ ج.م/شهر)'), findsOneWidget);
    expect(find.text('محاسبة الطالب عن كل حصة يحضرها فعلياً (مثل: ٢٥ ج.م/حصة)'), findsOneWidget);

    // Verify calm unified icons in sheet
    expect(find.byIcon(Icons.calendar_month_rounded), findsNWidgets(2)); // main selector + sheet
    expect(find.byIcon(Icons.payments_outlined), findsNWidgets(2)); // price field + per-session option
  });

  test('GroupModel derives estimatedMonthlySessions from schedule days and falls back to 8 only when empty', () {
    final threeDayGroup = GroupModel(
      id: 'g3',
      name: 'مجموعة ٣ أيام',
      type: GroupType.center,
      days: const [
        GroupDay(day: 'السبت', time: '16:00'),
        GroupDay(day: 'الإثنين', time: '16:00'),
        GroupDay(day: 'الأربعاء', time: '16:00'),
      ],
      monthlyPrice: 600,
      paymentMode: 'per_session',
      createdAt: DateTime.now(),
    );
    expect(threeDayGroup.estimatedMonthlySessions, 12);
    expect(threeDayGroup.effectiveSessionRate, 50.0);

    final emptyScheduleGroup = GroupModel(
      id: 'g0',
      name: 'بدون جدول',
      type: GroupType.center,
      days: const [],
      monthlyPrice: 400,
      paymentMode: 'per_session',
      createdAt: DateTime.now(),
    );
    expect(emptyScheduleGroup.estimatedMonthlySessions, 8);
    expect(emptyScheduleGroup.effectiveSessionRate, 50.0);

    final explicitSessionRateGroup = GroupModel(
      id: 'g_explicit',
      name: 'بسعر صريح',
      type: GroupType.center,
      days: const [GroupDay(day: 'الأحد', time: '17:00')],
      monthlyPrice: 200,
      sessionPrice: 65,
      paymentMode: 'per_session',
      createdAt: DateTime.now(),
    );
    expect(explicitSessionRateGroup.effectiveSessionRate, 65.0);
  });

  testWidgets('AddEditGroupScreen derives per_session monthlyPrice estimate from scheduleDays.length * 4 instead of hardcoded 8', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final existingGroup = GroupModel(
      id: 'g_edit_sched',
      name: 'مجموعة الكيمياء',
      type: GroupType.center,
      subject: 'رياضيات',
      days: const [
        GroupDay(day: 'السبت', time: '15:00'),
        GroupDay(day: 'الأحد', time: '15:00'),
        GroupDay(day: 'الثلاثاء', time: '15:00'),
      ],
      monthlyPrice: 0,
      sessionPrice: 50,
      paymentMode: 'per_session',
      createdAt: DateTime.now(),
    );

    final fakeGroupsProvider = _FakeGroupsProvider(groups: [existingGroup]);
    final fakeSettingsProvider = _FakeSettingsProvider(mySubjects: ['رياضيات'], groupFormStyle: 'classic');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GroupsProvider>.value(value: fakeGroupsProvider),
          ChangeNotifierProvider<SettingsProvider>.value(value: fakeSettingsProvider),
        ],
        child: MaterialApp(
          home: AddEditGroupScreen(group: existingGroup),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(AppButton, 'حفظ التعديلات'));
    await tester.pumpAndSettle();

    expect(fakeGroupsProvider.lastUpdatedGroup, isNotNull);
    expect(fakeGroupsProvider.lastUpdatedGroup!.sessionPrice, 50.0);
    expect(fakeGroupsProvider.lastUpdatedGroup!.monthlyPrice, 600.0);
  });
}

class _FakeGroupsProvider extends ChangeNotifier implements GroupsProvider {
  @override
  final List<GroupModel> groups;
  GroupModel? lastUpdatedGroup;

  _FakeGroupsProvider({required this.groups});

  @override
  Future<bool> updateGroup(GroupModel group) async {
    lastUpdatedGroup = group;
    return true;
  }

  @override
  List<GroupModel> get pausedGroups => [];

  @override
  int get totalStudentsCount => 0;

  @override
  bool get loading => false;

  @override
  String? get error => null;

  @override
  GroupSortType get sortType => GroupSortType.byDate;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSettingsProvider extends ChangeNotifier implements SettingsProvider {
  final List<String> _subjects;
  final String _style;

  _FakeSettingsProvider({required List<String> mySubjects, required String groupFormStyle})
      : _subjects = mySubjects,
        _style = groupFormStyle;

  @override
  List<String> get mySubjects => _subjects;

  @override
  String get groupFormStyle => _style;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
