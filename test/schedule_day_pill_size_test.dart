import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/features/groups/groups_provider.dart';
import 'package:helper/features/schedule/schedule_screen.dart';
import 'package:helper/features/settings/settings_provider.dart';

class _MockGroupsProvider extends GroupsProvider {
  final List<GroupModel> _mockGroups;
  final int _defaultStudentCount;
  _MockGroupsProvider(this._mockGroups, {int defaultStudentCount = 5})
      : _defaultStudentCount = defaultStudentCount;

  @override
  bool get loading => false;

  @override
  String? get error => null;

  @override
  List<GroupModel> get groups => _mockGroups;

  @override
  int studentCountFor(String groupId) => _defaultStudentCount;

  @override
  int getStudentCount(String groupId) => _defaultStudentCount;

  @override
  Future<void> loadGroups({bool silent = false}) async {}
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ScheduleScreen unselected day pills are smaller than selected day pill',
      (WidgetTester tester) async {
    final mockGroup = GroupModel(
      id: 'g1',
      name: 'مجموعة الأوائل',
      type: GroupType.center,
      days: const [GroupDay(day: 'السبت', time: '17:00')],
      monthlyPrice: 200,
      createdAt: DateTime.now(),
    );
    final groupsProvider = _MockGroupsProvider([mockGroup]);
    final settingsProvider = SettingsProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<GroupsProvider>.value(value: groupsProvider),
          ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ScheduleScreen(),
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Verify ScheduleScreen rendered
    expect(find.byType(ScheduleScreen), findsOneWidget);

    final animatedContainers = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).toList();

    // Find containers that have decoration with borderRadius
    final dayPills = animatedContainers.where((c) {
      final dec = c.decoration as BoxDecoration?;
      final r = dec?.borderRadius;
      return r == BorderRadius.circular(16.0) || r == BorderRadius.circular(13.0);
    }).toList();

    expect(dayPills.length, equals(7), reason: 'All 7 day pills should have custom pill radii');

    final selectedPills = dayPills.where((c) {
      final dec = c.decoration as BoxDecoration?;
      return dec?.borderRadius == BorderRadius.circular(16.0);
    }).toList();

    final unselectedPills = dayPills.where((c) {
      final dec = c.decoration as BoxDecoration?;
      return dec?.borderRadius == BorderRadius.circular(13.0);
    }).toList();

    expect(selectedPills.length, equals(1), reason: 'Exactly one day is selected with radius 16');
    expect(unselectedPills.length, equals(6), reason: 'Other days are unselected with radius 13');

    // Verify heights and margins
    final selectedContainer = selectedPills.first;
    final unselectedContainer = unselectedPills.first;

    // Verify heights on constraints
    expect(selectedContainer.constraints?.maxHeight, equals(78.0));
    expect(unselectedContainer.constraints?.maxHeight, equals(66.0));

    // Unselected is smaller by 12px
    expect(unselectedContainer.constraints!.maxHeight < selectedContainer.constraints!.maxHeight, isTrue);

    // Verify margin
    expect(selectedContainer.margin, equals(EdgeInsets.zero));
    expect(unselectedContainer.margin, equals(const EdgeInsets.symmetric(vertical: 6.0, horizontal: 1.0)));

