import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/core/widgets/shared_widgets.dart';
import 'package:helper/data/models/attendance_model.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/note_model.dart';
import 'package:helper/data/models/payment_model.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/groups/groups_provider.dart';
import 'package:helper/features/students/student_detail_screen.dart';
import 'package:helper/features/students/students_provider.dart';

class _FakeStudentsProvider extends ChangeNotifier implements StudentsProvider {
  @override
  final StudentDetailData? selectedStudentDetail;
  @override
  final bool detailLoading = false;

  _FakeStudentsProvider(this.selectedStudentDetail);

  @override
  Future<void> loadStudentDetail(String studentId, {bool silent = false}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeGroupsProvider extends ChangeNotifier implements GroupsProvider {
  @override
  final List<GroupModel> groups;
  @override
  final List<GroupModel> pausedGroups = const [];

  _FakeGroupsProvider(this.groups);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
  });

  Widget wrapScreen(
    StudentDetailData detail,
    List<GroupModel> groups, {
    bool isDark = false,
  }) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<StudentsProvider>.value(
          value: _FakeStudentsProvider(detail),
        ),
        ChangeNotifierProvider<GroupsProvider>.value(
          value: _FakeGroupsProvider(groups),
        ),
      ],
      child: MaterialApp(
        theme: isDark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: StudentDetailScreen(studentId: detail.student.id),
        ),
      ),
    );
  }

  group('StudentDetailScreen Task 1 & Task 2 Refactor', () {
    testWidgets(
      'AppBar, Hero Card, 4-Tab Bar, and all 4 tabs render cleanly with Eastern Arabic & consolidated finance at 360dp',
      (tester) async {
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final now = DateTime(2026, 11, 25);
        final noteTime = DateTime(2026, 11, 25, 15, 56);
        final group = GroupModel(
          id: 'g1',
          name: 'مجموعة الأوائل',
          type: GroupType.center,
          subject: 'الفيزياء',
          days: const [GroupDay(day: 'السبت', time: '17:00')],
          monthlyPrice: 500,
          createdAt: now,
        );
        final student = StudentModel(
          id: 'st1',
          name: 'طارق جمال',
          phone: '01012345678',
          parentPhone: '01098765432',
          level: 5, // متوسط
          points: 11,
          groupId: 'g1',
          createdAt: now,
        );
        final detail = StudentDetailData(
          student: student,
          attendance: [
            AttendanceModel(
              id: 'att1',
              studentId: student.id,
              groupId: group.id,
              date: now,
              status: AttendanceStatus.present,
              homeworkStatus: 'partial',
              recitationRating: 'ضعيف',
            ),
          ],
          examHistory: const [
            {'exam_id': 'ex1', 'name': 'اختبار الوحدة الأولى', 'marks': 20.0, 'total_marks': 20, 'date': '2026-11-25'},
            {'exam_id': 'ex2', 'name': 'اختبار نصفي', 'marks': 18.5, 'total_marks': 20, 'date': '2026-11-20'},
          ],
          payments: [
            PaymentModel(
              id: 'pay1',
              studentId: student.id,
              groupId: group.id,
              month: 11,
              year: 2026,
              amount: 500,
              totalDue: 500,
              type: PaymentType.full,
              date: now,
            ),
          ],
          notes: [
            NoteModel(
              id: 'n1',
              type: 'student',
              targetId: student.id,
              content: 'طالب ملتزم ويحتاج مراجعة التسميع.',
              createdAt: noteTime,
            ),
          ],
        );

        await tester.pumpWidget(wrapScreen(detail, [group]));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // 1. AppBar title & compact decluttered actions
        final appBarFinder = find.byType(AppBar);
        expect(appBarFinder, findsOneWidget);
        expect(find.descendant(of: appBarFinder, matching: find.text('ملف الطالب')), findsOneWidget);
        expect(find.descendant(of: appBarFinder, matching: find.text('تقرير')), findsNothing);
        expect(find.descendant(of: appBarFinder, matching: find.byIcon(Icons.workspace_premium_rounded)), findsNothing);
        expect(find.descendant(of: appBarFinder, matching: find.byIcon(Icons.edit_outlined)), findsOneWidget);
        expect(find.descendant(of: appBarFinder, matching: find.byIcon(Icons.description_outlined)), findsOneWidget);
        expect(find.descendant(of: appBarFinder, matching: find.byType(PopupMenuButton<String>)), findsOneWidget);

        // Overflow menu items
        await tester.tap(find.byType(PopupMenuButton<String>));
        await tester.pumpAndSettle();
        expect(find.text('نقل لمجموعة أخرى'), findsOneWidget);
        expect(find.text('نقل لفصل/مجموعة أخرى'), findsNothing);
        expect(find.text('إصدار شهادة تقدير'), findsOneWidget);
        expect(find.text('أرشفة الطالب'), findsOneWidget);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // 2. Hero Card removes AI summary banner and uses inline subtitle + TonalIconButtons
        expect(find.textContaining('أداء استثنائي'), findsNothing);
        expect(find.textContaining('مؤشر الطالب مستقر'), findsNothing);
        expect(find.text('طارق جمال'), findsOneWidget);
        expect(find.text('مجموعة الأوائل  |  الفيزياء'), findsOneWidget);
        expect(find.text('١١ نقطة'), findsOneWidget);
        expect(find.text('متوسط'), findsOneWidget);
        expect(find.byIcon(Icons.forum_rounded), findsNothing);

        // 3. 4-Tab Bar fits cleanly
        final tabBar = tester.widget<TabBar>(find.byType(TabBar));
        expect(tabBar.dividerColor, Colors.transparent);
        expect(tabBar.indicatorSize, TabBarIndicatorSize.tab);

        // 4. Tab 1: Unified 3-column summary card & semantic evaluation pills
        expect(find.byType(VerticalDivider), findsNWidgets(2));
        expect(find.text('نسبة الالتزام'), findsOneWidget);
        expect(find.text('١٠٠٪'), findsOneWidget);
        expect(find.text('١'), findsOneWidget);
        expect(find.text('٠'), findsOneWidget);
        expect(find.text('الأربعاء، ٢٥ نوفمبر ٢٠٢٦'), findsOneWidget);
        expect(find.text('حاضر'), findsOneWidget);
        expect(find.text('واجب ناقص'), findsOneWidget);
        expect(find.text('تسميع: ضعيف'), findsOneWidget);

        // 5. Tab 2: Exams without .0 & Eastern Arabic dates
        await tester.tap(find.text('الاختبارات'));
        await tester.pumpAndSettle();
        expect(find.text('٢٠ / ٢٠'), findsOneWidget);
        expect(find.text('١٨.٥ / ٢٠'), findsOneWidget);
        expect(find.text('١٠٠٪ · ناجح'), findsOneWidget);
        expect(find.text('٢٥ نوفمبر ٢٠٢٦'), findsOneWidget);
        expect(find.textContaining('.0'), findsNothing);

        // 6. Tab 3: Data & Single Consolidated Finance Card
        await tester.tap(find.text('البيانات'));
        await tester.pumpAndSettle();
        expect(find.text('الماليات والاشتراك'), findsOneWidget);
        expect(find.text('سجل المدفوعات المسجلة (١)'), findsNothing);
        expect(find.textContaining('عرض سجل المعاملات والمدفوعات الكامل'), findsNothing);
        expect(find.text('دفع شهري (٥٠٠ ج.م)'), findsOneWidget);
        expect(find.text('نوفمبر ٢٠٢٦'), findsOneWidget);
        expect(find.text('٥٠٠ ج.م · كامل'), findsOneWidget);
        expect(find.text('كشف الحساب الكامل'), findsOneWidget);
        expect(find.text('٢٥ نوفمبر ٢٠٢٦'), findsWidgets);
        expect(find.textContaining('2026/'), findsNothing);

        // 7. Tab 4: Notes with Arabic 12h timestamp (no AM/PM)
        await tester.tap(find.text('الملاحظات'));
        await tester.pumpAndSettle();
        expect(find.text('٢٥ نوفمبر ٢٠٢٦ · ٣:٥٦ م'), findsOneWidget);
        expect(find.textContaining('PM'), findsNothing);
        expect(find.textContaining('AM'), findsNothing);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Attendance tab empty state shows Egyptian Arabic copy', (tester) async {
      tester.view.physicalSize = const Size(360, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime(2026, 11, 25);
      final student = StudentModel(
        id: 'st_empty',
        name: 'عمر حسن',
        phone: '',
        parentPhone: '',
        level: 5,
        groupId: 'g1',
        createdAt: now,
      );
      await tester.pumpWidget(
        wrapScreen(StudentDetailData(student: student), const []),
      );
      await tester.pumpAndSettle();

      expect(find.text('مفيش سجلات حضور للطالب لسه'), findsOneWidget);
      expect(find.byType(TonalIconButton), findsOneWidget); // Only Certificate when no phone
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Dark mode readability across AppBar, hero card, 4 tabs, and overflow menu at 360dp',
      (tester) async {
        tester.view.physicalSize = const Size(360, 820);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final now = DateTime(2026, 11, 25);
        final noteTime = DateTime(2026, 11, 25, 15, 56);
        final group = GroupModel(
          id: 'g1',
          name: 'مجموعة التفوق',
          type: GroupType.center,
          subject: 'الكيمياء',
          days: const [GroupDay(day: 'الأحد', time: '18:00')],
          monthlyPrice: 450,
          createdAt: now,
        );
        final student = StudentModel(
          id: 'st_dark',
          name: 'سلمى محمود',
          phone: '01012345678',
          parentPhone: '01098765432',
          level: 8,
          points: 25,
          groupId: 'g1',
          createdAt: now,
        );
        final detail = StudentDetailData(
          student: student,
          attendance: [
            AttendanceModel(
              id: 'att_d1',
              studentId: student.id,
              groupId: group.id,
              date: now,
              status: AttendanceStatus.absent,
              homeworkStatus: 'notDone',
            ),
          ],
          examHistory: const [
            {'exam_id': 'ex_d1', 'name': 'امتحان شامل', 'marks': 15.0, 'total_marks': 20, 'date': '2026-11-25'},
          ],
          payments: [
            PaymentModel(
              id: 'pay_d1',
              studentId: student.id,
              groupId: group.id,
              month: 11,
              year: 2026,
              amount: 450,
              totalDue: 450,
              type: PaymentType.full,
              date: now,
            ),
          ],
          notes: [
            NoteModel(
              id: 'n_d1',
              type: 'student',
              targetId: student.id,
              content: 'ملاحظة متابعة في الوضع الداكن.',
              createdAt: noteTime,
            ),
          ],
        );

        await tester.pumpWidget(wrapScreen(detail, [group], isDark: true));
        await tester.pumpAndSettle();

        expect(find.text('ملف الطالب'), findsOneWidget);
        expect(find.text('سلمى محمود'), findsOneWidget);
        expect(find.text('مجموعة التفوق  |  الكيمياء'), findsOneWidget);
        expect(find.text('غائب'), findsOneWidget);
        expect(find.text('لم يُسلَم'), findsOneWidget);

        await tester.tap(find.byType(PopupMenuButton<String>));
        await tester.pumpAndSettle();
        expect(find.text('نقل لمجموعة أخرى'), findsOneWidget);
        expect(find.text('أرشفة الطالب'), findsOneWidget);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        await tester.tap(find.text('الاختبارات'));
        await tester.pumpAndSettle();
        expect(find.text('١٥ / ٢٠'), findsOneWidget);

        await tester.tap(find.text('البيانات'));
        await tester.pumpAndSettle();
        expect(find.text('الماليات والاشتراك'), findsOneWidget);
        expect(find.text('كشف الحساب الكامل'), findsOneWidget);

        await tester.tap(find.text('الملاحظات'));
        await tester.pumpAndSettle();
        expect(find.text('٢٥ نوفمبر ٢٠٢٦ · ٣:٥٦ م'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );
  });
}
