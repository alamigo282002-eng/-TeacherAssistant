import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/core/utils/arabic_numbers.dart';
import 'package:helper/core/utils/date_helper.dart';
import 'package:helper/core/widgets/shared_widgets.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/attendance/attendance_provider.dart';
import 'package:helper/features/attendance/attendance_screen.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:helper/features/groups/groups_provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  GroupModel createTodayScheduledGroup() {
    final todayName = AppDateUtils.arabicDayName(DateTime.now());
    return GroupModel(
      id: 'g1',
      name: 'مجموعة الفيزياء ١ث',
      type: GroupType.center,
      subject: 'فيزياء',
      days: [GroupDay(day: todayName, time: '17:00')],
      createdAt: DateTime.now(),
    );
  }

  List<AttendanceEntry> createSampleEntries() {
    return [
      AttendanceEntry(
        id: 'att1',
        student: StudentModel(
          id: 's1',
          name: 'أحمد محمود',
          phone: '01000000001',
          parentPhone: '01000000002',
          level: 1,
          groupId: 'g1',
          points: 5,
          createdAt: DateTime.now(),
        ),
        status: AttendanceStatus.present,
      ),
      AttendanceEntry(
        id: 'att2',
        student: StudentModel(
          id: 's2',
          name: 'سارة علي',
          phone: '01000000003',
          parentPhone: '01000000004',
          level: 1,
          groupId: 'g1',
          points: 3,
          createdAt: DateTime.now(),
        ),
        status: AttendanceStatus.absent,
      ),
    ];
  }

  Future<void> pumpAttendanceScreen(
    WidgetTester tester, {
    required _FakeAttendanceProvider attendanceProvider,
    required _FakeGroupsProvider groupsProvider,
    bool isDark = false,
  }) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AttendanceProvider>.value(value: attendanceProvider),
          ChangeNotifierProvider<GroupsProvider>.value(value: groupsProvider),
        ],
        child: MaterialApp(
          theme: isDark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: AttendanceScreen(
              groupId: 'g1',
              groupName: 'مجموعة الفيزياء ١ث',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('AttendanceScreen renders Eastern Arabic date, chevron, search, 3-tab filter, section header, and polished save CTA', (tester) async {
    final group = createTodayScheduledGroup();
    final attendanceProvider = _FakeAttendanceProvider(
      date: DateTime.now(),
      entries: createSampleEntries(),
    );
    final groupsProvider = _FakeGroupsProvider(groups: [group]);

    await pumpAttendanceScreen(
      tester,
      attendanceProvider: attendanceProvider,
      groupsProvider: groupsProvider,
    );

    // 1. AppBar title & group subtitle
    expect(find.text('الحضور والغياب'), findsOneWidget);
    expect(find.text('مجموعة الفيزياء ١ث'), findsOneWidget);

    // 2. Date selector uses strictly Eastern Arabic digits, inline "اليوم", and dropdown chevron
    final expectedDate = ArabicNumbers.convert(AppDateUtils.formatArabicDate(attendanceProvider.date));
    expect(find.text(expectedDate), findsOneWidget);
    expect(RegExp(r'\d').hasMatch(expectedDate), isFalse);
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsOneWidget);
    expect(find.byIcon(Icons.tune_rounded), findsNothing);

    // 3. Search bar & slim 3-tab filter row without tiny icons
    expect(find.text('ابحث باسم الطالب أو رقم الهاتف...'), findsOneWidget);
    expect(find.text('الكل (٢)'), findsOneWidget);
    expect(find.text('حاضر (١)'), findsOneWidget);
    expect(find.text('غائب (١)'), findsOneWidget);
    expect(find.byIcon(Icons.groups_rounded), findsNothing);

    // 4. Section header with Eastern Arabic count & relocated "تحضير الكل"
    expect(find.text('قائمة المتابعة (٢)'), findsOneWidget);
    expect(find.text('تحضير الكل'), findsOneWidget);
    expect(find.text('الكل حاضر'), findsNothing);
    expect(find.byIcon(Icons.done_all_rounded), findsOneWidget);

    // 5. Floating bottom CTA copy, spelling ("غائب"), and vertical bar separator (no "·")
    expect(find.text('حفظ الحضور  |  ١ حاضر / ١ غائب'), findsOneWidget);
    expect(find.textContaining('اعتماد ومزامنة الحصة'), findsNothing);
    expect(find.textContaining('غايب'), findsNothing);
  });

  testWidgets('Mark all present & bonus point notifications use Eastern Arabic numerals and never overlap AppBar or stack on FAB', (tester) async {
    final group = createTodayScheduledGroup();
    final attendanceProvider = _FakeAttendanceProvider(
      date: DateTime.now(),
      entries: createSampleEntries(),
    );
    final groupsProvider = _FakeGroupsProvider(groups: [group]);

    await pumpAttendanceScreen(
      tester,
      attendanceProvider: attendanceProvider,
      groupsProvider: groupsProvider,
    );

    final appBarRect = tester.getRect(find.byType(AppBar));
    final fabRect = tester.getRect(find.byType(FloatingActionButton));

    // Tap "تحضير الكل"
    await tester.tap(find.text('تحضير الكل'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    expect(attendanceProvider.presentCount, 2);
    expect(attendanceProvider.absentCount, 0);
    expect(find.text('حفظ الحضور  |  ٢ حاضر / ٠ غائب'), findsOneWidget);

    // Unified toast should be rendered cleanly below AppBar and well clear of the FAB
    final markAllToastFinder = find.text('تم تحضير كل طلاب المجموعة');
    expect(markAllToastFinder, findsOneWidget);
    final markAllToastRect = tester.getRect(markAllToastFinder);
    expect(markAllToastRect.top, greaterThanOrEqualTo(appBarRect.bottom));
    expect(markAllToastRect.bottom, lessThan(fabRect.top));

    // Wait for toast auto-dismiss
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // Tap bonus points star pill on Student 1 ("٥ ن")
    await tester.tap(find.text('٥ ن'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    final bonusToastFinder = find.text('+١ نقطة تفوق لـ أحمد محمود — الإجمالي: ٦');
    expect(bonusToastFinder, findsOneWidget);
    final bonusToastRect = tester.getRect(bonusToastFinder);
    expect(bonusToastRect.top, greaterThanOrEqualTo(appBarRect.bottom));
    expect(bonusToastRect.bottom, lessThan(fabRect.top));

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('3-tab filters, RTL dark mode, and save CTA toast work cleanly', (tester) async {
    final group = createTodayScheduledGroup();
    final attendanceProvider = _FakeAttendanceProvider(
      date: DateTime.now(),
      entries: createSampleEntries(),
    );
    final groupsProvider = _FakeGroupsProvider(groups: [group]);

    await pumpAttendanceScreen(
      tester,
      attendanceProvider: attendanceProvider,
      groupsProvider: groupsProvider,
      isDark: true,
    );

    // Filter to absent students only
    await tester.tap(find.text('غائب (١)'));
    await tester.pumpAndSettle();
    expect(find.text('قائمة المتابعة (١)'), findsOneWidget);
    expect(find.text('سارة علي'), findsOneWidget);
    expect(find.text('أحمد محمود'), findsNothing);

    // Filter back to all students
    await tester.tap(find.text('الكل (٢)'));
    await tester.pumpAndSettle();
    expect(find.text('قائمة المتابعة (٢)'), findsOneWidget);

    // Tap floating Save CTA
    final appBarRect = tester.getRect(find.byType(AppBar));
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    final saveToastFinder = find.text('تم حفظ الحضور (١ حاضر / ١ غائب)');
    expect(saveToastFinder, findsOneWidget);
    expect(tester.getRect(saveToastFinder).top, greaterThanOrEqualTo(appBarRect.bottom));

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });

  testWidgets('DailyStudentFollowupCard handles 360dp narrow width with zero absent overflow, order badges, and muted points', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final group = createTodayScheduledGroup();
    final entries = [
      AttendanceEntry(
        id: 'att1',
        student: StudentModel(
          id: 's1',
          name: 'عبد الرحمن محمد محمود الشناوي',
          phone: '01000000001',
          parentPhone: '01000000002',
          level: 1,
          groupId: 'g1',
          points: 3,
          createdAt: DateTime.now(),
        ),
        status: AttendanceStatus.present,
        homeworkStatus: 'done',
        recitationRating: 'ممتاز',
        participation: 'active',
      ),
      AttendanceEntry(
        id: 'att2',
        student: StudentModel(
          id: 's2',
          name: 'ياسمين إبراهيم حسن عبد العزيز',
          phone: '01000000003',
          parentPhone: '01000000004',
          level: 1,
          groupId: 'g1',
          points: 0,
          createdAt: DateTime.now(),
        ),
        status: AttendanceStatus.absent,
      ),
    ];

    final attendanceProvider = _FakeAttendanceProvider(
      date: DateTime.now(),
      entries: entries,
    );
    final groupsProvider = _FakeGroupsProvider(groups: [group]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AttendanceProvider>.value(value: attendanceProvider),
          ChangeNotifierProvider<GroupsProvider>.value(value: groupsProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: AttendanceScreen(
              groupId: 'g1',
              groupName: 'مجموعة الفيزياء ١ث',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Eastern Arabic order badges
    expect(find.text('١'), findsOneWidget);
    expect(find.text('٢'), findsOneWidget);

    // 2. Absent exemption copy fits cleanly inside narrow 360dp width without overflow
    expect(find.text('غائب — معفى من التقييم'), findsOneWidget);
    expect(find.text('غائب (معفى من التقييم والواجب)'), findsNothing);

    // 3. Points badge muted for absent student (0.45) and active for present student (1.0)
    final opacityWidgets = tester.widgetList<AnimatedOpacity>(
      find.ancestor(of: find.text('٠ ن'), matching: find.byType(AnimatedOpacity)),
    );
    expect(opacityWidgets.first.opacity, equals(0.45));

    // 4. Unified 36x36 TonalIconButton actions (Note + WhatsApp)
    final tonalButtons = tester.widgetList<TonalIconButton>(find.byType(TonalIconButton)).toList();
    expect(tonalButtons.length, equals(4)); // 2 per card * 2 cards
    for (final btn in tonalButtons) {
      expect(btn.size, equals(36.0));
    }

    // 5. No AI sparkle icons anywhere
    expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
    expect(find.byIcon(Icons.auto_awesome), findsNothing);
  });

  testWidgets('Evaluation tiles enforce accurate positive, warning, negative, and neutral color semantics', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final group = createTodayScheduledGroup();
    final entries = [
      AttendanceEntry(
        id: 'att1',
        student: StudentModel(
          id: 's1',
          name: 'طالب إيجابي',
          phone: '01000000001',
          parentPhone: '01000000002',
          level: 1,
          groupId: 'g1',
          points: 5,
          createdAt: DateTime.now(),
        ),
        status: AttendanceStatus.present,
        homeworkStatus: 'done',
        recitationRating: 'ممتاز',
        participation: 'active',
      ),
      AttendanceEntry(
        id: 'att2',
        student: StudentModel(
          id: 's2',
          name: 'طالب متوسط وسلبي',
          phone: '01000000003',
          parentPhone: '01000000004',
          level: 1,
          groupId: 'g1',
          points: 2,
          createdAt: DateTime.now(),
        ),
        status: AttendanceStatus.present,
        homeworkStatus: 'partial',
        recitationRating: 'ضعيف',
        participation: 'normal',
      ),
      AttendanceEntry(
        id: 'att3',
        student: StudentModel(
          id: 's3',
          name: 'طالب غير مسجل',
          phone: '01000000005',
          parentPhone: '01000000006',
          level: 1,
          groupId: 'g1',
          points: 1,
          createdAt: DateTime.now(),
        ),
        status: AttendanceStatus.present,
        homeworkStatus: 'notDone',
        recitationRating: 'none',
        participation: 'inactive',
      ),
    ];

    final attendanceProvider = _FakeAttendanceProvider(
      date: DateTime.now(),
      entries: entries,
    );
    final groupsProvider = _FakeGroupsProvider(groups: [group]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AttendanceProvider>.value(value: attendanceProvider),
          ChangeNotifierProvider<GroupsProvider>.value(value: groupsProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: AttendanceScreen(
              groupId: 'g1',
              groupName: 'مجموعة الفيزياء ١ث',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Positive: "متفاعل", "مكتمل", "ممتاز" use emerald green text (lightPrimary), NOT amber!
    expect(tester.widget<Text>(find.text('متفاعل')).style?.color, equals(AppColors.lightPrimary));
    expect(tester.widget<Text>(find.text('مكتمل')).style?.color, equals(AppColors.lightPrimary));
    expect(tester.widget<Text>(find.text('ممتاز')).style?.color, equals(AppColors.lightPrimary));

    // Warning / Moderate: "ناقص", "متوسط" use warm amber-brown (0xFF92400E)
    expect(tester.widget<Text>(find.text('ناقص')).style?.color, equals(const Color(0xFF92400E)));
    expect(tester.widget<Text>(find.text('متوسط')).style?.color, equals(const Color(0xFF92400E)));

    // Negative: "لم يحل", "ضعيف", "خامل" use muted crimson (0xFFB43222)
    expect(tester.widget<Text>(find.text('لم يحل')).style?.color, equals(const Color(0xFFB43222)));
    expect(tester.widget<Text>(find.text('ضعيف')).style?.color, equals(const Color(0xFFB43222)));
    expect(tester.widget<Text>(find.text('خامل')).style?.color, equals(const Color(0xFFB43222)));

    // Neutral: "غير مسجل" uses muted gray (AppColors.lightMuted)
    expect(tester.widget<Text>(find.text('غير مسجل')).style?.color, equals(AppColors.lightMuted));
  });

  testWidgets('unscheduled session warning dialog shows clean Arabic prompt, paired 12h schedule & full-width stacked actions', (tester) async {
    final todayName = AppDateUtils.arabicDayName(DateTime.now()).trim();
    const allDays = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];
    final otherDays = allDays.where((d) => d != todayName).take(2).toList();

    final group = GroupModel(
      id: 'g1',
      name: 'مجموعة الفيزياء ١ث',
      type: GroupType.center,
      subject: 'فيزياء',
      days: [
        GroupDay(day: otherDays[0], time: '17:00'),
        GroupDay(day: otherDays[1], time: '19:30'),
      ],
      createdAt: DateTime.now(),
    );

    final attendanceProvider = _FakeAttendanceProvider(
      date: DateTime.now(),
      entries: createSampleEntries(),
    );
    final groupsProvider = _FakeGroupsProvider(groups: [group]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AttendanceProvider>.value(value: attendanceProvider),
          ChangeNotifierProvider<GroupsProvider>.value(value: groupsProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: AttendanceScreen(
              groupId: 'g1',
              groupName: 'مجموعة الفيزياء ١ث',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('النهاردة مش ميعاد حصة'), findsOneWidget);
    expect(find.text('تحب تضيف حصة إضافية النهاردة؟'), findsOneWidget);
    expect(
      find.text('مواعيد المجموعة: ${otherDays[0]} ٥:٠٠ م · ${otherDays[1]} ٧:٣٠ م'),
      findsOneWidget,
    );
    expect(find.text('تنبيه موعد الحصة'), findsNothing);

    final addTodayBtn = find.widgetWithText(ElevatedButton, 'إضافة حصة النهاردة');
    final nearestBtn = find.widgetWithText(OutlinedButton, 'الذهاب لآخر حصة مجدولة');
    expect(addTodayBtn, findsOneWidget);
    expect(nearestBtn, findsOneWidget);

    final addSize = tester.getSize(addTodayBtn);
    final nearestSize = tester.getSize(nearestBtn);
    expect(addSize.width, closeTo(nearestSize.width, 1.0));
    expect(tester.getTopLeft(nearestBtn).dy, greaterThan(tester.getBottomLeft(addTodayBtn).dy));

    await tester.tap(addTodayBtn);
    await tester.pumpAndSettle();
    expect(find.text('النهاردة مش ميعاد حصة'), findsNothing);
  });

  testWidgets('student note dialog uses warm theme card styling, balanced RTL buttons & saves cleanly', (tester) async {
    final group = createTodayScheduledGroup();
    final attendanceProvider = _FakeAttendanceProvider(
      date: DateTime.now(),
      entries: createSampleEntries(),
    );
    final groupsProvider = _FakeGroupsProvider(groups: [group]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AttendanceProvider>.value(value: attendanceProvider),
          ChangeNotifierProvider<GroupsProvider>.value(value: groupsProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: AttendanceScreen(
              groupId: 'g1',
              groupName: 'مجموعة الفيزياء ١ث',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('ملاحظة الحصة').first);
    await tester.pumpAndSettle();

    expect(find.text('ملاحظة لحصة اليوم — أحمد محمود'), findsOneWidget);
    final saveBtn = find.widgetWithText(ElevatedButton, 'حفظ الملاحظة');
    final cancelBtn = find.widgetWithText(OutlinedButton, 'إلغاء');
    expect(saveBtn, findsOneWidget);
    expect(cancelBtn, findsOneWidget);

    // Balanced full-width RTL button row
    expect(tester.getSize(saveBtn).width, closeTo(tester.getSize(cancelBtn).width, 1.5));

    await tester.enterText(find.byType(TextField).last, 'شارك بقوة اليوم');
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(attendanceProvider.entries.first.note, equals('شارك بقوة اليوم'));
  });

  addPerSessionBridgeTests();
}

class _FakeAttendanceProvider extends ChangeNotifier implements AttendanceProvider {
  @override
  final DateTime date;
  @override
  final List<AttendanceEntry> entries;
  bool _saving = false;

  _FakeAttendanceProvider({
    required this.date,
    required this.entries,
  });

  @override
  bool get loading => false;

  @override
  bool get saving => _saving;

  @override
  String? get errorMessage => null;

  @override
  bool get hasUnsavedChanges => false;

  @override
  Map<String, SessionDateInfo> get monthSessionsMap => {};

  @override
  Map<String, int> get studentAbsenceCounts => {};

  @override
  int get presentCount => entries.where((e) => e.status == AttendanceStatus.present).length;

  @override
  int get absentCount => entries.where((e) => e.status == AttendanceStatus.absent).length;

  @override
  Future<void> loadForGroup(String groupId, {DateTime? date}) async {}

  @override
  void setNote(int index, String note) {
    if (index < 0 || index >= entries.length) return;
    entries[index].note = note;
    notifyListeners();
  }

  @override
  Future<void> markAllPresent() async {
    for (final entry in entries) {
      entry.status = AttendanceStatus.present;
    }
    notifyListeners();
  }

  @override
  Future<int> addLiveParticipationPoint(int index) async {
    final old = entries[index];
    final updatedStudent = old.student.copyWith(points: old.student.points + 1);
    entries[index] = AttendanceEntry(
      id: old.id,
      student: updatedStudent,
      status: old.status,
      homeworkDone: old.homeworkDone,
      homeworkStatus: old.homeworkStatus,
      recitationRating: old.recitationRating,
      recitationPoints: old.recitationPoints,
      participation: 'active',
      examScore: old.examScore,
      note: old.note,
    );
    notifyListeners();
    return updatedStudent.points;
  }

  @override
  Future<bool> save() async {
    _saving = true;
    notifyListeners();
    _saving = false;
    notifyListeners();
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGroupsProvider extends ChangeNotifier implements GroupsProvider {
  @override
  final List<GroupModel> groups;

  _FakeGroupsProvider({required this.groups});

  @override
  List<GroupModel> get pausedGroups => [];

  @override
  bool get loading => false;

  @override
  Future<void> loadGroups({bool silent = false}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFinanceProvider extends ChangeNotifier implements FinanceProvider {
  @override
  final bool loading = false;
  @override
  final int month;
  @override
  final int year;
  @override
  final List<GroupModel> groups;
  @override
  final List<GroupPaymentSummary> summaries = const [];

  _FakeFinanceProvider({
    required this.month,
    required this.year,
    required this.groups,
  });

  @override
  Future<void> loadForMonth(int month, int year) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void addPerSessionBridgeTests() {
  testWidgets('per_session group shows AppBar action and post-save SnackBar action to open SessionPaymentScreen', (tester) async {
    await initializeDateFormatting('ar', null);
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final today = DateTime.now();
    final todayName = AppDateUtils.arabicDayName(today);
    final perSessionGroup = GroupModel(
      id: 'g_sess',
      name: 'مجموعة بالحصة',
      type: GroupType.center,
      subject: 'رياضيات',
      paymentMode: 'per_session',
      sessionPrice: 60,
      days: [GroupDay(day: todayName, time: '17:00')],
      createdAt: today,
    );
    final student = StudentModel(
      id: 's_sess_1',
      name: 'عمر حسن',
      phone: '01000000010',
      parentPhone: '01000000011',
      level: 1,
      groupId: perSessionGroup.id,
      paymentMode: 'per_session',
      createdAt: today,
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
      await db.insert(AppConstants.tableGroups, perSessionGroup.toMap());
      await db.insert(AppConstants.tableStudents, student.toMap());
    });

    try {
      final attendanceProvider = _FakeAttendanceProvider(
        date: today,
        entries: [
          AttendanceEntry(
            id: 'att_sess_1',
            student: student,
            status: AttendanceStatus.present,
          ),
        ],
      );
      final groupsProvider = _FakeGroupsProvider(groups: [perSessionGroup]);
      final financeProvider = _FakeFinanceProvider(
        month: today.month,
        year: today.year,
        groups: [perSessionGroup],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AttendanceProvider>.value(value: attendanceProvider),
            ChangeNotifierProvider<GroupsProvider>.value(value: groupsProvider),
            ChangeNotifierProvider<FinanceProvider>.value(value: financeProvider),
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
              child: AttendanceScreen(
                groupId: perSessionGroup.id,
                groupName: perSessionGroup.name,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // AppBar bridge button is visible for per_session group
      expect(find.widgetWithText(TextButton, 'تحصيل الحصة'), findsOneWidget);

      // Save triggers SnackBar with "تحصيل الحصة" action
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      final snackAction = find.widgetWithText(SnackBarAction, 'تحصيل الحصة');
      expect(snackAction, findsOneWidget);

      await tester.tap(snackAction);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      for (var i = 0; i < 60; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('عمر حسن').evaluate().isNotEmpty) break;
      }

      expect(find.text('تحصيل الحصة (دفع بالحصة)'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('عمر حسن'), findsOneWidget);
    } finally {
      await tester.runAsync(() async {
        await db.close();
        DatabaseHelper.setMockDatabase(null);
      });
    }
  });
}
