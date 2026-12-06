import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/widgets/app_toast.dart';
import 'package:helper/core/widgets/app_shimmer.dart';
import 'package:helper/core/widgets/shared_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UI/UX & Animation Enhancements Tests', () {
    testWidgets('AppSkeletonList and AppSkeletonCard render properly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppSkeletonList(itemCount: 4, cardHeight: 80),
          ),
        ),
      );

      expect(find.byType(AppSkeletonList), findsOneWidget);
      expect(find.byType(AppSkeletonCard), findsNWidgets(4));
    });

    testWidgets('EmptyState presets render with tailored icons and messages', (tester) async {
      bool addPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EmptyState.students(onAdd: () => addPressed = true),
          ),
        ),
      );

      expect(find.text('لم يتم إضافة أي طلاب بعد'), findsOneWidget);
      expect(find.byIcon(Icons.school_rounded), findsOneWidget);

      await tester.tap(find.text('إضافة طالب جديد'));
      await tester.pump();
      expect(addPressed, isTrue);
    });

    testWidgets('AppToast can be shown and rendered without crashing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => AppToast.showSuccess(context, 'تمت العملية بنجاح!'),
                child: const Text('Show Toast'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Toast'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('تمت العملية بنجاح!'), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      // Let the auto-dismiss timer finish
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });
  });
}
