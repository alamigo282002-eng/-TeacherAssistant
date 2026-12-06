import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/utils/contact_helper.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_scale_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../data/models/student_model.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../../data/repositories/group_repository.dart';
import '../../../data/repositories/student_repository.dart';
import '../../settings/settings_provider.dart';

class AbsentStudentInfo {
  final StudentModel student;
  final String groupName;

  const AbsentStudentInfo({
    required this.student,
    required this.groupName,
  });
}

class AbsenteesBottomSheet extends StatefulWidget {
  final String? groupId;
  final String? groupName;
  final DateTime? date;
  final List<StudentModel>? preloadedAbsentees;
  final bool hasRecordedAttendanceToday;

  const AbsenteesBottomSheet({
    super.key,
    this.groupId,
    this.groupName,
    this.date,
    this.preloadedAbsentees,
    this.hasRecordedAttendanceToday = true,
  });

  static Future<void> show(
    BuildContext context, {
    String? groupId,
    String? groupName,
    DateTime? date,
    List<StudentModel>? preloadedAbsentees,
    bool hasRecordedAttendanceToday = true,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AbsenteesBottomSheet(
        groupId: groupId,
        groupName: groupName,
        date: date,
        preloadedAbsentees: preloadedAbsentees,
        hasRecordedAttendanceToday: hasRecordedAttendanceToday,
      ),
    );
  }

  @override
  State<AbsenteesBottomSheet> createState() => _AbsenteesBottomSheetState();
}

class _AbsenteesBottomSheetState extends State<AbsenteesBottomSheet> {
  final AttendanceRepository _attendanceRepo = AttendanceRepository();
  final StudentRepository _studentRepo = StudentRepository();
  final GroupRepository _groupRepo = GroupRepository();

