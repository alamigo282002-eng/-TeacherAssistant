import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/pdf/fonts/pdf_fonts.dart';
import 'package:helper/core/pdf/generation/pdf_exporter.dart';
import 'package:helper/core/pdf/generation/pdf_theme.dart';
import 'package:helper/core/services/finance_pdf_service.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/core/utils/arabic_numbers.dart';
import 'package:helper/core/utils/date_helper.dart';
import 'package:helper/core/utils/pdf_generator.dart';
import 'package:helper/core/widgets/app_button.dart';
import 'package:helper/core/widgets/app_scale_button.dart';
import 'package:helper/core/widgets/app_toast.dart';
import 'package:helper/core/widgets/shared_widgets.dart';
import 'package:helper/data/models/attendance_model.dart';
import 'package:helper/data/models/exam_model.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/note_model.dart';
import 'package:helper/data/models/payment_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/attendance/attendance_provider.dart';
import 'package:helper/features/attendance/widgets/daily_student_followup_card.dart';
import 'package:helper/features/attendance/widgets/session_picker_bottom_sheet.dart';
import 'package:helper/features/auth/lock_provider.dart';
import 'package:helper/features/certificates/certificate_model.dart';
import 'package:helper/features/exams/exams_provider.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:helper/features/groups/groups_provider.dart';
import 'package:helper/features/home/home_provider.dart';
import 'package:helper/features/notes/notes_provider.dart';
import 'package:helper/features/pdf_exam/models/pdf_exam_models.dart';
import 'package:helper/features/pdf_exam/services/exam_pdf_builder.dart';
import 'package:helper/features/reports/reports_provider.dart';
import 'package:helper/features/settings/font_settings_screen.dart';
import 'package:helper/features/settings/settings_provider.dart';
import 'package:helper/features/shell/main_shell.dart';
import 'package:helper/features/students/students_provider.dart';
import 'package:provider/provider.dart';

class _FakeGroupsProvider extends ChangeNotifier implements GroupsProvider {
  final List<GroupModel> _groups;

  _FakeGroupsProvider(this._groups);

  @override
  List<GroupModel> get groups => _groups;

  @override
  List<GroupModel> get pausedGroups => [];

  @override
  int get totalStudentsCount => 1;

  @override
  bool get loading => false;

  @override
  String? get error => null;

  @override
  GroupSortType get sortType => GroupSortType.byDate;

  @override
  List<GroupModel> getByType(String? type) => _groups;

  @override
  List<GroupModel> getPausedByType(String? type) => [];

  @override
  int getStudentCount(String groupId) => 1;

  @override
  GroupModel? getGroupById(String id) =>
      _groups.where((g) => g.id == id).firstOrNull ?? _groups.firstOrNull;

