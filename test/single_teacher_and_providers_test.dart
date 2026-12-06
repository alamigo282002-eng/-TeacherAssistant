import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/features/settings/settings_provider.dart';
import 'package:helper/data/models/student_model.dart';
import 'package:helper/features/finance/finance_provider.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Single-Teacher Settings & Preferences Tests', () {
    test('SettingsProvider initializes and persists single teacher profile', () async {
      final settings = SettingsProvider();
      await settings.init();

      expect(settings.teacherName, 'المعلم');
      expect(settings.teacherPhone, '');

      // Update teacher profile
      await settings.setTeacherName('أ. محمود المصري');
      await settings.setTeacherPhone('01012345678');
      await settings.setMySubjects(['لغة عربية', 'نحو وبلاغة']);

      expect(settings.teacherName, 'أ. محمود المصري');
      expect(settings.teacherPhone, '01012345678');
      expect(settings.mySubjects, contains('لغة عربية'));
      expect(settings.mySubjects, contains('نحو وبلاغة'));

      // Re-initialize from SharedPreferences to verify persistence
      final reloaded = SettingsProvider();
      await reloaded.init();
      expect(reloaded.teacherName, 'أ. محمود المصري');
      expect(reloaded.teacherPhone, '01012345678');
      expect(reloaded.mySubjects.length, 2);
    });

    test('SettingsProvider manages subjects dynamically without duplicates', () async {
      final settings = SettingsProvider();
      await settings.init();

      await settings.addSubject('كيمياء');
      await settings.addSubject('فيزياء');
      await settings.addSubject('كيمياء'); // duplicate attempt

      expect(settings.mySubjects.contains('كيمياء'), isTrue);
      expect(settings.mySubjects.contains('فيزياء'), isTrue);
      expect(settings.mySubjects.where((s) => s == 'كيمياء').length, 1);

      await settings.removeSubject('كيمياء');
      expect(settings.mySubjects.contains('كيمياء'), isFalse);
    });

    test('SettingsProvider font scaling and appearance options clamp safely', () async {
      final settings = SettingsProvider();
      await settings.init();

      await settings.setFontScale(1.2);
      expect(settings.fontScale, 1.15);

      await settings.setFontScale(0.8);
      expect(settings.fontScale, 0.95);

      await settings.setBoldFont(true);
      expect(settings.boldFont, isTrue);

      await settings.setAppThemeMode('extra');
      expect(settings.appThemeMode, 'light');
      expect(settings.isExtraMode, isFalse);
      expect(settings.darkMode, isFalse);

      await settings.setAppThemeMode('dark');
      expect(settings.appThemeMode, 'dark');
      expect(settings.darkMode, isTrue);

      await settings.setAppThemeMode('light');
      expect(settings.appThemeMode, 'light');
      expect(settings.darkMode, isFalse);
    });
  });

  group('GroupPaymentSummary & Finance Calculations Tests', () {
    test('GroupPaymentSummary calculates expected, collected, remaining and rate accurately', () {
      final s1 = StudentModel(
        id: 's-1',
        name: 'أحمد سعيد',
        groupId: 'grp-1',
        phone: '01011111111',
        parentPhone: '01011111112',
        level: 1,
        createdAt: DateTime.now(),
      );

      final s2 = StudentModel(
        id: 's-2',
        name: 'يوسف رامي',
        groupId: 'grp-1',
        discountType: 'fixed',
        discountAmount: 50,
        phone: '01022222222',
        parentPhone: '01022222223',
        level: 1,
        createdAt: DateTime.now(),
      );

      final s3 = StudentModel(
        id: 's-3',
        name: 'كريم عادل',
        groupId: 'grp-1',
        discountType: 'exempt',
        phone: '01033333333',
        parentPhone: '01033333334',
        level: 1,
        createdAt: DateTime.now(),
      );

      const baseMonthlyPrice = 200.0;

      final summary = GroupPaymentSummary(
        groupId: 'grp-1',
        groupName: 'مجموعة النجوم',
        monthlyPrice: baseMonthlyPrice,
        studentStatuses: [
          StudentPaymentStatus(
            student: s1,
            paymentType: PaymentType.full,
            amountPaid: 200.0,
          ),
          StudentPaymentStatus(
            student: s2,
            paymentType: PaymentType.partial,
            amountPaid: 100.0, // due: 200 - 50 = 150, paid 100 => remaining 50
          ),
          StudentPaymentStatus(
            student: s3,
            paymentType: PaymentType.full,
            amountPaid: 0.0, // exempt => due 0
          ),
        ],
      );

      // s1 due: 200, s2 due: 150, s3 due: 0 => Total Expected = 350
      expect(summary.expected, 350.0);
      // s1 paid: 200, s2 paid: 100, s3 paid: 0 => Total Collected = 300
      expect(summary.collected, 300.0);
      // Remaining = 350 - 300 = 50
      expect(summary.remaining, 50.0);
      // Collection rate = 300 / 350 ~ 0.857
      expect(summary.collectionRate, closeTo(300 / 350, 0.001));

      // Paid count: s1 (full), s3 (exempt/due 0) => 2
      expect(summary.paidCount, 2);
      // Unpaid count: s2 (partial < due 150) => 1
      expect(summary.unpaidCount, 1);
      expect(summary.totalCount, 3);
    });
  });
}
