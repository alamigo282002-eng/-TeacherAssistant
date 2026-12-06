import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/utils/contact_helper.dart';
import '../../../core/widgets/app_animations.dart';
import '../../../core/widgets/app_scale_button.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/shared_widgets.dart';
import '../../../data/models/group_model.dart';
import '../../settings/settings_provider.dart';
import '../attendance_provider.dart';

enum _TileTone { positive, warning, negative, neutral }

class DailyStudentFollowupCard extends StatelessWidget {
  final int index;
  final AttendanceEntry entry;
  final GroupModel group;
  final DateTime sessionDate;
  final VoidCallback onToggleStatus;
  final ValueChanged<AttendanceStatus>? onSelectStatus;
  final VoidCallback onCycleHomework;
  final VoidCallback onCycleRecitation;
  final ValueChanged<double?>? onSetRecitationPoints;
  final VoidCallback onCycleParticipation;
  final Function(String note) onSetNote;
  final Future<int> Function() onAddPoint;
  final int recentAbsenceCount;

  const DailyStudentFollowupCard({
    super.key,
    required this.index,
    required this.entry,
    required this.group,
    required this.sessionDate,
    required this.onToggleStatus,
    this.onSelectStatus,
    required this.onCycleHomework,
    required this.onCycleRecitation,
    this.onSetRecitationPoints,
    required this.onCycleParticipation,
    required this.onSetNote,
    required this.onAddPoint,
    this.recentAbsenceCount = 0,
  });

  void _handleStatusToggle() {
    if (entry.status == AttendanceStatus.present) {
      HapticFeedback.heavyImpact(); // Transition to absent
    } else {
      HapticFeedback.lightImpact(); // Transition to present
    }
    onToggleStatus();
  }

  void _showStatusSelectionSheet(BuildContext context) {
    HapticFeedback.mediumImpact();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.border,
            width: 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'تعديل حالة حضور: ${entry.student.name}',
              style: GoogleFonts.changa(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : AppColors.ink,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'اختر الحالة لتحديث السجل الحالي مباشرة دون تكرار',
              style: GoogleFonts.alexandria(
                fontSize: 12,
                color: isDark ? AppColors.darkMuted : AppColors.muted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            _buildStatusOption(
              context,
              label: 'حاضر',
              status: AttendanceStatus.present,
              icon: Icons.check_circle_outline_rounded,
              tone: _TileTone.positive,
              isDark: isDark,
            ),
            const SizedBox(height: 10),
            _buildStatusOption(
              context,
              label: 'غائب',
              status: AttendanceStatus.absent,
              icon: Icons.cancel_outlined,
              tone: _TileTone.negative,
              isDark: isDark,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusOption(
    BuildContext context, {
    required String label,
    required AttendanceStatus status,
    required IconData icon,
    required _TileTone tone,
    required bool isDark,
  }) {
    final isSelected = entry.status == status;
    final palette = _resolveTileColors(context, tone, isDark);
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    return AppScaleButton(
      onTap: () {
        Navigator.pop(context);
        if (onSelectStatus != null) {
          onSelectStatus!(status);
        } else if (entry.status != status) {
          onToggleStatus();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? palette.bg
              : (isDark ? AppColors.darkSurface : Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? palette.border : cardBorder,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: palette.text, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.alexandria(
                  fontSize: 13.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  color: palette.text,
                ),
              ),
            ),
            if (isSelected)
              Icon(Icons.check_rounded, color: palette.text, size: 18),
          ],
        ),
      ),
    );
  }

  void _sendWhatsAppDailyReport(BuildContext context) async {
    final student = entry.student;
    final parentPhone = student.parentPhone.trim().isNotEmpty
        ? student.parentPhone.trim()
        : student.phone.trim();

    if (parentPhone.isEmpty) {
      AppToast.showWarning(context, 'لا يوجد رقم هاتف مسجل للطالب أو ولي أمره');
      return;
    }

    final dateStr = DateFormat('yyyy/MM/dd').format(sessionDate);
    const dayNames = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
    final dayName = dayNames[sessionDate.weekday - 1];

    // Status text
    String statusStr = 'حاضر';
    if (entry.status == AttendanceStatus.absent) {
      statusStr = 'غائب';
    } else if (entry.status == AttendanceStatus.cancelled) {
      statusStr = 'حصة ملغاة';
    }

    // Homework text
    String hwStr = 'غير مسجل';
    if (entry.homeworkStatus == 'done' || entry.homeworkDone) {
      hwStr = 'تم بالكامل ومتقن';
    } else if (entry.homeworkStatus == 'partial') {
      hwStr = 'تم جزئياً (ناقص)';
    } else if (entry.homeworkStatus == 'notDone') {
      hwStr = 'لم يتم تسليمه';
    }

    // Recitation text
    String recStr = entry.recitationRating != 'none' ? entry.recitationRating : 'لم يتم التسميع';
    if (entry.recitationPoints != null) {
      recStr += ' (${ArabicNumbers.convert(entry.recitationPoints!)} درجة)';
    }

    // Participation text
    String partStr = 'عادي';
    if (entry.participation == 'active') {
      partStr = 'ممتاز ومتفاعل جداً';
    } else if (entry.participation == 'inactive') {
      partStr = 'يحتاج إلى مزيد من التركيز والمشاركة';
    }

    final examLine = entry.examScore != null
        ? '\n• نتيجة اختبار اليوم: ${ArabicNumbers.convert(entry.examScore!)} درجة'
        : '';
    final noteLine = entry.note.isNotEmpty
        ? '\n• ملاحظة المعلم: ${entry.note}'
        : '';

    final settings = context.read<SettingsProvider>();
    final message = ContactHelper.formatTemplate(
      settings.templateDailyFollowup,
      studentName: student.name,
      groupName: group.name,
      date: '$dayName ($dateStr)',
      status: statusStr,
      homework: hwStr,
      recitation: recStr,
      participation: partStr,
      exam: examLine,
      note: noteLine,
      teacherName: settings.teacherName.isNotEmpty ? settings.teacherName : 'المعلم',
    );

    await ContactHelper.openWhatsApp(parentPhone, text: message);
  }

  void _showNoteDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _StudentNoteDialog(
        studentName: entry.student.name,
        initialNote: entry.note,
        onSave: onSetNote,
      ),
    );
  }

