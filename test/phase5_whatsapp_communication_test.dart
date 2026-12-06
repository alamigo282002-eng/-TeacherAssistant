import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/utils/arabic_numbers.dart';
import 'package:helper/core/utils/contact_helper.dart';
import 'package:helper/core/utils/validators.dart';
import 'package:helper/features/settings/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Phase 5: WhatsApp Parent Communication Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('ContactHelper.formatTemplate replaces all student, group, date, and finance variables', () {
      const template = 'مرحباً، نود تذكيركم بأن الطالب {student} في فصل {group} عليه قسط شهر {month} بمبلغ {amount} ج.م بتاريخ {date}.';
      final formatted = ContactHelper.formatTemplate(
        template,
        studentName: 'محمود سامي',
        groupName: 'أولى ثانوي (أ)',
        month: 'سبتمبر',
        amount: '250',
        date: '2026/09/10',
      );

      expect(formatted, contains('محمود سامي'));
      expect(formatted, contains('أولى ثانوي (أ)'));
      expect(formatted, contains('سبتمبر'));
      expect(formatted, contains('250'));
      expect(formatted, contains('2026/09/10'));
      expect(formatted.contains('{student}'), isFalse);
      expect(formatted.contains('{group}'), isFalse);
      expect(formatted.contains('{month}'), isFalse);
      expect(formatted.contains('{amount}'), isFalse);
      expect(formatted.contains('{date}'), isFalse);
    });

    test('ContactHelper.formatTemplate supports alternate placeholder names ({student_name}, {group_name})', () {
      const template = 'إشعار خاص لولي أمر {student_name} بمجموعة {group_name} مع المعلم {teacher_name}.';
      final formatted = ContactHelper.formatTemplate(
        template,
        studentName: 'ياسمين أحمد',
        groupName: 'لغة عربية متميزة',
        teacherName: 'أ. خالد',
      );

      expect(formatted, 'إشعار خاص لولي أمر ياسمين أحمد بمجموعة لغة عربية متميزة مع المعلم أ. خالد.');
    });

    test('ContactHelper.formatTemplate replaces exam mark and total', () {
      const template = 'درجة الطالب {student} في اختبار {exam} هي {mark} من {total}.';
      final formatted = ContactHelper.formatTemplate(
        template,
        studentName: 'بلال تامر',
        examName: 'ميدتيرم الكيمياء',
        mark: '19',
        total: '20',
      );

      expect(formatted, 'درجة الطالب بلال تامر في اختبار ميدتيرم الكيمياء هي 19 من 20.');
    });

    test('ContactHelper.formatTemplate replaces behavioral/academic note', () {
      const template = 'السلام عليكم، رسالة بخصوص الطالب {student}: {note}';
      final formatted = ContactHelper.formatTemplate(
        template,
        studentName: 'زياد كريم',
        note: 'أظهر تفوقاً ومشاركة ممتازة أثناء حل المسائل في الحصة.',
      );

      expect(formatted, 'السلام عليكم، رسالة بخصوص الطالب زياد كريم: أظهر تفوقاً ومشاركة ممتازة أثناء حل المسائل في الحصة.');
    });

    test('Phone cleaning and WhatsApp international number formatting', () {
      expect(AppValidators.cleanPhone('01012345678'), '201012345678');
      expect(AppValidators.cleanPhone('011-9876-5432'), '201198765432');
      expect(AppValidators.cleanPhone('+201234567890'), '201234567890');
      expect(AppValidators.cleanPhone('015 999 888 77'), '201599988877');
    });

    test('SettingsProvider template customization and persistence', () async {
      final settings = SettingsProvider();
      await settings.init();

      // Default absence template check
      expect(settings.templateAbsence, contains('{student}'));

      // Teacher customizes absence template
      const customAbsence = 'تنبيه غياب: نبلغكم بتغيب ابنكم {student} عن حصة {group} ليوم {date}. يرجى الاهتمام والمتابعة.';
      await settings.setTemplateAbsence(customAbsence);

      expect(settings.templateAbsence, customAbsence);

      // Verify custom template format output
      final rendered = ContactHelper.formatTemplate(
        settings.templateAbsence,
        studentName: 'حمزة عمر',
        groupName: 'فيزياء لغات',
        date: ArabicNumbers.convert('2026/09/10'),
      );
      expect(rendered, contains('تنبيه غياب: نبلغكم بتغيب ابنكم حمزة عمر عن حصة فيزياء لغات'));

      // Teacher customizes payment template
      const customPayment = 'السادة أولياء الأمور، نرجو سداد اشتراك شهر {month} للطالب {student} وقدره {amount} ج.م.';
      await settings.setTemplatePayment(customPayment);
      expect(settings.templatePayment, customPayment);

      final renderedPayment = ContactHelper.formatTemplate(
        settings.templatePayment,
        studentName: 'ريتاج أشرف',
        month: 'أكتوبر',
        amount: '300',
      );
      expect(renderedPayment, 'السادة أولياء الأمور، نرجو سداد اشتراك شهر أكتوبر للطالب ريتاج أشرف وقدره 300 ج.م.');
    });
  });
}
