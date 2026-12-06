import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import 'settings_provider.dart';

class WhatsAppTemplatesScreen extends StatefulWidget {
  const WhatsAppTemplatesScreen({super.key});

  @override
  State<WhatsAppTemplatesScreen> createState() => _WhatsAppTemplatesScreenState();
}

class _WhatsAppTemplatesScreenState extends State<WhatsAppTemplatesScreen> {
  late TextEditingController _absenceCtrl;
  late TextEditingController _dailyFollowupCtrl;
  late TextEditingController _paymentCtrl;
  late TextEditingController _paymentReceiptCtrl;
  late TextEditingController _examCtrl;
  late TextEditingController _onlineQuizCtrl;
  late TextEditingController _cancelSessionCtrl;
  late TextEditingController _welcomeCtrl;
  late TextEditingController _generalNoteCtrl;

  @override
  void initState() {
    super.initState();
    final prov = context.read<SettingsProvider>();
    _absenceCtrl = TextEditingController(text: prov.templateAbsence);
    _dailyFollowupCtrl = TextEditingController(text: prov.templateDailyFollowup);
    _paymentCtrl = TextEditingController(text: prov.templatePayment);
    _paymentReceiptCtrl = TextEditingController(text: prov.templatePaymentReceipt);
    _examCtrl = TextEditingController(text: prov.templateExam);
    _onlineQuizCtrl = TextEditingController(text: prov.templateOnlineQuiz);
    _cancelSessionCtrl = TextEditingController(text: prov.templateCancelSession);
    _welcomeCtrl = TextEditingController(text: prov.templateWelcome);
    _generalNoteCtrl = TextEditingController(text: prov.templateGeneralNote);
  }

  @override
  void dispose() {
    _absenceCtrl.dispose();
    _dailyFollowupCtrl.dispose();
    _paymentCtrl.dispose();
    _paymentReceiptCtrl.dispose();
    _examCtrl.dispose();
    _onlineQuizCtrl.dispose();
    _cancelSessionCtrl.dispose();
    _welcomeCtrl.dispose();
    _generalNoteCtrl.dispose();
    super.dispose();
  }

