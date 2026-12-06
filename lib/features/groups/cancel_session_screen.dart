import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/contact_helper.dart';
import '../../core/utils/date_helper.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/activity_log_repository.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../settings/settings_provider.dart';

/// صفحة مستقلة وصغيرة لإلغاء الحصة
class CancelSessionScreen extends StatefulWidget {
  final GroupModel group;
  final DateTime? initialDate;

  const CancelSessionScreen({
    super.key,
    required this.group,
    this.initialDate,
  });

  static Future<bool?> show(
    BuildContext context, {
    required GroupModel group,
    DateTime? initialDate,
  }) {
    return Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CancelSessionScreen(
          group: group,
          initialDate: initialDate,
        ),
      ),
    );
  }

  @override
  State<CancelSessionScreen> createState() => _CancelSessionScreenState();
}

class _CancelSessionScreenState extends State<CancelSessionScreen> {
  late DateTime _selectedDate;
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  final StudentRepository _studentRepo = StudentRepository();
  final AttendanceRepository _attendanceRepo = AttendanceRepository();
  final ActivityLogRepository _activityLogRepo = ActivityLogRepository();

  List<StudentModel> _students = [];
  bool _saving = false;
  bool _hasCompensation = false;
  DateTime _compensationDate = DateTime.now().add(const Duration(days: 2));
  TimeOfDay _compensationTime = const TimeOfDay(hour: 17, minute: 0);

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate ?? DateTime.now();
    _updateMessage();
    _loadStudents();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadStudents() async {
    try {
      final list = await _studentRepo.getByGroup(widget.group.id);
      if (mounted) {
        setState(() {
          _students = list;
        });
      }
    } catch (_) {}
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final period = time.period == DayPeriod.am ? 'ص' : 'م';
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute $period';
  }

  void _updateMessage() {
    final dateFormatted = AppDateUtils.formatArabicDate(_selectedDate);
    final reason = _reasonController.text.trim();

    String compText = '';
    if (_hasCompensation) {
      final compDateFormatted = AppDateUtils.formatArabicDate(_compensationDate);
      final compTimeFormatted = _formatTimeOfDay(_compensationTime);
      compText = 'الموعد البديل: يوم $compDateFormatted الساعة: $compTimeFormatted';
    }

    String message;
    try {
      final settings = Provider.of<SettingsProvider>(context, listen: false);
      message = ContactHelper.formatTemplate(
        settings.templateCancelSession,
        groupName: widget.group.name,
        date: dateFormatted,
        compensation: compText,
        reason: reason.isNotEmpty ? 'السبب: $reason' : '',
        teacherName: settings.teacherName,
      );

      if (reason.isNotEmpty &&
          !settings.templateCancelSession.contains('{reason}') &&
          !message.contains(reason)) {
        message = '$message\nالسبب: $reason';
      }
      if (_hasCompensation &&
          !settings.templateCancelSession.contains('{compensation}') &&
          !message.contains(compText)) {
        message = '$message\n$compText';
      }
      message = message.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
    } catch (_) {
      final buffer = StringBuffer();
      buffer.writeln('الحصة اتلغت بتاريخ $dateFormatted لمجموعة (${widget.group.name}).');

      if (reason.isNotEmpty) {
        buffer.writeln('السبب: $reason');
      }

      if (_hasCompensation) {
        buffer.writeln('\n$compText');
      }

      buffer.write('\nنعتذر عن أي إزعاج ونتمنى للجميع دوام التوفيق.');
      message = buffer.toString();
    }

    setState(() {
      _messageController.text = message;
    });
  }

  Future<void> _recordCancelledAttendance() async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
      final reason = _reasonController.text.trim();
      final note = reason.isNotEmpty ? 'الحصة اتلغت: $reason' : 'الحصة اتلغت باعتذار';