  @override
  Future<void> loadGroups({bool silent = false}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStudentsProvider extends ChangeNotifier implements StudentsProvider {
  final List<StudentModel> _students;

  _FakeStudentsProvider(this._students);

  @override
  List<StudentModel> get students => _students;

  @override
  List<StudentModel> get allStudents => _students;

  @override
  int get archivedCount => 0;

  @override
  bool get loading => false;

  @override
  String? get errorMessage => null;

  @override
  String get searchQuery => '';

  @override
  String? get selectedGroupId => null;

  @override
  String? get groupFilter => null;

  @override
  StudentSortType get sortType => StudentSortType.alphabetical;

  @override
  Future<void> loadStudents({bool silent = false}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel pathProviderChannel =
      MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempTestDir;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('ar');
    await initializeDateFormatting('ar_EG');
    tempTestDir = Directory.systemTemp.createTempSync('tutorly_batch4_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getTemporaryDirectory' ||
          call.method == 'getApplicationDocumentsDirectory') {
        return tempTestDir.path;
      }
      return null;
    });
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (tempTestDir.existsSync()) {
      tempTestDir.deleteSync(recursive: true);
    }
  });

  group('Task 1: AppScaleButton Haptic Timing', () {
    testWidgets('No haptic on tap-down/cancel, single lightImpact on confirmed tap',
        (tester) async {
      final haptics = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments?.toString() ?? 'default');
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      int tapCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: AppScaleButton(
                onTap: () => tapCount++,
                child: const SizedBox(
                  width: 120,
                  height: 48,
                  child: Center(child: Text('اختبار')),
                ),
              ),
            ),
          ),
        ),
      );

      // Drag/cancel should NOT fire any haptic
      final gesture =
          await tester.startGesture(tester.getCenter(find.text('اختبار')));
      await tester.pump();
      expect(haptics, isEmpty);

      await gesture.moveBy(const Offset(0, 60));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(haptics, isEmpty);
      expect(tapCount, 0);

      // Confirmed tap fires exactly 1 lightImpact
      await tester.tap(find.text('اختبار'));
      await tester.pumpAndSettle();
      expect(tapCount, 1);
      expect(haptics, ['HapticFeedbackType.lightImpact']);
    });

    testWidgets('AppButton triggers single haptic without double vibration',
        (tester) async {
      final haptics = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments?.toString() ?? 'default');
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      int pressed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: AppButton(
                label: 'حفظ التغييرات',
                onPressed: () => pressed++,
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(AppButton));
      await tester.pumpAndSettle();
      expect(pressed, 1);
      expect(haptics.length, 1);
      expect(haptics.single, 'HapticFeedbackType.lightImpact');
    });
  });

  group('Task 2: Android Back in Multi-Select Mode', () {
    testWidgets(
        'Back exits multi-select in GroupsScreen and StudentsScreen inside MainShell without jumping to Tab 0',
        (tester) async {
      await tester.runAsync(() async {
        final now = DateTime.now();
        final group = GroupModel(
          id: 'g1',
          name: 'مجموعة الرياضيات',
          type: GroupType.center,
          subject: 'رياضيات',
          days: const [],
          createdAt: now,
        );
        final student = StudentModel(
          id: 's1',
          name: 'عمر خالد',
          phone: '01000000001',
          parentPhone: '01000000002',
          level: 1,
          groupId: 'g1',
          createdAt: now,
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => SettingsProvider()),
              ChangeNotifierProvider(create: (_) => LockProvider()),
              ChangeNotifierProvider(create: (_) => HomeProvider()),
              ChangeNotifierProvider<GroupsProvider>.value(
                value: _FakeGroupsProvider([group]),
              ),
              ChangeNotifierProvider<StudentsProvider>.value(
                value: _FakeStudentsProvider([student]),
              ),
              ChangeNotifierProvider(create: (_) => ReportsProvider()),
              ChangeNotifierProvider(create: (_) => NotesProvider()),
              ChangeNotifierProvider(create: (_) => ExamsProvider()),
            ],
            child: const MaterialApp(
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: MainShell(initialTab: 1),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Enter multi-select in GroupsScreen
        await tester.tap(find.byIcon(Icons.checklist_rounded).first);
        await tester.pump();
        expect(find.text('اختر المجموعات'), findsOneWidget);

        // First Back press exits selection mode AND stays on Tab 1
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(find.text('اختر المجموعات'), findsNothing);
        final stackAfterFirstBack =
            tester.widget<IndexedStack>(find.byType(IndexedStack));
        expect(stackAfterFirstBack.index, 1);

        // Second Back press switches MainShell to Tab 0
        await tester.binding.handlePopRoute();
        await tester.pump();
        final stackAfterSecondBack =
            tester.widget<IndexedStack>(find.byType(IndexedStack));
        expect(stackAfterSecondBack.index, 0);

        // Switch to Students tab (index 2)
        await tester.tap(find.text('الطلاب').last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(
          tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
          2,
        );

        // Enter multi-select in StudentsScreen
        final studentChecklist = find.byIcon(Icons.checklist_rounded).last;
        await tester.tap(studentChecklist);
        await tester.pump();
        expect(find.text('اختر الطلاب'), findsOneWidget);

        // Back exits StudentsScreen selection mode and stays on Tab 2
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(find.text('اختر الطلاب'), findsNothing);
        expect(
          tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
          2,
        );

        await tester.pumpWidget(const SizedBox());
      });
    });
  });

  group('Task 3: AppToast Replacement & Centralized AppSnackBar', () {
    testWidgets('Rapid AppToast calls replace overlay cleanly without stacking',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  AppToast.showSuccess(context, 'الرسالة الأولى');
                  AppToast.showError(context, 'الرسالة الثانية');
                },
                child: const Text('Trigger'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('الرسالة الأولى'), findsNothing);
      expect(find.text('الرسالة الثانية'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('AppSnackBar hides previous SnackBar and uses floating margin',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  AppSnackBar.show(context, message: 'إشعار قديم');
                  AppSnackBar.show(
                    context,
                    message: 'إشعار حديث',
                    bottomMargin: 24,
                    action: SnackBarAction(label: 'تراجع', onPressed: () {}),
                  );
                },
                child: const Text('Show'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('إشعار حديث'), findsOneWidget);
      expect(find.text('تراجع'), findsOneWidget);
      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.behavior, SnackBarBehavior.floating);
      expect(snackBar.margin, isNotNull);
    });
  });

  group('Task 4: >=44x44 Touch Targets & 1.25x Bold Scaling Resilience', () {
    testWidgets('TonalIconButton(size: 36) provides >= 44x44 tap target',
        (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: TonalIconButton(
                size: 36,
                icon: Icons.edit_note_rounded,
                onTap: () => tapped = true,
              ),
            ),
          ),
        ),
      );

      final rect = tester.getRect(find.byType(TonalIconButton));
      expect(rect.width, greaterThanOrEqualTo(44.0));
      expect(rect.height, greaterThanOrEqualTo(44.0));

      await tester.tapAt(rect.topLeft + const Offset(2, 2));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets(
        'DailyStudentFollowupCard renders present & absent cards at 360dp with 1.25x boldText cleanly',
        (tester) async {
      final now = DateTime.now();
      final group = GroupModel(
        id: 'g1',
        name: 'مجموعة التفوق',
        type: GroupType.center,
        days: [GroupDay(day: AppDateUtils.arabicDayName(now), time: '17:00')],
        createdAt: now,
      );
      final student1 = StudentModel(
        id: 's1',
        name: 'محمد عبد الرحمن إبراهيم المنصوري',
        phone: '01012345678',
        parentPhone: '01098765432',
        level: 1,
        groupId: 'g1',
        points: 12,
        specialNote: 'يحتاج متابعة مستمرة في حل التدريبات',
        createdAt: now,
      );
      final student2 = StudentModel(
        id: 's2',
        name: 'سارة علي حسن',
        phone: '01112345678',
        parentPhone: '01198765432',
        level: 1,
        groupId: 'g1',
        points: 4,
        createdAt: now,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(),
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 800),
                textScaler: TextScaler.linear(1.25),
                boldText: true,
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: ListView(
                    children: [
                      DailyStudentFollowupCard(
                        index: 0,
                        entry: AttendanceEntry(
                          id: 'a1',
                          student: student1,
                          status: AttendanceStatus.present,
                          homeworkStatus: 'partial',
                          recitationRating: 'جيد جداً',
                          recitationPoints: 8.5,
                          participation: 'active',
                          note: 'مشاركة متميزة اليوم',
                        ),
                        group: group,
                        sessionDate: now,
                        onToggleStatus: () {},
                        onCycleHomework: () {},
                        onCycleRecitation: () {},
                        onCycleParticipation: () {},
                        onSetNote: (_) {},
                        onAddPoint: () async => 13,
                        recentAbsenceCount: 2,
                      ),
                      DailyStudentFollowupCard(
                        index: 12,
                        entry: AttendanceEntry(
                          id: 'a2',
                          student: student2,
                          status: AttendanceStatus.absent,
                        ),
                        group: group,
                        sessionDate: now,
                        onToggleStatus: () {},
                        onCycleHomework: () {},
                        onCycleRecitation: () {},
                        onCycleParticipation: () {},
                        onSetNote: (_) {},
                        onAddPoint: () async => 4,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'SessionPickerBottomSheet renders recorded & today pills at 360dp 1.25x boldText without overflow',
        (tester) async {
      final now = DateTime.now();
      final todayName = AppDateUtils.arabicDayName(now);
      final key =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final group = GroupModel(
        id: 'g1',
        name: 'مجموعة الفيزياء',
        type: GroupType.center,
        days: [GroupDay(day: todayName, time: '16:00')],
        createdAt: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(1.25),
              boldText: true,
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SingleChildScrollView(
                  child: SessionPickerBottomSheet(
                    group: group,
                    selectedDate: now,
                    onDateSelected: (_) {},
                    onExportPdf: () {},
                    onOpenAbsenteesSheet: () {},
                    monthSessionsMap: {
                      key: SessionDateInfo(
                        date: now,
                        dayName: todayName,
                        isToday: true,
                        isRecorded: true,
                        isCancelled: false,
                        presentCount: 5,
                        absentCount: 1,
                        totalCount: 6,
                      ),
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('مسجلة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Task 5: Arabic Locale & UI Copy Verification', () {
    test('ArabicNumbers.formatTime formats 12h time with Arabic numerals and ص/م',
        () {
      final am = ArabicNumbers.formatTime(DateTime(2026, 5, 1, 9, 5));
      final pm = ArabicNumbers.formatTime(DateTime(2026, 5, 1, 14, 30));
      expect(am, '٩:٠٥ ص');
      expect(pm, '٢:٣٠ م');
      expect(RegExp(r'[0-9]|AM|PM').hasMatch(am), isFalse);
      expect(RegExp(r'[0-9]|AM|PM').hasMatch(pm), isFalse);
    });

    testWidgets('FontSettingsScreen displays pure Arabic headings without English tags',
        (tester) async {
      tester.view.physicalSize = const Size(360, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(),
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 1400),
                textScaler: TextScaler.linear(1.25),
                boldText: true,
              ),
              child: const Directionality(
                textDirection: TextDirection.rtl,
                child: FontSettingsScreen(),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('حجم الخط والنصوص'), findsOneWidget);
      expect(find.text('سُمك ووزن الخط'), findsOneWidget);
      expect(find.text('خط عريض مميز'), findsOneWidget);
      expect(find.textContaining('Font Size'), findsNothing);
      expect(find.textContaining('Font Weight'), findsNothing);
      expect(find.textContaining('Bold Font'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('Task 6: PDF Isolate.run Generation & Isolate-Safe Font Loading', () {
    test('All heavy PDF generators produce valid %PDF bytes inside worker isolates',
        () async {
      final now = DateTime(2026, 5, 1);
      final group = GroupModel(
        id: 'g1',
        name: 'مجموعة النخبة',
        type: GroupType.center,
        subject: 'رياضيات',
        monthlyPrice: 300,
        days: [const GroupDay(day: 'السبت', time: '16:00')],
        createdAt: now,
      );
      final student = StudentModel(
        id: 's1',
        name: 'كريم أحمد',
        phone: '01000000001',
        parentPhone: '01000000002',
        level: 1,
        groupId: 'g1',
        createdAt: now,
      );
      final attendance = [
        AttendanceModel(
          id: 'att1',
          studentId: 's1',
          groupId: 'g1',
          date: now,
          status: AttendanceStatus.present,
          homeworkDone: true,
        ),
      ];
      final exam = ExamModel(
        id: 'e1',
        name: 'اختبار الشهر',
        groupId: 'g1',
        totalMarks: 20,
        date: now,
      );
      final results = [
        ExamResultModel(id: 'r1', examId: 'e1', studentId: 's1', marks: 18),
      ];
      final payments = [
        PaymentModel(
          id: 'p1',
          studentId: 's1',
          groupId: 'g1',
          month: 5,
          year: 2026,
          amount: 300,
          totalDue: 300,
          type: PaymentType.full,
          date: now,
        ),
      ];

      final rawFonts = await PdfFonts.loadRawBytes();
      expect(rawFonts.regularBytes, isNotNull);
      expect(rawFonts.regularBytes, isNotEmpty);

      // 1. ExamPdfBuilder (exam + answer sheet)
      final pdfExam = PdfExam(
        id: 'pe1',
        header: ExamHeader(
          examTitle: 'امتحان تجريبي',
          subject: 'جبر',
          grade: 'الأول الثانوي',
          teacherName: 'أ/ طارق',
        ),
        sections: [
          ExamSection(
            id: 'sec1',
            title: 'اختر الإجابة الصحيحة',
            format: QFormat.mcq,
            questions: [
              ExamQuestion(
                id: 'q1',
                text: 'حاصل ضرب ٢ × ٣ يساوي:',
                choices: ['٥', '٦', '٧', '٨'],
                marks: 2,
                answer: '٦',
              ),
            ],
          ),
        ],
      );
      final examBytes = await ExamPdfBuilder.buildExam(pdfExam);
      final answerBytes = await ExamPdfBuilder.buildAnswerSheet(pdfExam);
      expect(String.fromCharCodes(examBytes.take(4)), '%PDF');
      expect(String.fromCharCodes(answerBytes.take(4)), '%PDF');

      // 2. FinancePdfService
      final summary = GroupPaymentSummary(
        groupId: 'g1',
        groupName: 'مجموعة النخبة',
        monthlyPrice: 300,
        studentStatuses: [
          StudentPaymentStatus(
            student: student,
            paymentType: PaymentType.full,
            amountPaid: 300,
          ),
        ],
      );
      final financeFile = await FinancePdfService().exportFinanceReport(
        month: 5,
        year: 2026,
        summaries: [summary],
        totalExpected: 300,
        totalCollected: 300,
        totalRemaining: 0,
      );
      final groupFinFile = await FinancePdfService().exportGroupToPdf(
        group: group,
        students: [student],
        attendanceRecords: attendance,
        exams: [exam],
        examResults: results,
        payments: payments,
      );
      expect(String.fromCharCodes((await financeFile.readAsBytes()).take(4)), '%PDF');
      expect(String.fromCharCodes((await groupFinFile.readAsBytes()).take(4)), '%PDF');

      // 4. PdfGenerator methods (all file + byte generators)
      final studentReportFile = await PdfGenerator.generateStudentReport(
        student,
        attendance,
        [
          {'exam_name': 'اختبار', 'marks': 18, 'total_marks': 20}
        ],
        [
          NoteModel(
            id: 'n1',
            type: 'student',
            targetId: 's1',
            content: 'ملاحظة جيدة',
            createdAt: now,
            updatedAt: now,
          ),
        ],
        payments: payments,
        group: group,
        theme: PdfTheme.standard,
      );
      final compGroupFile = await PdfGenerator.generateComprehensiveGroupReport(
        group: group,
        students: [student],
        attendanceRecords: attendance,
        exams: [exam],
        examResults: results,
        payments: payments,
      );
      final examReportFile = await PdfGenerator.generateExamReport(
        exam: exam,
        group: group,
        students: [student],
        results: results,
      );
      final timetableFile = await PdfGenerator.generateWeeklyTimetablePdf([group]);
      final calendarFile = await PdfGenerator.generateMonthlyCalendarPdf([group], now);
      final certBytes = await PdfGenerator.generateCertificatePdfBytes(
        CertificateData(
          studentName: 'كريم أحمد',
          groupName: 'مجموعة النخبة',
          subject: 'رياضيات',
          reason: 'التفوق الدراسي',
          rankOrGrade: 'الأول',
          teacherName: 'أ/ طارق',
          dateStr: '2026/05/01',
          serialNumber: 'CERT-100',
        ),
      );
      final scheduleBytes = await PdfGenerator.generateSchedulePdf(
        groups: [group],
        teacherName: 'أ/ طارق',
        teacherPhone: '01000000001',
        isWeekly: true,
      );

      for (final f in [
        studentReportFile,
        compGroupFile,
        examReportFile,
        timetableFile,
        calendarFile,
      ]) {
        expect(f.existsSync(), isTrue);
        expect(String.fromCharCodes((await f.readAsBytes()).take(4)), '%PDF');
      }
      expect(String.fromCharCodes(certBytes.take(4)), '%PDF');
      expect(String.fromCharCodes(scheduleBytes.take(4)), '%PDF');

      // 5. PdfExporter.buildPdfFromPageImages (minimal 1x1 PNG)
      final samplePng = Uint8List.fromList([
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
        0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
        0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
        0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
        0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
        0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
        0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
        0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
        0x42, 0x60, 0x82,
      ]);
      final imgPdfBytes = await PdfExporter.buildPdfFromPageImages([samplePng]);
      expect(String.fromCharCodes(imgPdfBytes.take(4)), '%PDF');
    });
  });
}
