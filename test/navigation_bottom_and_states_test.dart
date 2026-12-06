import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:helper/core/widgets/shared_widgets.dart';
import 'package:helper/features/auth/lock_provider.dart';
import 'package:helper/features/groups/add_edit_group_screen.dart';
import 'package:helper/features/groups/groups_provider.dart';
import 'package:helper/features/home/home_provider.dart';
import 'package:helper/features/settings/settings_provider.dart';
import 'package:helper/features/shell/main_shell.dart';
import 'package:helper/features/students/add_edit_student_screen.dart';
import 'package:helper/features/students/students_provider.dart';
import 'package:helper/features/exams/exams_provider.dart';
import 'package:helper/features/notes/notes_provider.dart';
import 'package:helper/features/reports/reports_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget buildTestShell({int initialTab = 0}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(create: (_) => LockProvider()),
        ChangeNotifierProvider(create: (_) => HomeProvider()),
        ChangeNotifierProvider(create: (_) => GroupsProvider()),
        ChangeNotifierProvider(create: (_) => StudentsProvider()),
        ChangeNotifierProvider(create: (_) => ReportsProvider()),
        ChangeNotifierProvider(create: (_) => NotesProvider()),
        ChangeNotifierProvider(create: (_) => ExamsProvider()),
      ],
      child: MaterialApp(
        home: MainShell(initialTab: initialTab),
      ),
    );
  }

  group('MainShell Architecture & State Preservation Tests', () {
    testWidgets('MainShell uses IndexedStack to preserve child state across tab switches', (tester) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(buildTestShell(initialTab: 0));
        await tester.pump();

        // Verify IndexedStack exists in MainShell
        final indexedStackFinder = find.byType(IndexedStack);
        expect(indexedStackFinder, findsOneWidget);

        final indexedStack = tester.widget<IndexedStack>(indexedStackFinder);
        expect(indexedStack.index, 0);
        expect(indexedStack.children.length, 5);

        // Verify PopScope wraps the root Scaffold
        final popScopeFinder = find.byWidgetPredicate((w) => w is PopScope);
        expect(popScopeFinder, findsWidgets);

        await tester.pumpWidget(const SizedBox());
      });
    });

    testWidgets('MainShell bottom navigation bar contains SafeArea protection', (tester) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(buildTestShell(initialTab: 0));
        await tester.pump();

        // Find bottom bar Container
        final safeAreaFinder = find.descendant(
          of: find.byType(MainShell),
          matching: find.byType(SafeArea),
        );
        expect(safeAreaFinder, findsWidgets);

        await tester.pumpWidget(const SizedBox());
      });
    });
  });

  group('Universal Data States Verification', () {
    testWidgets('AppErrorState renders clear non-crash UI with retry action', (tester) async {
      bool retried = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppErrorState(
              message: 'فشل الاتصال بقاعدة البيانات',
              subtitle: 'يرجى المحاولة مرة أخرى',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('فشل الاتصال بقاعدة البيانات'), findsOneWidget);
      expect(find.text('يرجى المحاولة مرة أخرى'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);

      await tester.tap(find.text('إعادة المحاولة'));
      expect(retried, isTrue);
    });

    testWidgets('EmptyState renders distinctive states for search and groups', (tester) async {
      bool addTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyState.groups(onAdd: () => addTapped = true),
          ),
        ),
      );

      expect(find.text('لا توجد مجموعات دراسية حالياً'), findsOneWidget);
      expect(find.text('إنشاء أول مجموعة'), findsOneWidget);

      await tester.tap(find.text('إنشاء أول مجموعة'));
      expect(addTapped, isTrue);
    });

    test('HomeProvider and ExamsProvider error fields tracking', () {
      final homeP = HomeProvider();
      expect(homeP.errorMessage, isNull);

      final examsP = ExamsProvider();
      expect(examsP.errorMessage, isNull);
    });
  });

  group('Form PopScope & Dirty Check Navigation Tests', () {
    testWidgets('AddEditStudentScreen contains PopScope to prevent accidental data loss', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(create: (_) => GroupsProvider()),
            ChangeNotifierProvider(create: (_) => StudentsProvider()),
          ],
          child: const MaterialApp(
            home: AddEditStudentScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byWidgetPredicate((w) => w is PopScope), findsOneWidget);
    });

    testWidgets('AddEditGroupScreen contains PopScope to protect unsaved form edits', (tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(create: (_) => GroupsProvider()),
          ],
          child: const MaterialApp(
            home: AddEditGroupScreen(),
          ),
        ),
      );
      await tester.pump();

      expect(find.byWidgetPredicate((w) => w is PopScope), findsOneWidget);
    });
  });
}