      final records = _students.map((s) => AttendanceModel(
        id: AttendanceModel.generateId(s.id, _selectedDate),
        studentId: s.id,
        groupId: widget.group.id,
        date: DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day),
        status: AttendanceStatus.cancelled,
        note: note,
      )).toList();

      await _attendanceRepo.upsertBatch(records);

      await _activityLogRepo.log(
        actionType: 'cancel_session',
        title: 'إلغاء حصة',
        description: 'تم تسجيل إلغاء حصة مجموعة ${widget.group.name} بتاريخ ${DateFormat('yyyy/MM/dd').format(_selectedDate)}',
        entityId: widget.group.id,
        entityType: 'session',
      );

      if (mounted) {
        AppToast.showSuccess(context, 'الحصة اتلغت واتسجلت في سجل الطلاب بنجاح');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'حدث خطأ أثناء التسجيل: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _shareToWhatsApp() async {
    final text = _messageController.text.trim();
    if (widget.group.hasWhatsAppLink) {
      final uri = Uri.parse(widget.group.whatsappLink!);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
    SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'إلغاء حصة ${widget.group.name}',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryCol = theme.colorScheme.primary;

    final dateFormatted = AppDateUtils.formatArabicDate(_selectedDate);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'إلغاء الحصة',
              style: GoogleFonts.changa(fontSize: 16.5, fontWeight: FontWeight.bold),
            ),
            Text(
              widget.group.name,
              style: GoogleFonts.alexandria(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. كارت تاريخ الحصة الملغاة
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF2E1717) : const Color(0xFFFEE2E2),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF3B1818) : const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.event_busy_rounded, color: AppColors.error, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تاريخ الحصة اللي اتلغت',
                          style: GoogleFonts.alexandria(
                            fontSize: 11.5,
                            color: isDark ? AppColors.darkMuted : AppColors.muted,
                          ),
                        ),
                        Text(
                          dateFormatted,
                          style: GoogleFonts.changa(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppScaleButton(
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2035),
                        locale: const Locale('ar'),
                      );
                      if (picked != null) {
                        setState(() => _selectedDate = picked);
                        _updateMessage();
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E2922) : const Color(0xFFEDF3EF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.edit_calendar_rounded, size: 14, color: primaryCol),
                          const SizedBox(width: 4),
                          Text(
                            'تغيير',
                            style: GoogleFonts.alexandria(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: primaryCol,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 2. كارت سبب الإلغاء (اختياري)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF26362D) : const Color(0xFFDCE5E0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.notes_rounded, size: 16, color: primaryCol),
                      const SizedBox(width: 6),
                      Text(
                        'سبب الإلغاء (اختياري)',
                        style: GoogleFonts.changa(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _reasonController,
                    onChanged: (_) => _updateMessage(),
                    textDirection: TextDirection.rtl,
                    style: GoogleFonts.alexandria(fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'اكتب سبب الإلغاء هنا... (سيتضمن تلقائياً في الرسالة والسجل)',
                      hintStyle: GoogleFonts.alexandria(
                        fontSize: 12,
                        color: isDark ? const Color(0xFF9AA39C) : const Color(0xFF64748B),
                      ),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: primaryCol, width: 1.4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3. كارت الحصة البديلة (اختياري)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF26362D) : const Color(0xFFDCE5E0),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.update_rounded, size: 18, color: primaryCol),
                          const SizedBox(width: 8),
                          Text(
                            'تحديد موعد بديل للحصة (اختياري)',
                            style: GoogleFonts.changa(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                      Switch.adaptive(
                        value: _hasCompensation,
                        activeTrackColor: primaryCol,
                        onChanged: (val) {
                          setState(() => _hasCompensation = val);
                          _updateMessage();
                        },
                      ),
                    ],
                  ),
                  if (_hasCompensation) ...[
                    const Divider(height: 16),
                    Row(
                      children: [
                        // التاريخ البديل
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: _compensationDate,
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(const Duration(days: 60)),
                                locale: const Locale('ar'),
                              );
                              if (picked != null) {
                                setState(() => _compensationDate = picked);
                                _updateMessage();
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.calendar_today_rounded, size: 14, color: primaryCol),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      DateFormat('yyyy/MM/dd').format(_compensationDate),
                                      style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // الوقت البديل
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: _compensationTime,
                              );
                              if (picked != null) {
                                setState(() => _compensationTime = picked);
                                _updateMessage();
                              }
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.access_time_rounded, size: 14, color: primaryCol),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _formatTimeOfDay(_compensationTime),
                                      style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 4. كارت نص الرسالة الجاهزة
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF26362D) : const Color(0xFFDCE5E0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.chat_bubble_outline_rounded, size: 16, color: primaryCol),
                          const SizedBox(width: 6),
                          Text(
                            'نص الرسالة التلقائية',
                            style: GoogleFonts.changa(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        tooltip: 'نسخ الرسالة',
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _messageController.text));
                          AppToast.showSuccess(context, 'تم نسخ الرسالة إلى الحافظة');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _messageController,
                    maxLines: 5,
                    textDirection: TextDirection.rtl,
                    style: GoogleFonts.alexandria(fontSize: 12.5, height: 1.5),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA),
                      contentPadding: const EdgeInsets.all(12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 5. الأزرار الرئيسية
            Row(
              children: [
                // تسجيل في السجل
                Expanded(
                  flex: 3,
                  child: AppScaleButton(
                    onTap: _saving ? null : _recordCancelledAttendance,
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.error.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                                const SizedBox(width: 6),
                                Text(
                                  'تسجيل الإلغاء في السجل',
                                  style: GoogleFonts.changa(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // مشاركة واتساب
                Expanded(
                  flex: 2,
                  child: AppScaleButton(
                    onTap: _shareToWhatsApp,
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFF25D366),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF25D366).withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.share_rounded, color: Colors.white, size: 18),
                          const SizedBox(width: 5),
                          Text(
                            'مشاركة واتساب',
                            style: GoogleFonts.changa(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