    // Unmount
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  group('ScheduleScreen Task 1 UI & RTL Polish', () {
    Widget buildScheduleHarness({required ThemeData theme}) {
      final mockGroup = GroupModel(
        id: 'g1',
        name: 'مجموعة الأوائل',
        type: GroupType.center,
        days: const [
          GroupDay(day: 'السبت', time: '17:00'),
          GroupDay(day: 'الأحد', time: '17:00'),
          GroupDay(day: 'الاثنين', time: '17:00'),
          GroupDay(day: 'الثلاثاء', time: '17:00'),
          GroupDay(day: 'الأربعاء', time: '17:00'),
          GroupDay(day: 'الخميس', time: '17:00'),
          GroupDay(day: 'الجمعة', time: '17:00'),
        ],
        monthlyPrice: 200,
        createdAt: DateTime.now(),
      );
      final groupsProvider = _MockGroupsProvider([mockGroup]);
      final settingsProvider = SettingsProvider();

      return MultiProvider(
        providers: [
          ChangeNotifierProvider<GroupsProvider>.value(value: groupsProvider),
          ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
        ],
        child: MaterialApp(
          theme: theme,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: ScheduleScreen(),
          ),
        ),
      );
    }

    testWidgets('appointments corner wrapper matches header bottom color in light & dark mode',
        (WidgetTester tester) async {
      for (final isDark in [false, true]) {
        await tester.pumpWidget(
          buildScheduleHarness(
            theme: isDark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        final expectedBottomColor = isDark ? const Color(0xFF17251E) : const Color(0xFF24573E);
        final coloredBoxes = tester.widgetList<ColoredBox>(find.byType(ColoredBox));
        expect(
          coloredBoxes.any((b) => b.color == expectedBottomColor),
          isTrue,
          reason: 'Expected seamless corner wrapper color $expectedBottomColor (isDark=$isDark)',
        );
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('RTL calendar arrows point outward and navigate backward/forward cleanly',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildScheduleHarness(theme: AppTheme.lightTheme()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final rightArrowFinder = find.byIcon(Icons.chevron_right_rounded);
      final leftArrowFinder = find.byIcon(Icons.chevron_left_rounded);
      expect(rightArrowFinder, findsOneWidget);
      expect(leftArrowFinder, findsOneWidget);

      final rightIcon = tester.widget<Icon>(rightArrowFinder);
      final leftIcon = tester.widget<Icon>(leftArrowFinder);
      expect(rightIcon.textDirection, equals(TextDirection.ltr));
      expect(leftIcon.textDirection, equals(TextDirection.ltr));

      // In RTL, the previous (right-pointing) chevron sits to the right of the next (left-pointing) chevron.
      expect(
        tester.getCenter(rightArrowFinder).dx,
        greaterThan(tester.getCenter(leftArrowFinder).dx),
      );

      // Tapping left arrow advances a week forward and reveals the "اليوم" button with a white icon.
      await tester.tap(leftArrowFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final todayBtnFinder = find.text('اليوم');
      expect(todayBtnFinder, findsOneWidget);
      final todayIcon = tester.widget<Icon>(find.byIcon(Icons.today_rounded));
      expect(todayIcon.color, equals(Colors.white.withValues(alpha: 0.90)));

      // Tapping "اليوم" returns to today and hides the pill.
      await tester.tap(todayBtnFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('اليوم'), findsNothing);

      // Tapping right arrow moves a week backward and shows "اليوم".
      await tester.tap(rightArrowFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('اليوم'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('calendar header uses warm cream & deep emerald palette instead of neon mint green',
        (WidgetTester tester) async {
      await tester.pumpWidget(buildScheduleHarness(theme: AppTheme.lightTheme()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final animatedContainers = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).toList();
      final selectedPill = animatedContainers.firstWhere(
        (c) => (c.decoration as BoxDecoration?)?.borderRadius == BorderRadius.circular(16.0),
      );
      final selectedDec = selectedPill.decoration! as BoxDecoration;
      expect(selectedDec.color, equals(AppColors.lightCard));

      // Verify no bright neon mint green fills/borders appear anywhere in calendar header icons or pills.
      final allTexts = tester.widgetList<Text>(find.byType(Text));
      for (final t in allTexts) {
        expect(t.style?.color, isNot(equals(const Color(0xFF10B981))));
        expect(t.style?.color, isNot(equals(const Color(0xFF4ADE80))));
        expect(t.style?.color, isNot(equals(const Color(0xFFA7F3D0))));
      }

      // Toggle month view and verify active toggle button turns warm cream (#FAF6EA) with deep emerald icon (#1A422F).
      await tester.tap(find.byIcon(Icons.calendar_month_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final weekToggleIcon = tester.widget<Icon>(find.byIcon(Icons.calendar_view_week_rounded));
      expect(weekToggleIcon.color, equals(AppColors.lightPrimary));

      final todayOutlineCells = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).where((c) {
        final dec = c.decoration as BoxDecoration?;
        final border = dec?.border;
        return border is Border && border.top.color == Colors.white.withValues(alpha: 0.45);
      });
      // Today is selected initially, so move 7 days forward to see the unselected Today outline in month view if same month,
      // or tap the next day pill/cell so Today becomes unselected.
      final monthCells = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).where(
        (c) => (c.decoration as BoxDecoration?)?.borderRadius == BorderRadius.circular(9.0),
      );
      expect(monthCells, isNotEmpty);

      // Selected month cell uses #FAF6EA warm cream fill
      final selectedMonthCell = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).firstWhere(
        (c) => (c.decoration as BoxDecoration?)?.borderRadius == BorderRadius.circular(12.0),
      );
      expect((selectedMonthCell.decoration as BoxDecoration?)?.color, equals(AppColors.lightCard));
      expect(todayOutlineCells, isEmpty); // Since Today is currently selected; now switch to Week view and select previous week or tap another day.

      await tester.tap(find.byIcon(Icons.calendar_view_week_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Tap another day in the week strip so Today stays visible as an unselected cell with warm-white outline
      final dayCells = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).where(
        (c) => (c.decoration as BoxDecoration?)?.borderRadius == BorderRadius.circular(13.0),
      );
      await tester.tap(find.byWidget(dayCells.first));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final unselectedTodayOutlines = tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer)).where((c) {
        final dec = c.decoration as BoxDecoration?;
        final border = dec?.border;
        return border is Border &&
            border.top.color == Colors.white.withValues(alpha: 0.45) &&
            border.top.width == 1.2;
      });
      expect(unselectedTodayOutlines, isNotEmpty);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });

  group('ScheduleScreen Task 2 Appointments Surface & 360dp Layout', () {
    testWidgets('appointments header renders warm handle, combined date·count subtitle, calm pending line & zero overflow at 360dp with active long filter',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const longGroupName = 'مجموعة الفيزياء المتقدمة للمراجعة النهائية ٣ث';
      final mockGroup = GroupModel(
        id: 'g_long',
        name: longGroupName,
        type: GroupType.center,
        days: const [
          GroupDay(day: 'السبت', time: '17:00'),
          GroupDay(day: 'الأحد', time: '17:00'),
          GroupDay(day: 'الاثنين', time: '17:00'),
          GroupDay(day: 'الثلاثاء', time: '17:00'),
          GroupDay(day: 'الأربعاء', time: '17:00'),
          GroupDay(day: 'الخميس', time: '17:00'),
          GroupDay(day: 'الجمعة', time: '17:00'),
        ],
        monthlyPrice: 200,
        createdAt: DateTime.now(),
      );
      final groupsProvider = _MockGroupsProvider([mockGroup]);
      final settingsProvider = SettingsProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<GroupsProvider>.value(value: groupsProvider),
            ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.2),
                ),
                child: child!,
              ),
            ),
            home: const ScheduleScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Zero RenderFlex or layout exceptions at 360dp + 1.2x text scale
      expect(tester.takeException(), isNull);

      // Drag handle uses warm cardBorder (#E2D9C0), NOT cold slate gray (#CBD5E1)
      final containers = tester.widgetList<Container>(find.byType(Container));
      expect(
        containers.any((c) {
          final dec = c.decoration as BoxDecoration?;
          return dec?.borderRadius == BorderRadius.circular(3) &&
              dec?.color == AppColors.lightBorder;
        }),
        isTrue,
      );
      expect(
        containers.any((c) => (c.decoration as BoxDecoration?)?.color == const Color(0xFFCBD5E1)),
        isFalse,
      );

      // Row 1: Title + combined subtitle with Eastern Arabic date & session count
      expect(find.text('المواعيد والحصص'), findsOneWidget);
      expect(find.textContaining(' · حصة واحدة'), findsOneWidget);

      // Old neon/yellow pills removed
      expect(find.text('باقي حصة للحضور'), findsNothing);
      expect(find.byIcon(Icons.pending_actions_rounded), findsNothing);

      // Row 2: Calm dedicated pending-attendance status line
      expect(find.text('فاضل حصة واحدة للتحضير'), findsOneWidget);

      // Filter button is 40x40 rounded
      final filterIconFinder = find.byIcon(Icons.tune_rounded);
      expect(filterIconFinder, findsOneWidget);
      final filterContainerFinder = find.ancestor(
        of: filterIconFinder,
        matching: find.byType(Container),
      ).first;
      expect(tester.getSize(filterContainerFinder), equals(const Size(40, 40)));

      // Activate long group filter while Today + unrecorded pending line are shown at 360dp
      await tester.tap(filterIconFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text(longGroupName).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.text('مجموعة: $longGroupName'), findsOneWidget);
      expect(find.text('فاضل حصة واحدة للتحضير'), findsOneWidget);

      // Clear filter via close icon
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('مجموعة: $longGroupName'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets('session cards have no vertical stripe, calm border, 42px CTA + ghost cancel, polished filter sheet & strict Eastern Arabic digits',
        (WidgetTester tester) async {
      const days = [
        GroupDay(day: 'السبت', time: '17:00'),
        GroupDay(day: 'الأحد', time: '17:00'),
        GroupDay(day: 'الاثنين', time: '17:00'),
        GroupDay(day: 'الثلاثاء', time: '17:00'),
        GroupDay(day: 'الأربعاء', time: '17:00'),
        GroupDay(day: 'الخميس', time: '17:00'),
        GroupDay(day: 'الجمعة', time: '17:00'),
      ];
      final g1 = GroupModel(
        id: 'g1',
        name: 'مجموعة الفيزياء',
        type: GroupType.center,
        subject: 'فيزياء',
        days: days,
        monthlyPrice: 200,
        createdAt: DateTime.now(),
      );
      final g2 = GroupModel(
        id: 'g2',
        name: 'مجموعة الكيمياء',
        type: GroupType.online,
        subject: 'كيمياء',
        days: days.take(3).toList(),
        monthlyPrice: 150,
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<GroupsProvider>.value(value: _MockGroupsProvider([g1, g2])),
            ChangeNotifierProvider<SettingsProvider>.value(value: SettingsProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child!,
            ),
            home: const ScheduleScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // No 3.5px vertical accent stripe inside session cards
      final positionedStripes = tester.widgetList<Positioned>(find.byType(Positioned)).where(
        (p) => p.width == 3.5,
      );
      expect(positionedStripes, isEmpty);

      // Primary attendance CTA has height 42 and 18px icon
      final ctaTextFinder = find.text('تسجيل الحضور').first;
      final ctaContainerFinder = find.ancestor(
        of: ctaTextFinder,
        matching: find.byType(Container),
      ).first;
      expect(tester.getSize(ctaContainerFinder).height, equals(42.0));
      final ctaIcon = tester.widget<Icon>(find.byIcon(Icons.how_to_reg_rounded).first);
      expect(ctaIcon.size, equals(18.0));

      // Cancel button is height 42 quiet ghost button (transparent fill + soft red border)
      final cancelTextFinder = find.text('إلغاء').first;
      final cancelContainerFinder = find.ancestor(
        of: cancelTextFinder,
        matching: find.byType(Container),
      ).first;
      expect(tester.getSize(cancelContainerFinder).height, equals(42.0));
      final cancelContainer = tester.widget<Container>(cancelContainerFinder);
      final cancelDec = cancelContainer.decoration! as BoxDecoration;
      expect(cancelDec.color, equals(Colors.transparent));
      expect((cancelDec.border! as Border).top.color, equals(AppColors.lightRed.withValues(alpha: 0.25)));
      expect(tester.widget<Icon>(find.byIcon(Icons.event_busy_outlined).first).size, equals(16.0));

      // Verify zero Western digits (0-9) appear in any rendered text in Week view
      final westernDigitRegExp = RegExp(r'[0-9]');
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        final data = t.data ?? '';
        expect(
          westernDigitRegExp.hasMatch(data),
          isFalse,
          reason: 'Unexpected Western digit in Week view Text("$data")',
        );
      }

      // Open polished group filter bottom sheet & check subtle divider + zero heavy stacked borders + Eastern Arabic weekly count
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('تصفية جدول المجموعات'), findsOneWidget);
      expect(find.text('كل المجموعات'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      expect(find.byType(Divider), findsAtLeastNWidgets(2));

      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        final data = t.data ?? '';
        expect(
          westernDigitRegExp.hasMatch(data),
          isFalse,
          reason: 'Unexpected Western digit in Filter modal Text("$data")',
        );
      }

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      // Switch to Month view & verify zero Western digits there too
      await tester.tap(find.byIcon(Icons.calendar_month_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        final data = t.data ?? '';
        expect(
          westernDigitRegExp.hasMatch(data),
          isFalse,
          reason: 'Unexpected Western digit in Month view Text("$data")',
        );
      }

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  });
}