  ({Color bg, Color border, Color text}) _resolveTileColors(
    BuildContext context,
    _TileTone tone,
    bool isDark,
  ) {
    final primaryCol = Theme.of(context).colorScheme.primary;
    final warnColor = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final negColor = isDark ? AppColors.darkRed : AppColors.lightRed;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    return switch (tone) {
      _TileTone.positive => (
          bg: primaryCol.withValues(alpha: isDark ? 0.14 : 0.10),
          border: primaryCol.withValues(alpha: isDark ? 0.30 : 0.25),
          text: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
        ),
      _TileTone.warning => (
          bg: warnColor.withValues(alpha: isDark ? 0.14 : 0.10),
          border: warnColor.withValues(alpha: isDark ? 0.30 : 0.25),
          text: isDark ? AppColors.darkOrange : const Color(0xFF92400E),
        ),
      _TileTone.negative => (
          bg: negColor.withValues(alpha: isDark ? 0.14 : 0.10),
          border: negColor.withValues(alpha: isDark ? 0.30 : 0.25),
          text: isDark ? AppColors.darkRed : const Color(0xFFB43222),
        ),
      _TileTone.neutral => (
          bg: isDark
              ? AppColors.darkSurface
              : Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.65),
          border: cardBorder,
          text: isDark ? AppColors.darkMuted : AppColors.lightMuted,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = theme.cardColor;
    final primaryColor = theme.colorScheme.primary;
    final errorColor = isDark ? AppColors.darkRed : AppColors.lightRed;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final isAbsent = entry.status == AttendanceStatus.absent;
    final negPalette = _resolveTileColors(context, _TileTone.negative, isDark);

    final card = Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isAbsent
            ? Color.alphaBlend(
                errorColor.withValues(alpha: isDark ? 0.06 : 0.03),
                cardBg,
              )
            : cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isAbsent ? errorColor.withValues(alpha: 0.30) : cardBorder,
          width: 1.0,
        ),
        boxShadow: isDark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Student Header Row (Order Badge + Name + Points, Note & WhatsApp)
          Row(
            children: [
              // Student Order Badge (Eastern Arabic numerals)
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isAbsent
                      ? errorColor.withValues(alpha: isDark ? 0.14 : 0.08)
                      : primaryColor.withValues(alpha: isDark ? 0.14 : 0.08),
                ),
                alignment: Alignment.center,
                child: Text(
                  ArabicNumbers.convert(index + 1),
                  style: GoogleFonts.changa(
                    color: isAbsent ? negPalette.text : primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Student Name & Subtle Indicators
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.student.name,
                      style: GoogleFonts.alexandria(
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (recentAbsenceCount >= 2) ...[
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: errorColor.withValues(alpha: isDark ? 0.14 : 0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.warning_amber_rounded, size: 11, color: negPalette.text),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'غياب متكرر (${ArabicNumbers.convert(recentAbsenceCount)})',
                                style: GoogleFonts.alexandria(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: negPalette.text,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (entry.student.specialNote.isNotEmpty)
                      Text(
                        entry.student.specialNote,
                        style: GoogleFonts.alexandria(
                          fontSize: 11,
                          color: isDark ? AppColors.darkMuted : AppColors.muted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),

              // Action Buttons Row (Points, Note 36x36, WhatsApp 36x36)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Points Badge (muted at 0.45 opacity when absent)
                  IgnorePointer(
                    ignoring: isAbsent,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: isAbsent ? 0.45 : 1.0,
                      child: AppScaleButton(
                        enableHaptics: false,
                        onTap: () async {
                          HapticFeedback.lightImpact();
                          final pts = await onAddPoint();
                          if (context.mounted) {
                            AppToast.showSuccess(
                              context,
                              '+${ArabicNumbers.convert(1)} نقطة تفوق لـ ${entry.student.name} — الإجمالي: ${ArabicNumbers.convert(pts)}',
                              belowAppBar: true,
                              enableHaptics: false,
                            );
                          }
                        },
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: (isDark ? AppColors.darkOrange : const Color(0xFFD97706))
                                .withValues(alpha: isDark ? 0.14 : 0.09),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: (isDark ? AppColors.darkOrange : const Color(0xFFD97706))
                                  .withValues(alpha: isDark ? 0.30 : 0.25),
                              width: 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.star_rounded,
                                color: isDark ? AppColors.darkOrange : const Color(0xFFD97706),
                                size: 14,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${ArabicNumbers.convert(entry.student.points)} ن',
                                style: GoogleFonts.changa(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Note Button (Unified 36x36 soft-tonal rounded button)
                  TonalIconButton(
                    size: 36,
                    iconSize: 18,
                    borderRadius: 10,
                    tooltip: 'ملاحظة الحصة',
                    icon: entry.note.isNotEmpty
                        ? Icons.edit_note_rounded
                        : Icons.note_add_outlined,
                    color: entry.note.isNotEmpty
                        ? primaryColor
                        : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                    backgroundColor: entry.note.isNotEmpty
                        ? primaryColor.withValues(alpha: isDark ? 0.16 : 0.10)
                        : (isDark
                            ? AppColors.darkSurface
                            : cardBorder.withValues(alpha: 0.35)),
                    onTap: () => _showNoteDialog(context),
                  ),
                  const SizedBox(width: 6),

                  // WhatsApp Direct Report Button (Unified 36x36 soft-tonal, always enabled)
                  TonalIconButton(
                    size: 36,
                    iconSize: 18,
                    borderRadius: 10,
                    tooltip: 'إرسال تقرير واتساب',
                    icon: Icons.chat_bubble_outline_rounded,
                    onTap: () => _sendWhatsAppDailyReport(context),
                  ),
                ],
              ),
            ],
          ),

          // Note Preview Strip (if present)
          if (entry.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightBg.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.edit_note_rounded,
                    size: 15,
                    color: primaryColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      entry.note,
                      style: GoogleFonts.alexandria(
                        fontSize: 11,
                        color: isDark ? AppColors.darkMuted : AppColors.lightInk,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),

          // 2. Interactive Evaluation Row
          if (isAbsent) ...[
            Row(
              children: [
                // Attendance Toggle Tile (flex: 1)
                _buildEvaluationTile(
                  context,
                  label: 'الحضور',
                  value: 'غائب',
                  statusIcon: Icons.cancel_outlined,
                  tone: _TileTone.negative,
                  isDark: isDark,
                  fireSelectionHaptic: false,
                  onTap: _handleStatusToggle,
                  onLongPress: () => _showStatusSelectionSheet(context),
                ),
                const SizedBox(width: 8),

                // Calm Soft-Red Absent Exemption Banner (flex: 3, borderless, zero overflow)
                Expanded(
                  flex: 3,
                  child: AppScaleButton(
                    onTap: () => _showStatusSelectionSheet(context),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 54),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: errorColor.withValues(alpha: isDark ? 0.12 : 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.person_off_outlined,
                            size: 16,
                            color: negPalette.text,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'غائب — معفى من التقييم',
                              style: GoogleFonts.alexandria(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: negPalette.text,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                // 1. الحضور
                _buildAttendanceTile(context, isDark),
                const SizedBox(width: 6),

                // 2. الواجب
                _buildHomeworkTile(context, isDark),
                const SizedBox(width: 6),

                // 3. التسميع
                _buildRecitationTile(context, isDark),
                const SizedBox(width: 6),

                // 4. التفاعل
                _buildParticipationTile(context, isDark),
              ],
            ),
          ],
        ],
      ),
    );
    return index < 10 ? card.animateEntrance(index: index) : card;
  }

  // ═══════════════════════════════════════════════════════════════
  // 🔘 UNIFIED SEMANTIC EVALUATION TILE BUILDERS
  // ═══════════════════════════════════════════════════════════════

  Widget _buildAttendanceTile(BuildContext context, bool isDark) {
    return _buildEvaluationTile(
      context,
      label: 'الحضور',
      value: 'حاضر',
      statusIcon: Icons.check_circle_outline_rounded,
      tone: _TileTone.positive,
      isDark: isDark,
      fireSelectionHaptic: false,
      onTap: _handleStatusToggle,
      onLongPress: () => _showStatusSelectionSheet(context),
    );
  }

  Widget _buildHomeworkTile(BuildContext context, bool isDark) {
    final status = entry.homeworkStatus;
    final isDone = entry.homeworkDone;

    String val = 'غير مسجل';
    var tone = _TileTone.neutral;

    if (status == 'done' || (status == 'none' && isDone)) {
      val = 'مكتمل';
      tone = _TileTone.positive;
    } else if (status == 'partial') {
      val = 'ناقص';
      tone = _TileTone.warning;
    } else if (status == 'notDone') {
      val = 'لم يحل';
      tone = _TileTone.negative;
    }

    return _buildEvaluationTile(
      context,
      label: 'الواجب',
      value: val,
      tone: tone,
      isDark: isDark,
      onTap: onCycleHomework,
    );
  }

  void _showRecitationScoreDialog(BuildContext context) {
    HapticFeedback.lightImpact();
    final ctrl = TextEditingController(
      text: entry.recitationPoints != null
          ? (entry.recitationPoints! % 1 == 0
              ? entry.recitationPoints!.toInt().toString()
              : entry.recitationPoints!.toString())
          : '',
    );
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.record_voice_over_rounded, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'درجة التسميع: ${entry.student.name}',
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
                'أدخل درجة التسميع (الدرجة العظمى ${ArabicNumbers.convert(10)}):',
                style: GoogleFonts.alexandria(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))],
                textAlign: TextAlign.center,
                style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  hintText: 'من ${ArabicNumbers.convert(10)}',
                  suffixText: '/${ArabicNumbers.convert(10)}',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                alignment: WrapAlignment.center,
                children: [5, 7, 8, 9, 10].map((score) {
                  return ActionChip(
                    label: Text(ArabicNumbers.convert(score)),
                    onPressed: () => ctrl.text = score.toString(),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                onSetRecitationPoints?.call(null);
                Navigator.pop(ctx);
              },
              child: Text('مسح الدرجة', style: GoogleFonts.alexandria(color: AppColors.red)),
            ),
            ElevatedButton(
              onPressed: () {
                final text = ctrl.text.trim();
                if (text.isEmpty) {
                  onSetRecitationPoints?.call(null);
                  Navigator.pop(ctx);
                  return;
                }
                final pts = double.tryParse(text);
                if (pts == null || pts < 0) {
                  AppToast.showWarning(ctx, 'الدرجة لا يمكن أن تكون سالبة', belowAppBar: true);
                  return;
                }
                if (pts > 10) {
                  AppToast.showWarning(
                    ctx,
                    'درجة التسميع لا يمكن أن تزيد عن الدرجة العظمى (${ArabicNumbers.convert(10)})',
                    belowAppBar: true,
                  );
                  return;
                }
                onSetRecitationPoints?.call(pts);
                Navigator.pop(ctx);
              },
              child: const Text('حفظ'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRecitationTile(BuildContext context, bool isDark) {
    final rating = entry.recitationRating;
    final pts = entry.recitationPoints;

    String val = 'غير مسجل';
    var tone = _TileTone.neutral;

    if (pts != null) {
      final ptsStr = ArabicNumbers.convert(pts % 1 == 0 ? pts.toInt() : pts);
      val = '$ptsStr/${ArabicNumbers.convert(10)}';
      if (rating == 'ممتاز' || rating == 'جيد جداً' || (rating == 'none' && pts >= 7.5)) {
        tone = _TileTone.positive;
      } else if (rating == 'جيد' || (rating == 'none' && pts >= 5.0)) {
        tone = _TileTone.warning;
      } else {
        tone = _TileTone.negative;
      }
    } else if (rating == 'ممتاز' || rating == 'جيد جداً') {
      val = rating;
      tone = _TileTone.positive;
    } else if (rating == 'جيد' || rating == 'متوسط' || rating == 'مقبول') {
      val = rating;
      tone = _TileTone.warning;
    } else if (rating == 'ضعيف') {
      val = 'ضعيف';
      tone = _TileTone.negative;
    }

    return _buildEvaluationTile(
      context,
      label: 'التسميع',
      value: val,
      tone: tone,
      isDark: isDark,
      onTap: onCycleRecitation,
      onLongPress: onSetRecitationPoints != null ? () => _showRecitationScoreDialog(context) : null,
    );
  }

  Widget _buildParticipationTile(BuildContext context, bool isDark) {
    final part = entry.participation;

    String val = 'غير مسجل';
    var tone = _TileTone.neutral;

    if (part == 'active') {
      val = 'متفاعل';
      tone = _TileTone.positive;
    } else if (part == 'normal') {
      val = 'متوسط';
      tone = _TileTone.warning;
    } else if (part == 'inactive') {
      val = 'خامل';
      tone = _TileTone.negative;
    }

    return _buildEvaluationTile(
      context,
      label: 'التفاعل',
      value: val,
      tone: tone,
      isDark: isDark,
      onTap: onCycleParticipation,
    );
  }

  Widget _buildEvaluationTile(
    BuildContext context, {
    required String label,
    required String value,
    required _TileTone tone,
    required bool isDark,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    IconData? statusIcon,
    bool fireSelectionHaptic = true,
  }) {
    final palette = _resolveTileColors(context, tone, isDark);
    final labelColor = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    return Expanded(
      child: AppScaleButton(
        enableHaptics: false,
        onTap: () {
          if (fireSelectionHaptic) {
            HapticFeedback.selectionClick();
          }
          onTap();
        },
        onLongPress: onLongPress,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
          decoration: BoxDecoration(
            color: palette.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border, width: 1.0),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (statusIcon != null) ...[
                    Icon(statusIcon, size: 13.5, color: palette.text),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: GoogleFonts.alexandria(
                        fontSize: 11,
                        color: labelColor,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                  child: FittedBox(
                    key: ValueKey<String>(value),
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.alexandria(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudentNoteDialog extends StatefulWidget {
  final String studentName;
  final String initialNote;
  final void Function(String) onSave;

  const _StudentNoteDialog({
    required this.studentName,
    required this.initialNote,
    required this.onSave,
  });

  @override
  State<_StudentNoteDialog> createState() => _StudentNoteDialogState();
}

class _StudentNoteDialogState extends State<_StudentNoteDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialNote);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryCol = theme.colorScheme.primary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final textColor = isDark ? AppColors.darkText : AppColors.lightInk;
    final mutedColor = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    return AlertDialog(
      backgroundColor: theme.cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: cardBorder),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      title: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: primaryCol.withValues(alpha: isDark ? 0.16 : 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.edit_note_rounded,
              color: primaryCol,
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'ملاحظة لحصة اليوم — ${widget.studentName}',
              style: GoogleFonts.changa(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: TextField(
        controller: _ctrl,
        maxLines: 3,
        minLines: 2,
        textDirection: TextDirection.rtl,
        style: GoogleFonts.alexandria(
          fontSize: 13,
          color: textColor,
        ),
        decoration: InputDecoration(
          hintText: 'اكتب ملاحظة خاصة بالطالب في هذه الحصة...',
          hintStyle: GoogleFonts.alexandria(
            fontSize: 12.5,
            color: mutedColor,
          ),
          filled: true,
          fillColor: theme.scaffoldBackgroundColor.withValues(
            alpha: isDark ? 0.45 : 0.65,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cardBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: cardBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: primaryCol, width: 1.5),
          ),
        ),
      ),
      actions: [
        SizedBox(
          width: double.maxFinite,
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryCol,
                      foregroundColor: theme.colorScheme.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      widget.onSave(_ctrl.text.trim());
                      Navigator.pop(context);
                    },
                    child: Text(
                      'حفظ الملاحظة',
                      style: GoogleFonts.alexandria(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: mutedColor,
                      side: BorderSide(color: cardBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'إلغاء',
                      style: GoogleFonts.alexandria(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