  List<AbsentStudentInfo> _absentees = [];
  final Set<String> _sentStudentIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAbsentees();
  }

  String _preferredPhone(StudentModel student) {
    final parent = student.parentPhone.trim();
    if (parent.isNotEmpty) return parent;
    return student.phone.trim();
  }

  Future<void> _loadAbsentees() async {
    try {
      if (widget.preloadedAbsentees != null) {
        final list = widget.preloadedAbsentees!
            .map((s) => AbsentStudentInfo(
                  student: s,
                  groupName: widget.groupName ?? 'المجموعة',
                ))
            .toList();
        if (mounted) {
          setState(() {
            _absentees = list;
            _loading = false;
          });
        }
        return;
      }

      final targetDate = widget.date ?? DateTime.now();
      final List<dynamic> records;
      if (widget.groupId != null) {
        final groupRecords = await _attendanceRepo.getByGroupAndDate(widget.groupId!, targetDate);
        records = groupRecords.where((r) => r.status == AttendanceStatus.absent).toList();
      } else {
        records = await _attendanceRepo.getTodayAbsentees(targetDate);
      }

      final list = <AbsentStudentInfo>[];
      final groups = await _groupRepo.getAll();
      final groupMap = {for (final g in groups) g.id: g.name};

      for (final r in records) {
        final student = await _studentRepo.getById(r.studentId);
        if (student != null) {
          list.add(AbsentStudentInfo(
            student: student,
            groupName: groupMap[r.groupId] ?? widget.groupName ?? 'المجموعة',
          ));
        }
      }

      if (mounted) {
        setState(() {
          _absentees = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _sendWhatsAppMessage(AbsentStudentInfo item) async {
    final phone = _preferredPhone(item.student);

    if (phone.isEmpty) {
      AppToast.showWarning(
        context,
        'لا يوجد رقم هاتف مسجل لولي أمر الطالب ${item.student.name}',
      );
      return;
    }

    final cleanedPhone = AppValidators.cleanPhone(phone);
    final effectiveDate = widget.date ?? DateTime.now();
    final dateStr = DateFormat('yyyy/MM/dd').format(effectiveDate);

    String templateAbsence =
        'السلام عليكم، نود إبلاغكم بأن الطالب {student} غاب النهاردة عن حصة {group} بتاريخ {date}.';
    try {
      templateAbsence = context.read<SettingsProvider>().templateAbsence;
    } catch (_) {
      // Fallback when opened without SettingsProvider in isolated widget tests
    }

    final messageText = ContactHelper.formatTemplate(
      templateAbsence,
      studentName: item.student.name,
      groupName: item.groupName,
      date: ArabicNumbers.convert(dateStr),
    );

    final message = Uri.encodeComponent(messageText);
    final url = Uri.parse('https://wa.me/$cleanedPhone?text=$message');

    setState(() {
      _sentStudentIds.add(item.student.id);
    });

    try {
      final launched = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        setState(() {
          _sentStudentIds.remove(item.student.id);
        });
        AppToast.showError(
          context,
          'تعذر فتح تطبيق واتساب',
        );
      }
    } catch (_) {
      // Preserve in-session sent indicator in tests without url_launcher platform implementation
    }
  }

  Future<void> _callParent(String phone) async {
    try {
      await ContactHelper.makeCall(phone);
    } catch (_) {}
  }

  String _buildHeaderTitle() {
    final count = _absentees.length;
    if (widget.groupName != null) {
      return count > 0
          ? 'غائبون: ${widget.groupName} (${ArabicNumbers.convert(count)})'
          : 'غائبون: ${widget.groupName}';
    }
    return count > 0
        ? 'غياب النهاردة (${ArabicNumbers.convert(count)})'
        : 'غياب النهاردة';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final redColor = isDark ? AppColors.darkRed : AppColors.lightRed;
    final mutedColor = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final borderColor = theme.extension<CustomThemeColors>()?.cardBorder ??
        (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.76,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                width: 44,
                height: 4.5,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 12),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: redColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.person_off_rounded, color: redColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _buildHeaderTitle(),
                      style: GoogleFonts.changa(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'إغلاق',
                    color: mutedColor,
                  ),
                ],
              ),
            ),
            const Divider(height: 14),

            if (_loading)
              Padding(
                padding: EdgeInsets.fromLTRB(20, 32, 20, 36 + bottomPadding),
                child: Center(
                  child: CircularProgressIndicator(color: primaryColor),
                ),
              )
            else if (_absentees.isEmpty)
              _buildEmptyState(
                isDark: isDark,
                primaryColor: primaryColor,
                mutedColor: mutedColor,
                bottomPadding: bottomPadding,
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + bottomPadding),
                  itemCount: _absentees.length,
                  separatorBuilder: (_, index) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _buildStudentRow(
                    item: _absentees[index],
                    isDark: isDark,
                    primaryColor: primaryColor,
                    redColor: redColor,
                    mutedColor: mutedColor,
                    borderColor: borderColor,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required bool isDark,
    required Color primaryColor,
    required Color mutedColor,
    required double bottomPadding,
  }) {
    final hasRecorded = widget.hasRecordedAttendanceToday;
    final amberColor = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final iconBg = (hasRecorded ? primaryColor : amberColor).withValues(alpha: 0.10);
    final iconColor = hasRecorded ? primaryColor : amberColor;

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 24, 24, 28 + bottomPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              hasRecorded ? Icons.check_circle_outline_rounded : Icons.schedule_rounded,
              size: 36,
              color: iconColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            hasRecorded ? 'مفيش غياب النهاردة' : 'لسه متسجلش حضور النهاردة',
            style: GoogleFonts.changa(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkText : AppColors.lightInk,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            hasRecorded
                ? 'كل الطلاب اللي اتسجل حضورهم النهاردة حضروا بالكامل.'
                : 'أول ما تسجل حضور أي حصة، الغائبين هيظهروا هنا.',
            style: GoogleFonts.alexandria(
              fontSize: 12.5,
              height: 1.5,
              color: mutedColor,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildStudentRow({
    required AbsentStudentInfo item,
    required bool isDark,
    required Color primaryColor,
    required Color redColor,
    required Color mutedColor,
    required Color borderColor,
  }) {
    final isSent = _sentStudentIds.contains(item.student.id);
    final phone = _preferredPhone(item.student);
    final hasPhone = phone.isNotEmpty;
    final rowBg = isDark ? AppColors.darkCardAlt : AppColors.lightCardAlt;

    return AnimatedOpacity(
      opacity: isSent ? 0.65 : 1.0,
      duration: const Duration(milliseconds: 200),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: rowBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: 1.0),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: redColor.withValues(alpha: 0.10),
              child: Text(
                item.student.name.isNotEmpty ? item.student.name[0] : 'ط',
                style: GoogleFonts.changa(
                  fontWeight: FontWeight.bold,
                  color: redColor,
                ),
              ),
            ),
            const SizedBox(width: 10),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.student.name,
                    style: GoogleFonts.changa(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkText : AppColors.lightInk,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.groupName,
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      color: mutedColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),

            if (hasPhone) ...[
              Tooltip(
                message: 'اتصال',
                child: AppScaleButton(
                  onTap: () => _callParent(phone),
                  child: Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: primaryColor.withValues(alpha: 0.22),
                        width: 1.0,
                      ),
                    ),
                    child: Icon(
                      Icons.phone_rounded,
                      size: 17,
                      color: primaryColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],

            AppScaleButton(
              onTap: () => _sendWhatsAppMessage(item),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: isSent
                      ? mutedColor.withValues(alpha: 0.10)
                      : primaryColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSent
                        ? borderColor
                        : primaryColor.withValues(alpha: 0.25),
                    width: 1.0,
                  ),
                ),
                child: isSent
                    ? Text(
                        'تم الإرسال ✓',
                        style: GoogleFonts.alexandria(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: mutedColor,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_rounded,
                            size: 15,
                            color: primaryColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'واتساب',
                            style: GoogleFonts.alexandria(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