  void _insertVariable(TextEditingController controller, String variable) {
    final text = controller.text;
    final selection = controller.selection;
    if (selection.start >= 0 && selection.end >= 0) {
      final newText = text.replaceRange(selection.start, selection.end, variable);
      controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: selection.start + variable.length),
      );
    } else {
      controller.text = '$text $variable';
      controller.selection = TextSelection.collapsed(offset: controller.text.length);
    }
    setState(() {});
  }

  void _resetToDefault(String type) {
    setState(() {
      if (type == 'absence') {
        _absenceCtrl.text = 'السلام عليكم، نود إبلاغكم بأن الطالب {student} غاب النهاردة عن حصة {group} بتاريخ {date}.';
      } else if (type == 'daily_followup') {
        _dailyFollowupCtrl.text = 'السلام عليكم ورحمة الله وبركاته\nتقرير المتابعة اليومية للطالب: {student}\nالمجموعة: {group} ({date})\n\n• الحضور: {status}\n• الواجب: {homework}\n• التسميع: {recitation}\n• التفاعل: {participation}{exam}{note}\n\nمع تحيات الأستاذ {teacher}';
      } else if (type == 'payment') {
        _paymentCtrl.text = 'السلام عليكم، نود تذكيركم بتسديد اشتراك شهر {month} للطالب {student}.';
      } else if (type == 'receipt') {
        _paymentReceiptCtrl.text = 'السلام عليكم ورحمة الله وبركاته،\nتم استلام دفعة مالية قدرها {paid} ج.م لاشتراك شهر {month} للطالب: {student} (مجموعة: {group}).\nالمتبقي: {remaining} ج.م.\nشاكرين حسن تعاونكم معنا.';
      } else if (type == 'exam') {
        _examCtrl.text = 'السلام عليكم، جاب {student} {mark} من {total} في اختبار {exam}.';
      } else if (type == 'quiz') {
        _onlineQuizCtrl.text = 'اختبار إلكتروني: {quiz}\nالمجموعة: {group}\nالمدة: {duration} دقيقة\n\nرابط الاختبار:\n{link}\n\nيرجى الدخول وكتابة الاسم كما هو مسجل لدى المعلم.';
      } else if (type == 'cancel') {
        _cancelSessionCtrl.text = 'السلام عليكم ورحمة الله، نود إبلاغكم بإلغاء حصة {group} بتاريخ {date}. {compensation}';
      } else if (type == 'welcome') {
        _welcomeCtrl.text = 'أهلاً بك يا {student} في مجموعة {group} مع الأستاذ {teacher}. نتمنى لك تفوقاً دائماً';
      } else if (type == 'note') {
        _generalNoteCtrl.text = 'السلام عليكم، رسالة هامة بخصوص الطالب {student}: {note}';
      }
    });
  }

  void _save(SettingsProvider prov) {
    prov.setTemplateAbsence(_absenceCtrl.text.trim());
    prov.setTemplateDailyFollowup(_dailyFollowupCtrl.text.trim());
    prov.setTemplatePayment(_paymentCtrl.text.trim());
    prov.setTemplatePaymentReceipt(_paymentReceiptCtrl.text.trim());
    prov.setTemplateExam(_examCtrl.text.trim());
    prov.setTemplateOnlineQuiz(_onlineQuizCtrl.text.trim());
    prov.setTemplateCancelSession(_cancelSessionCtrl.text.trim());
    prov.setTemplateWelcome(_welcomeCtrl.text.trim());
    prov.setTemplateGeneralNote(_generalNoteCtrl.text.trim());
    AppToast.showSuccess(
      context,
      'تم حفظ كافة قوالب الرسائل بنجاح',
      belowAppBar: true,
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<SettingsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'قوالب رسائل الواتساب',
          style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        backgroundColor: isDark ? AppColors.darkCard : AppColors.primary,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: TextButton.icon(
              onPressed: () => _save(prov),
              icon: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
              label: Text(
                'حفظ',
                style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildInfoCard(isDark),
            const SizedBox(height: 16),

            // 1. SECTION: الحضور والمتابعة اليومية
            _buildSectionHeader('المتابعة اليومية والحضور', Icons.fact_check_rounded, isDark),
            const SizedBox(height: 10),
            _buildTemplateCard(
              title: 'رسالة إبلاغ الغياب',
              description: 'تُرسل لولي الأمر تلقائياً عند تسجيل غياب الطالب أو من شيت الغائبين.',
              controller: _absenceCtrl,
              variables: const ['{student}', '{group}', '{date}'],
              variableLabels: const {
                '{student}': 'اسم الطالب',
                '{group}': 'المجموعة',
                '{date}': 'التاريخ',
              },
              onReset: () => _resetToDefault('absence'),
              isDark: isDark,
            ),
            const SizedBox(height: 14),
            _buildTemplateCard(
              title: 'تقرير المتابعة اليومية للحصة',
              description: 'يُرسل لولي الأمر من بطاقة المتابعة الصفيّة (حضور، واجب، تسميع، تفاعل، درجات، وملاحظة).',
              controller: _dailyFollowupCtrl,
              variables: const [
                '{student}',
                '{group}',
                '{date}',
                '{status}',
                '{homework}',
                '{recitation}',
                '{participation}',
                '{exam}',
                '{note}',
                '{teacher}',
              ],
              variableLabels: const {
                '{student}': 'اسم الطالب',
                '{group}': 'المجموعة',
                '{date}': 'تاريخ الحصة',
                '{status}': 'حالة الحضور',
                '{homework}': 'الواجب',
                '{recitation}': 'التسميع',
                '{participation}': 'التفاعل',
                '{exam}': 'درجة اليوم',
                '{note}': 'الملاحظة',
                '{teacher}': 'المعلم',
              },
              onReset: () => _resetToDefault('daily_followup'),
              isDark: isDark,
            ),
            const SizedBox(height: 20),

            // 2. SECTION: الامتحانات والتقييم
            _buildSectionHeader('الامتحانات والتقييم', Icons.quiz_rounded, isDark),
            const SizedBox(height: 10),
            _buildTemplateCard(
              title: 'رسالة نتيجة الاختبار / الدرجات',
              description: 'تُرسل لولي الأمر بنتيجة الطالب في الاختبار فور رصد الدرجة.',
              controller: _examCtrl,
              variables: const ['{student}', '{exam}', '{mark}', '{total}', '{percent}'],
              variableLabels: const {
                '{student}': 'اسم الطالب',
                '{exam}': 'اسم الامتحان',
                '{mark}': 'درجة الطالب',
                '{total}': 'الدرجة الكلية',
                '{percent}': 'النسبة ٪',
              },
              onReset: () => _resetToDefault('exam'),
              isDark: isDark,
            ),
            const SizedBox(height: 14),
            _buildTemplateCard(
              title: 'رسالة رابط الكويز الإلكتروني السحابي',
              description: 'تُرسل للطلاب ومجموعات الواتساب لمشاركة رابط حل الكويز أونلاين.',
              controller: _onlineQuizCtrl,
              variables: const ['{quiz}', '{group}', '{duration}', '{link}'],
              variableLabels: const {
                '{quiz}': 'اسم الكويز',
                '{group}': 'المجموعة',
                '{duration}': 'المدة (دقائق)',
                '{link}': 'رابط الكويز',
              },
              onReset: () => _resetToDefault('quiz'),
              isDark: isDark,
            ),
            const SizedBox(height: 20),

            // 3. SECTION: الاشتراكات والماليات
            _buildSectionHeader('الاشتراكات والماليات', Icons.account_balance_wallet_rounded, isDark),
            const SizedBox(height: 10),
            _buildTemplateCard(
              title: 'رسالة التذكير بالدفع / المصاريف',
              description: 'تُرسل لتذكير ولي الأمر باشتراك الشهر المستحق أو المتأخر.',
              controller: _paymentCtrl,
              variables: const ['{student}', '{group}', '{month}', '{amount}'],
              variableLabels: const {
                '{student}': 'اسم الطالب',
                '{group}': 'اسم المجموعة',
                '{month}': 'اسم الشهر',
                '{amount}': 'المبلغ المطلوب',
              },
              onReset: () => _resetToDefault('payment'),
              isDark: isDark,
            ),
            const SizedBox(height: 14),
            _buildTemplateCard(
              title: 'إيصال وتأكيد استلام السداد',
              description: 'تُرسل لولي الأمر فور تسجيل دفعة مالية لإثبات استلام المبلغ والمتبقي إن وُجد.',
              controller: _paymentReceiptCtrl,
              variables: const ['{student}', '{group}', '{month}', '{paid}', '{remaining}'],
              variableLabels: const {
                '{student}': 'اسم الطالب',
                '{group}': 'اسم المجموعة',
                '{month}': 'اسم الشهر',
                '{paid}': 'المبلغ المسدد',
                '{remaining}': 'المبلغ المتبقي',
              },
              onReset: () => _resetToDefault('receipt'),
              isDark: isDark,
            ),
            const SizedBox(height: 20),

            // 4. SECTION: التواصل والإشعارات العامة
            _buildSectionHeader('التواصل والإشعارات العامة', Icons.campaign_rounded, isDark),
            const SizedBox(height: 10),
            _buildTemplateCard(
              title: 'رسالة إلغاء الحصة والموعد البديل',
              description: 'تُرسل لمجموعة الطلاب أو أولياء الأمور عند إلغاء حصة وتحديد الموعد التعويضي.',
              controller: _cancelSessionCtrl,
              variables: const ['{group}', '{date}', '{compensation}', '{reason}'],
              variableLabels: const {
                '{group}': 'اسم المجموعة',
                '{date}': 'تاريخ الحصة',
                '{compensation}': 'الموعد البديل',
                '{reason}': 'السبب',
              },
              onReset: () => _resetToDefault('cancel'),
              isDark: isDark,
            ),
            const SizedBox(height: 14),
            _buildTemplateCard(
              title: 'رسالة الترحيب بالطالب الجديد',
              description: 'تُرسل للطالب أو ولي الأمر عند انضمامه لمجموعة دراسية جديدة.',
              controller: _welcomeCtrl,
              variables: const ['{student}', '{group}', '{teacher}'],
              variableLabels: const {
                '{student}': 'اسم الطالب',
                '{group}': 'اسم المجموعة',
                '{teacher}': 'اسم الأستاذ',
              },
              onReset: () => _resetToDefault('welcome'),
              isDark: isDark,
            ),
            const SizedBox(height: 14),
            _buildTemplateCard(
              title: 'رسالة الملاحظات والمتابعة الفردية',
              description: 'تُرسل لولي الأمر لمشاركة ملاحظة أو تقييم سلوكي أو دراسي خاص بالطالب.',
              controller: _generalNoteCtrl,
              variables: const ['{student}', '{note}'],
              variableLabels: const {
                '{student}': 'اسم الطالب',
                '{note}': 'نص الملاحظة',
              },
              onReset: () => _resetToDefault('note'),
              isDark: isDark,
            ),
            const SizedBox(height: 24),
            AppButton(
              label: 'حفظ جميع القوالب التسعة',
              onPressed: () => _save(prov),
              icon: Icons.check_circle_rounded,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon, bool isDark) {
    return Row(
      children: [
        Icon(icon, size: 18, color: isDark ? AppColors.darkPrimary : AppColors.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.changa(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: isDark ? AppColors.darkText : AppColors.lightInk,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.auto_awesome_rounded, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'المتغيرات الذكية في القوالب (9 قوالب متكاملة)',
                  style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 14, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                ),
                const SizedBox(height: 4),
                Text(
                  'اضغط على أي زر متغير لإدراجه في نص الرسالة، وسيتم تعويضه تلقائياً ببيانات الطالب والمجموعة الفعلية عند الإرسال.',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    height: 1.4,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplateCard({
    required String title,
    required String description,
    required TextEditingController controller,
    required List<String> variables,
    required Map<String, String> variableLabels,
    required VoidCallback onReset,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.changa(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: isDark ? AppColors.darkText : AppColors.ink,
                  ),
                ),
              ),
              AppScaleButton(
                onTap: onReset,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white10 : Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.refresh_rounded, size: 14, color: isDark ? AppColors.darkMuted : AppColors.muted),
                      const SizedBox(width: 4),
                      Text(
                        'استعادة الافتراضي',
                        style: GoogleFonts.alexandria(
                          fontSize: 11,
                          color: isDark ? AppColors.darkMuted : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: GoogleFonts.alexandria(
              fontSize: 11.5,
              color: isDark ? AppColors.darkMuted : AppColors.muted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),

          // Chips of Variables
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: variables.map((v) {
              final label = variableLabels[v] ?? v;
              return InkWell(
                onTap: () => _insertVariable(controller, v),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.25),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_rounded, size: 13, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                      const SizedBox(width: 3),
                      Text(
                        label,
                        style: GoogleFonts.alexandria(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkPrimary : AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        v,
                        style: GoogleFonts.firaCode(
                          fontSize: 10,
                          color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),

          // Message Input Field
          TextField(
            controller: controller,
            maxLines: 4,
            style: GoogleFonts.alexandria(fontSize: 13, height: 1.4),
            decoration: InputDecoration(
              filled: true,
              fillColor: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),

          // Live Preview Container
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: isDark ? AppColors.darkBorder : Colors.transparent),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.visibility_outlined, size: 13, color: Color(0xFF25D366)),
                    const SizedBox(width: 5),
                    Text(
                      'معاينة كما ستصل لولي الأمر / الطالب:',
                      style: GoogleFonts.alexandria(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF25D366)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _simulatePreview(controller.text),
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _simulatePreview(String template) {
    if (template.isEmpty) return 'اكتب نص الرسالة أعلاه للمعاينة...';
    return template
        .replaceAll('{student}', 'أحمد مصطفى')
        .replaceAll('{student_name}', 'أحمد مصطفى')
        .replaceAll('{group}', 'مجموعة النخبة (الأحد)')
        .replaceAll('{group_name}', 'مجموعة النخبة (الأحد)')
        .replaceAll('{date}', 'السبت (٢٠٢٦/٠٨/٢٢)')
        .replaceAll('{month}', 'أكتوبر')
        .replaceAll('{amount}', '٢٥٠')
        .replaceAll('{due}', '٢٥٠')
        .replaceAll('{paid}', '٢٠٠')
        .replaceAll('{remaining}', '٥٠')
        .replaceAll('{exam}', 'الشامل الأول')
        .replaceAll('{mark}', '٢٨')
        .replaceAll('{total}', '٣٠')
        .replaceAll('{percent}', '٩٣')
        .replaceAll('{status}', 'حاضر وممتاز')
        .replaceAll('{homework}', 'تم بالكامل')
        .replaceAll('{recitation}', 'ممتاز (١٠ درجات)')
        .replaceAll('{participation}', 'متفاعل جداً')
        .replaceAll('{note}', 'مستوى الطالب متقدم وملتزم')
        .replaceAll('{teacher}', 'محمد علي')
        .replaceAll('{compensation}', 'الموعد البديل: يوم الثلاثاء الساعة ٥:٠٠ م')
        .replaceAll('{reason}', 'عطل طارئ')
        .replaceAll('{quiz}', 'كويز الكيمياء الأسبوعي')
        .replaceAll('{duration}', '١٥')
        .replaceAll('{link}', 'https://tutorly.quiz/share/xyz');
  }
}
