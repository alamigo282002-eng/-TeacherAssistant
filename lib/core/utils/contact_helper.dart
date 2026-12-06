import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/student_model.dart';
import '../../features/settings/settings_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import 'arabic_numbers.dart';

import 'package:intl/intl.dart';
import 'date_helper.dart';

class ContactHelper {
  /// Format a template string replacing placeholders with real values
  static String formatTemplate(
    String template, {
    String? studentName,
    String? groupName,
    String? teacherName,
    String? date,
    String? month,
    String? amount,
    String? paid,
    String? remaining,
    String? note,
    String? mark,
    String? total,
    String? percent,
    String? examName,
    String? compensation,
    String? reason,
    String? status,
    String? homework,
    String? recitation,
    String? participation,
    String? exam,
    String? quizTitle,
    String? duration,
    String? link,
  }) {
    var res = template;
    if (studentName != null) {
      res = res.replaceAll('{student}', studentName).replaceAll('{student_name}', studentName);
    }
    if (groupName != null) {
      res = res.replaceAll('{group}', groupName).replaceAll('{group_name}', groupName);
    }
    if (teacherName != null) {
      res = res.replaceAll('{teacher}', teacherName).replaceAll('{teacher_name}', teacherName);
    }
    if (date != null) {
      res = res.replaceAll('{date}', date);
    }
    if (month != null) {
      res = res.replaceAll('{month}', month);
    }
    if (amount != null) {
      res = res.replaceAll('{amount}', amount).replaceAll('{due}', amount);
    }
    if (paid != null) {
      res = res.replaceAll('{paid}', paid);
    }
    if (remaining != null) {
      res = res.replaceAll('{remaining}', remaining);
    } else if (amount != null) {
      res = res.replaceAll('{remaining}', amount);
    }
    if (note != null) {
      res = res.replaceAll('{note}', note);
    }
    if (mark != null) {
      res = res.replaceAll('{mark}', mark);
    }
    if (total != null) {
      res = res.replaceAll('{total}', total);
    }
    if (percent != null) {
      res = res.replaceAll('{percent}', percent);
    }
    if (examName != null) {
      res = res.replaceAll('{exam}', examName);
    }
    if (compensation != null) {
      res = res.replaceAll('{compensation}', compensation);
    }
    if (reason != null) {
      res = res.replaceAll('{reason}', reason);
    }
    if (status != null) {
      res = res.replaceAll('{status}', status);
    }
    if (homework != null) {
      res = res.replaceAll('{homework}', homework);
    }
    if (recitation != null) {
      res = res.replaceAll('{recitation}', recitation);
    }
    if (participation != null) {
      res = res.replaceAll('{participation}', participation);
    }
    if (exam != null) {
      res = res.replaceAll('{exam}', exam);
    }
    if (quizTitle != null) {
      res = res.replaceAll('{quiz}', quizTitle);
    }
    if (duration != null) {
      res = res.replaceAll('{duration}', duration);
    }
    if (link != null) {
      res = res.replaceAll('{link}', link);
    }
    return res;
  }

