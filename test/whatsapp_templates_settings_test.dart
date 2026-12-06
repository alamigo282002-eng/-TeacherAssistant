import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/utils/contact_helper.dart';
import 'package:helper/features/settings/settings_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WhatsApp Message Templates & Settings Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('All 9 message templates have non-empty defaults in SettingsProvider', () async {
      final settings = SettingsProvider();
      await settings.init();

      // Category 1: Attendance & Daily Follow-up
      expect(settings.templateAbsence, isNotEmpty);
      expect(settings.templateAbsence, contains('{student}'));
      expect(settings.templateDailyFollowup, isNotEmpty);
      expect(settings.templateDailyFollowup, contains('{student}'));
      expect(settings.templateDailyFollowup, contains('{homework}'));

      // Category 2: Exams & Online Quizzes
      expect(settings.templateExam, isNotEmpty);
      expect(settings.templateExam, contains('{student}'));
      expect(settings.templateOnlineQuiz, isNotEmpty);
      expect(settings.templateOnlineQuiz, contains('{quiz}'));
      expect(settings.templateOnlineQuiz, contains('{link}'));

      // Category 3: Financials & Payments
      expect(settings.templatePayment, isNotEmpty);
      expect(settings.templatePayment, contains('{month}'));
      expect(settings.templatePaymentReceipt, isNotEmpty);
      expect(settings.templatePaymentReceipt, contains('{paid}'));
      expect(settings.templatePaymentReceipt, contains('{remaining}'));

      // Category 4: General Communication & Sessions
      expect(settings.templateCancelSession, isNotEmpty);
      expect(settings.templateCancelSession, contains('{group}'));
      expect(settings.templateWelcome, isNotEmpty);
      expect(settings.templateWelcome, contains('{student}'));
      expect(settings.templateGeneralNote, isNotEmpty);
      expect(settings.templateGeneralNote, contains('{student}'));
    });

    test('Updating newly added templates persists and notifies listeners', () async {
      final settings = SettingsProvider();
      await settings.init();

      // Test 1: Payment receipt
      await settings.setTemplatePaymentReceipt('وصل سداد: استلمنا {paid} من {student}');
      expect(settings.templatePaymentReceipt, equals('وصل سداد: استلمنا {paid} من {student}'));

      // Test 2: Daily follow-up
      await settings.setTemplateDailyFollowup('تقرير اليوم للطالب {student}: واجب {homework}');
      expect(settings.templateDailyFollowup, equals('تقرير اليوم للطالب {student}: واجب {homework}'));

      // Test 3: Online quiz
      await settings.setTemplateOnlineQuiz('كويز {quiz} لمجموعة {group}: {link}');
      expect(settings.templateOnlineQuiz, equals('كويز {quiz} لمجموعة {group}: {link}'));

      // Verify persistence in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppConstants.prefTemplatePaymentReceipt), equals('وصل سداد: استلمنا {paid} من {student}'));
      expect(prefs.getString(AppConstants.prefTemplateDailyFollowup), equals('تقرير اليوم للطالب {student}: واجب {homework}'));
      expect(prefs.getString(AppConstants.prefTemplateOnlineQuiz), equals('كويز {quiz} لمجموعة {group}: {link}'));

      // Reload settings in new instance and verify values are loaded
      final settingsReloaded = SettingsProvider();
      await settingsReloaded.init();
      expect(settingsReloaded.templatePaymentReceipt, equals('وصل سداد: استلمنا {paid} من {student}'));
      expect(settingsReloaded.templateDailyFollowup, equals('تقرير اليوم للطالب {student}: واجب {homework}'));
      expect(settingsReloaded.templateOnlineQuiz, equals('كويز {quiz} لمجموعة {group}: {link}'));
    });

    test('ContactHelper.formatTemplate properly formats daily follow-up template', () {
      const template =
          'تقرير للطالب: {student} ({group})\nحضور: {status}\nواجب: {homework}\nتسميع: {recitation}\nمشاركة: {participation}{exam}{note}\nالمعلم: {teacher}';

      final result = ContactHelper.formatTemplate(
        template,
        studentName: 'أحمد محمود',
        groupName: 'أولى ثانوي أ',
        status: 'حاضر',
        homework: 'كامل وممتاز',
        recitation: '١٠/١٠',
        participation: 'متفاعل جداً',
        exam: '\n• كويز: ٩/١٠',
        note: '\n• ملاحظة: متميز',
        teacherName: 'أحمد علي',
      );

      expect(result, contains('تقرير للطالب: أحمد محمود (أولى ثانوي أ)'));
      expect(result, contains('حضور: حاضر'));
      expect(result, contains('واجب: كامل وممتاز'));
      expect(result, contains('تسميع: ١٠/١٠'));
      expect(result, contains('مشاركة: متفاعل جداً'));
      expect(result, contains('• كويز: ٩/١٠'));
      expect(result, contains('• ملاحظة: متميز'));
      expect(result, contains('المعلم: أحمد علي'));
    });

    test('ContactHelper.formatTemplate properly formats payment receipt template', () {
      const template =
          'إيصال: استلمنا مبلغ {paid} ج.م لشهر {month} للطالب {student} (مجموعة: {group}). المتبقي: {remaining} ج.م.';

      final result = ContactHelper.formatTemplate(
        template,
        studentName: 'محمود حسن',
        groupName: 'ثانية إعدادي',
        month: 'نوفمبر',
        paid: '٢٥٠',
        remaining: '٥٠',
      );

      expect(result, equals('إيصال: استلمنا مبلغ ٢٥٠ ج.م لشهر نوفمبر للطالب محمود حسن (مجموعة: ثانية إعدادي). المتبقي: ٥٠ ج.م.'));
    });

    test('ContactHelper.formatTemplate properly formats online quiz template', () {
      const template =
          'اختبار إلكتروني: {quiz}\nالمجموعة: {group}\nالمدة: {duration} دقيقة\nالرابط:\n{link}';

      final result = ContactHelper.formatTemplate(
        template,
        quizTitle: 'شامل الوحدة الأولى',
        groupName: 'ثالثة ثانوي عام',
        duration: '٣٠',
        link: 'https://quiz.tutorly.app/exam/abc-123',
      );

      expect(result, contains('اختبار إلكتروني: شامل الوحدة الأولى'));
      expect(result, contains('المجموعة: ثالثة ثانوي عام'));
      expect(result, contains('المدة: ٣٠ دقيقة'));
      expect(result, contains('https://quiz.tutorly.app/exam/abc-123'));
    });

    test('ContactHelper.formatTemplate properly formats exam template with {percent}', () {
      const template =
          'نتيجة {student} في {exam}: {mark}/{total} بنسبة {percent}%.';

      final result = ContactHelper.formatTemplate(
        template,
        studentName: 'سارة خالد',
        examName: 'امتحان نصف الفصل',
        mark: '٤٥',
        total: '٥٠',
        percent: '٩٠',
      );

      expect(result, equals('نتيجة سارة خالد في امتحان نصف الفصل: ٤٥/٥٠ بنسبة ٩٠%.'));
    });

    test('ContactHelper.formatTemplate properly formats session cancellation with {reason}', () {
      const template =
          'إلغاء حصة {group} بتاريخ {date}. {reason}. {compensation}';

      final result = ContactHelper.formatTemplate(
        template,
        groupName: 'مجموعة النخبة',
        date: 'الإثنين ١٦ نوفمبر',
        reason: 'السبب: وعكة صحية طارئة',
        compensation: 'الموعد البديل: الأربعاء ٥:٠٠ م',
      );

      expect(result, equals('إلغاء حصة مجموعة النخبة بتاريخ الإثنين ١٦ نوفمبر. السبب: وعكة صحية طارئة. الموعد البديل: الأربعاء ٥:٠٠ م'));
    });
  });
}
