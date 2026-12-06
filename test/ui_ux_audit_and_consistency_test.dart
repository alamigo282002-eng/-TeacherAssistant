import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/core/utils/finance_calculator.dart';
import 'package:helper/core/widgets/shared_widgets.dart';
import 'package:helper/data/models/group_model.dart';
import 'package:helper/data/models/student_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('🎨 UI/UX Audit & Consistency Tests', () {
    test('Standard Design Tokens & Theme Consistency', () {
      // Light & Dark theme color schemes
      final lightTheme = AppTheme.lightTheme();
      final darkTheme = AppTheme.darkTheme();

      expect(lightTheme.brightness, equals(Brightness.light));
      expect(darkTheme.brightness, equals(Brightness.dark));

      // Button styles should have white foreground on primary
      expect(lightTheme.elevatedButtonTheme.style?.foregroundColor?.resolve({}), isNotNull);
      expect(darkTheme.elevatedButtonTheme.style?.foregroundColor?.resolve({}), isNotNull);
    });

    test('EmptyState distinguishes between empty collections and search without results', () {
      final emptyStudents = EmptyState.students();
      expect(emptyStudents.message, contains('لم يتم إضافة أي طلاب'));
      expect(emptyStudents.icon, equals(Icons.school_rounded));

      final emptyGroups = EmptyState.groups();
      expect(emptyGroups.message, contains('لا توجد مجموعات'));
      expect(emptyGroups.icon, equals(Icons.groups_rounded));

      final emptySearch = EmptyState.search();
      expect(emptySearch.message, contains('لم نعثر على نتائج'));
      expect(emptySearch.icon, equals(Icons.search_off_rounded));
    });

    test('AppErrorState provides resilient error presentation with retry', () {
      bool retried = false;
      final errorState = AppErrorState(
        message: 'حدث خطأ في تحميل البيانات',
        subtitle: 'يرجى المحاولة مجدداً',
        onRetry: () => retried = true,
      );

      expect(errorState.message, equals('حدث خطأ في تحميل البيانات'));
      expect(errorState.onRetry, isNotNull);
      errorState.onRetry!();
      expect(retried, isTrue);
    });

    test('Safe Math & Precision Protection across UI actions', () {
      // Test bulk payment summation avoiding floating point drift
      double total = 0.0;
      final dueAmounts = [100.1, 200.2, 50.05];
      final paidAmounts = [50.05, 100.1, 25.025];

      for (int i = 0; i < dueAmounts.length; i++) {
        final rem = FinanceCalculator.calculateRemaining(dueAmounts[i], paidAmounts[i]);
        total = FinanceCalculator.safeAdd(total, rem);
      }

      expect(total, equals(175.18));
    });

    test('StudentModel and GroupModel robust attributes for quick UI actions', () {
      final student = StudentModel(
        id: 's_01',
        name: 'عمر خالد أحمد',
        phone: '01012345678',
        parentPhone: '01198765432',
        level: 8,
        groupId: 'g_01',
        createdAt: DateTime.now(),
        discountAmount: 25.0,
        discountType: 'percent',
      );

      final group = GroupModel(
        id: 'g_01',
        name: 'مجموعة الفيزياء 1',
        type: GroupType.center,
        monthlyPrice: 300,
        days: const [GroupDay(day: 'السبت', time: '10:00 ص')],
        createdAt: DateTime.now(),
      );

      final due = student.calculateDueAmount(group.monthlyPrice.toDouble());
      expect(due, equals(225.0)); // 25% discount on 300

      final remaining = FinanceCalculator.calculateRemaining(due, 150.0);
      expect(remaining, equals(75.0));
    });
  });
}