  static Future<void> makeCall(String phone) async {
    if (phone.isEmpty) return;
    final uri = Uri.parse('tel:$phone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  static Future<void> openWhatsApp(String phone, {String text = ''}) async {
    if (phone.isEmpty) return;
    var cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.startsWith('0')) {
      cleanPhone = '2$cleanPhone';
    }
    final encoded = Uri.encodeComponent(text);
    final uri = Uri.parse('https://wa.me/$cleanPhone?text=$encoded');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  static void executeContact(String phone, bool isWhatsApp, {String? text}) {
    if (isWhatsApp) {
      openWhatsApp(phone, text: text ?? '');
    } else {
      makeCall(phone);
    }
  }

  /// Show quick template picker for WhatsApp communication with parents
  static void showWhatsAppTemplateSheet(
    BuildContext context,
    StudentModel student, {
    String? groupName,
    double? dueAmount,
  }) {
    final hasStudentPhone = student.phone.isNotEmpty;
    final hasParentPhone = student.parentPhone.isNotEmpty;

    if (!hasStudentPhone && !hasParentPhone) {
      AppToast.showWarning(
        context,
        'لا توجد أرقام مسجلة للطالب أو ولي أمره',
        belowAppBar: true,
      );
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final settings = context.read<SettingsProvider>();
    final todayStr = DateFormat('yyyy/MM/dd').format(DateTime.now());
    final currentMonthStr = AppDateUtils.arabicMonth(DateTime.now().month);
    final effectiveGroup = groupName ?? 'المجموعة';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: EdgeInsets.only(
            left: 20, right: 20, top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF25D366).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.forum_rounded, color: Color(0xFF25D366), size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تواصل واتساب مع ولي أمر ${student.name}',
                          style: GoogleFonts.changa(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'اختر قالب الرسالة أو أرسل رسالة مخصصة',
                          style: GoogleFonts.alexandria(fontSize: 12, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),

              // 1. Absence
              _buildTemplateOption(
                ctx,
                icon: Icons.event_busy_rounded,
                color: AppColors.red,
                title: 'إبلاغ بغياب اليوم',
                subtitle: 'إشعار فوري لولي الأمر بغياب الطالب عن الحصة',
                onTap: () {
                  Navigator.pop(ctx);
                  final msg = formatTemplate(
                    settings.templateAbsence,
                    studentName: student.name,
                    groupName: effectiveGroup,
                    date: ArabicNumbers.convert(todayStr),
                  );
                  _confirmAndSendWhatsApp(context, student, msg);
                },
              ),

              // 2. Payment reminder
              _buildTemplateOption(
                ctx,
                icon: Icons.payments_outlined,
                color: const Color(0xFFD97706),
                title: 'تذكير بالمصروفات / القسط',
                subtitle: 'تذكير باشتراك شهر $currentMonthStr',
                onTap: () {
                  Navigator.pop(ctx);
                  final msg = formatTemplate(
                    settings.templatePayment,
                    studentName: student.name,
                    groupName: effectiveGroup,
                    month: currentMonthStr,
                    amount: dueAmount != null ? ArabicNumbers.convert(dueAmount.toInt()) : '',
                  );
                  _confirmAndSendWhatsApp(context, student, msg);
                },
              ),

              // 3. Payment receipt
              _buildTemplateOption(
                ctx,
                icon: Icons.receipt_long_rounded,
                color: const Color(0xFF10B981),
                title: 'إشعار تأكيد استلام سداد',
                subtitle: 'إرسال إيصال باستلام المصاريف أو دفعة مالية',
                onTap: () {
                  Navigator.pop(ctx);
                  final msg = formatTemplate(
                    settings.templatePaymentReceipt,
                    studentName: student.name,
                    groupName: effectiveGroup,
                    month: currentMonthStr,
                    paid: dueAmount != null && dueAmount > 0 ? ArabicNumbers.convert(dueAmount.toInt()) : '',
                    remaining: '0',
                    amount: dueAmount != null && dueAmount > 0 ? ArabicNumbers.convert(dueAmount.toInt()) : '',
                  );
                  _confirmAndSendWhatsApp(context, student, msg);
                },
              ),

              // 3. Behavioral or academic note
              _buildTemplateOption(
                ctx,
                icon: Icons.edit_note_rounded,
                color: const Color(0xFF0284C7),
                title: 'ملاحظة سلوكية أو تحصيلية',
                subtitle: 'إرسال تقييم أو ملاحظة للمعلم بخصوص مستوى الطالب',
                onTap: () {
                  Navigator.pop(ctx);
                  _promptNoteAndSend(context, student, effectiveGroup, settings);
                },
              ),

              // 4. Welcome message
              _buildTemplateOption(
                ctx,
                icon: Icons.celebration_rounded,
                color: const Color(0xFF16A34A),
                title: 'رسالة ترحيب بالطالب الجديد',
                subtitle: 'ترحيب بالانضمام للمجموعة وبدء الدراسة',
                onTap: () {
                  Navigator.pop(ctx);
                  final msg = formatTemplate(
                    settings.templateWelcome,
                    studentName: student.name,
                    groupName: effectiveGroup,
                    teacherName: settings.teacherName,
                  );
                  _confirmAndSendWhatsApp(context, student, msg);
                },
              ),

              // 5. Custom direct chat
              _buildTemplateOption(
                ctx,
                icon: Icons.chat_rounded,
                color: const Color(0xFF25D366),
                title: 'رسالة مخصصة أو محادثة مباشرة',
                subtitle: 'فتح المحادثة مباشرة أو كتابة رسالة حرة',
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmAndSendWhatsApp(context, student, 'السلام عليكم ورحمة الله، بخصوص الطالب ${student.name}');
                },
              ),
            ],
          ),
        );
      },
    );
  }

  static Widget _buildTemplateOption(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.changa(
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkText : AppColors.ink,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.alexandria(
                      fontSize: 11,
                      color: isDark ? AppColors.darkMuted : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 13, color: isDark ? AppColors.darkMuted : AppColors.muted),
          ],
        ),
      ),
    );
  }

  static void _promptNoteAndSend(
    BuildContext context,
    StudentModel student,
    String groupName,
    SettingsProvider settings,
  ) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('إرسال ملاحظة لولي الأمر', style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('اكتب نص الملاحظة السلوكية أو التحصيلية:', style: GoogleFonts.alexandria(fontSize: 13)),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 3,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'مثال: ممتاز جداً وتفاعل رائع في الحصة اليوم...',
                hintStyle: GoogleFonts.alexandria(fontSize: 12, color: AppColors.muted),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: Text('إلغاء', style: GoogleFonts.alexandria()),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dCtx);
              final note = ctrl.text.trim();
              if (note.isEmpty) return;
              final msg = formatTemplate(
                settings.templateGeneralNote,
                studentName: student.name,
                groupName: groupName,
                note: note,
              );
              _confirmAndSendWhatsApp(context, student, msg);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: const Color(0xFF02120B),
            ),
            child: Text('معاينة وإرسال', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  static void _confirmAndSendWhatsApp(
    BuildContext context,
    StudentModel student,
    String initialMessage,
  ) {
    final ctrl = TextEditingController(text: initialMessage);
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.forum_rounded, color: Color(0xFF25D366), size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'معاينة رسالة الواتساب',
                style: GoogleFonts.changa(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'يمكنك مراجعة أو تعديل نص الرسالة قبل الإرسال:',
              style: GoogleFonts.alexandria(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 4,
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: Text('إلغاء', style: GoogleFonts.alexandria()),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(dCtx);
              showContactOptions(
                context,
                student,
                isWhatsApp: true,
                whatsappText: ctrl.text.trim(),
              );
            },
            icon: const Icon(Icons.send_rounded, size: 16),
            label: Text('إرسال عبر واتساب', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: const Color(0xFF02120B),
            ),
          ),
        ],
      ),
    );
  }

  static void showContactOptions(
    BuildContext context,
    StudentModel student, {
    required bool isWhatsApp,
    String? whatsappText,
  }) {
    final hasStudentPhone = student.phone.isNotEmpty;
    final hasParentPhone = student.parentPhone.isNotEmpty;

    if (!hasStudentPhone && !hasParentPhone) {
      AppToast.showWarning(
        context,
        'لا توجد أرقام مسجلة للطالب',
        belowAppBar: true,
      );
      return;
    }

    if (hasStudentPhone && !hasParentPhone) {
      executeContact(student.phone, isWhatsApp, text: whatsappText);
      return;
    }

    if (!hasStudentPhone && hasParentPhone) {
      executeContact(student.parentPhone, isWhatsApp, text: whatsappText);
      return;
    }

    // Both exist, check settings
    final settings = context.read<SettingsProvider>();
    final method = settings.defaultContactMethod;

    if (method == 'student') {
      executeContact(student.phone, isWhatsApp, text: whatsappText);
      return;
    } else if (method == 'parent') {
      executeContact(student.parentPhone, isWhatsApp, text: whatsappText);
      return;
    }

    // method == 'ask' -> Show Bottom Sheet
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isWhatsApp ? 'تواصل عبر واتساب' : 'إجراء مكالمة',
              style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                executeContact(student.phone, isWhatsApp, text: whatsappText);
              },
              icon: Icon(isWhatsApp ? Icons.forum_rounded : Icons.phone),
              label: Text('الطالب: ${ArabicNumbers.convert(student.phone)}', style: GoogleFonts.alexandria()),
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.darkPrimary
                    : AppColors.primary,
                foregroundColor: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.darkOnPrimary
                    : Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                executeContact(student.parentPhone, isWhatsApp, text: whatsappText);
              },
              icon: Icon(isWhatsApp ? Icons.forum_rounded : Icons.phone),
              label: Text('ولي الأمر: ${ArabicNumbers.convert(student.parentPhone)}', style: GoogleFonts.alexandria()),
              style: ElevatedButton.styleFrom(
                backgroundColor: isWhatsApp ? const Color(0xFF25D366) : AppColors.orange,
                foregroundColor: isWhatsApp ? const Color(0xFF02120B) : Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'يمكنك تغيير خيار التواصل الافتراضي من الإعدادات',
              style: GoogleFonts.alexandria(fontSize: 11, color: AppColors.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

