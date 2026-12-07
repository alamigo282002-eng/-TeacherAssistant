import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';

/// شاشة سياسة الخصوصية الكاملة لتطبيق Tutorly
/// مطلوبة إجبارياً من Google Play قبل النشر
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            'سياسة الخصوصية',
            style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          centerTitle: true,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [const Color(0xFF132B1F), const Color(0xFF1E292B)]
                        : [const Color(0xFFEDF3EF), const Color(0xFFF8FAFC)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? const Color(0xFF26362D) : const Color(0xFFD6DFD9),
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.shield_rounded,
                      size: 48,
                      color: isDark ? const Color(0xFF4ADE80) : AppColors.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Tutorly - سياسة الخصوصية',
                      style: GoogleFonts.changa(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'آخر تحديث: ديسمبر 2026',
                      style: GoogleFonts.alexandria(
                        fontSize: 12,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              _buildSection(
                isDark,
                'مقدمة',
                'نحن في Tutorly نلتزم بحماية خصوصيتك وأمان بياناتك. تطبيق Tutorly هو أداة إدارية مصممة للمعلمين لتنظيم المجموعات، متابعة الحضور، الدرجات، والماليات. توضح هذه السياسة كيفية تعاملنا مع بياناتك.',
              ),

              _buildSection(
                isDark,
                'البيانات التي نجمعها',
                '• اسم المعلم ورقم الهاتف (يُدخله المستخدم طوعياً)\n'
                    '• أسماء الطلاب وأرقام هواتفهم وأولياء أمورهم\n'
                    '• بيانات الحضور والدرجات والمدفوعات\n'
                    '• الملاحظات والجداول الزمنية\n\n'
                    '⚠️ جميع هذه البيانات تُخزّن محلياً فقط على جهازك ولا تُرسل إلى أي خادم خارجي.',
              ),

              _buildSection(
                isDark,
                'كيف نستخدم البيانات',
                '• تنظيم وإدارة المجموعات الدراسية والطلاب\n'
                    '• رصد الحضور والغياب اليومي\n'
                    '• متابعة المدفوعات والمالية\n'
                    '• إنشاء التقارير والشهادات بصيغة PDF\n'
                    '• إرسال رسائل عبر واتساب (بإذن المستخدم)\n\n'
                    'لا نستخدم بياناتك لأي غرض إعلاني أو تسويقي.',
              ),

              _buildSection(
                isDark,
                'تخزين البيانات وأمانها',
                '• جميع البيانات تُخزّن محلياً على جهازك داخل قاعدة بيانات SQLite\n'
                    '• يمكن تفعيل قفل التطبيق بالبصمة أو رمز PIN\n'
                    '• يمكنك تصدير نسخة احتياطية مشفّرة محلياً (.tutorlybak) بخوارزمية AES-256-GCM\n'
                    '• عند اختيارك تفعيل النسخ السحابي، تُرفع النسخة المشفّرة فقط إلى مجلد التطبيقات المخفي (appDataFolder) في حسابك على Google Drive دون تخزين كلمة المرور على أي خادم',
              ),

              _buildSection(
                isDark,
                'الأذونات المطلوبة',
                '• الإنترنت: لتحميل الخطوط وميزات الاختبارات الأونلاين والذكاء الاصطناعي والنسخ السحابي عند استخدامها\n'
                    '• التخزين والملفات: لحفظ وتصدير التقارير والنسخ الاحتياطية المشفّرة واستعادتها\n'
                    '• حساب Google و Drive (اختياري): للوصول فقط إلى مجلد التطبيقات المخفي (drive.appdata) لحفظ نسخك الاحتياطية المشفّرة دون الاطلاع على باقي ملفات Drive\n'
                    '• البصمة: لحماية التطبيق بالمصادقة البيومترية',
              ),

              _buildSection(
                isDark,
                'مشاركة البيانات مع أطراف ثالثة',
                'يعمل التطبيق بشكل أساسي أوفلاين على جهازك. لا يتم إرسال أي بيانات إلا عند استخدامك المباشر لميزات أونلاين مثل نشر الاختبارات الأونلاين أو استخراج الأسئلة بالذكاء الاصطناعي، أو حفظ نسخك المشفّرة في مساحة Google Drive الخاصة بك وفق سياسة الاستخدام المحدود لبيانات Google APIs دون بيع أو استغلال إعلاني.',
              ),

              _buildSection(
                isDark,
                'حذف البيانات',
                'يمكنك حذف جميع بياناتك في أي وقت من خلال:\n'
                    '• حذف البيانات من داخل التطبيق (الإعدادات > سلة المحذوفات)\n'
                    '• حذف النسخ السحابية أو إلغاء ربط حساب Google من شاشة النسخ الاحتياطي أو من إعدادات أمان حساب Google\n'
                    '• إعادة تعيين التطبيق بالكامل من إعدادات الجهاز أو إلغاء تثبيته',
              ),

              _buildSection(
                isDark,
                'خصوصية الأطفال',
                'تطبيق Tutorly مصمم للاستخدام من قبل المعلمين البالغين فقط. لا نستهدف الأطفال تحت سن 13 عاماً ولا نجمع بيانات منهم مباشرة.',
              ),

              _buildSection(
                isDark,
                'التغييرات على هذه السياسة',
                'قد نقوم بتحديث سياسة الخصوصية من وقت لآخر. سيتم إخطارك بأي تغييرات جوهرية عبر تحديث التطبيق.',
              ),

              _buildSection(
                isDark,
                'تواصل معنا',
                'إذا كان لديك أي أسئلة حول سياسة الخصوصية، يمكنك التواصل معنا عبر:\n'
                    '• مجموعة الدعم على واتساب: ${AppConstants.whatsappCommunityUrl}\n'
                    '• البريد الإلكتروني: tutorly.app.support@gmail.com',
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(bool isDark, String title, String content) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.changa(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: GoogleFonts.alexandria(
              fontSize: 13,
              height: 1.6,
              color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
            ),
          ),
        ],
      ),
    );
  }
}
