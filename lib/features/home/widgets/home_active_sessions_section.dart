import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/utils/date_helper.dart';
import '../../../core/widgets/app_button.dart';
import '../../../data/models/group_model.dart';
import '../../../data/repositories/attendance_repository.dart';
import '../../attendance/attendance_screen.dart';
import '../../exams/add_edit_exam_screen.dart';
import '../../finance/subscriptions_screen.dart';
import '../../groups/cancel_session_screen.dart';
import '../../groups/group_profile_screen.dart';
import '../../groups/widgets/add_whatsapp_link_dialog.dart';
import '../../students/add_edit_student_screen.dart';
import '../home_provider.dart';
import 'absentees_bottom_sheet.dart';

/// ويدجت بطاقة الحصة النشطة/القادمة الموحدة للشاشة الرئيسية (Hero Session Card)
/// بطاقة مركزية رشيقة خالية من حشو الكبسولات مع 3 أزرار أساسية وقائمة خيارات سريعة
class HomeActiveSessionsSection extends StatefulWidget {
  final HomeProvider homeP;
  final bool isDark;
  final Animation<double> pulseAnimation;
  final bool showSessionQuotaBadge;
  final VoidCallback onRefreshHome;
  final Function(int tabIndex)? onNavigateTab;
  final AttendanceRepository? attendanceRepo;

  const HomeActiveSessionsSection({
    super.key,
    required this.homeP,
    required this.isDark,
    required this.pulseAnimation,
    required this.showSessionQuotaBadge,
    required this.onRefreshHome,
    this.onNavigateTab,
    this.attendanceRepo,
  });

  @override
  State<HomeActiveSessionsSection> createState() => _HomeActiveSessionsSectionState();
}

class _HomeActiveSessionsSectionState extends State<HomeActiveSessionsSection> {
  int _activeSessionIndex = 0;
  final Map<String, int> _groupAbsentCounts = {};
  final Set<String> _fetchingGroupIds = {};
  bool _wasLoading = false;
  int _lastGlobalAbsentToday = -1;

  @override
  void initState() {
    super.initState();
    _wasLoading = widget.homeP.loading;
    _lastGlobalAbsentToday = widget.homeP.stats?.absentToday ?? -1;
    _syncCurrentGroupAbsentCount();
  }

  @override
  void didUpdateWidget(covariant HomeActiveSessionsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final loadingFinished = _wasLoading && !widget.homeP.loading;
    final currentGlobalAbsent = widget.homeP.stats?.absentToday ?? -1;
    final absentChanged = _lastGlobalAbsentToday != currentGlobalAbsent;
    _wasLoading = widget.homeP.loading;
    _lastGlobalAbsentToday = currentGlobalAbsent;

    _syncCurrentGroupAbsentCount(
      force: loadingFinished || absentChanged || widget.homeP.stats == null,
    );
  }

  void _syncCurrentGroupAbsentCount({bool force = false}) {
    final activeSessions = widget.homeP.activeSessions;
    if (activeSessions.isEmpty) return;

    final idx = _activeSessionIndex < activeSessions.length ? _activeSessionIndex : 0;
    final groupId = activeSessions[idx].group.id;
    final isPrepared = widget.homeP.preparedGroupIds.contains(groupId);

    if (!isPrepared) {
      _groupAbsentCounts.remove(groupId);
      return;
    }

    if (widget.homeP.stats?.absentToday == 0) {
      _groupAbsentCounts[groupId] = 0;
      return;
    }

    if (force || !_groupAbsentCounts.containsKey(groupId)) {
      _fetchGroupAbsentCount(groupId);
    }
  }

  Future<void> _fetchGroupAbsentCount(String groupId) async {
    if (_fetchingGroupIds.contains(groupId)) return;
    _fetchingGroupIds.add(groupId);
    try {
      final repo = widget.attendanceRepo ?? AttendanceRepository();
      final records = await repo.getByGroupAndDate(groupId, DateTime.now());
      final absents = records.where((r) => r.status == AttendanceStatus.absent).length;
      if (mounted && _groupAbsentCounts[groupId] != absents) {
        setState(() {
          _groupAbsentCounts[groupId] = absents;
        });
      }
    } catch (_) {
      // Fall back to 0 when local DB is unavailable (e.g., isolated widget tests)
    } finally {
      _fetchingGroupIds.remove(groupId);
    }
  }

  void _openAttendance(GroupModel group) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AttendanceScreen(
          groupId: group.id,
          groupName: group.name,
        ),
      ),
    ).then((_) {
      _fetchGroupAbsentCount(group.id);
      widget.onRefreshHome();
    });
  }

  void _openAbsentees(GroupModel group) {
    AbsenteesBottomSheet.show(
      context,
      groupId: group.id,
      groupName: group.name,
      date: DateTime.now(),
    ).then((_) {
      _fetchGroupAbsentCount(group.id);
      widget.onRefreshHome();
    });
  }

  Map<String, dynamic> _getGroupMonthSessionInfo(GroupModel group, DateTime targetDate) {
    final daysInMonth = DateTime(targetDate.year, targetDate.month + 1, 0).day;
    final scheduledDayNames = group.days.map((d) => d.day.trim().replaceAll('إ', 'ا')).toSet();
    final List<DateTime> sessionDates = [];

    for (int day = 1; day <= daysInMonth; day++) {
      final d = DateTime(targetDate.year, targetDate.month, day);
      final dayName = AppDateUtils.arabicDayName(d).replaceAll('إ', 'ا');
      if (scheduledDayNames.contains(dayName)) {
        sessionDates.add(d);
      }
    }

    final totalSessions = sessionDates.length;
    final currentIndex = sessionDates.indexWhere((d) => DateUtils.isSameDay(d, targetDate));

    return {
      'total': totalSessions,
      'index': currentIndex >= 0 ? currentIndex + 1 : 0,
    };
  }

  Widget _buildGroupNameWithBadge(String fullName, bool isDark) {
    final match = RegExp(r'\((\d+)\)\s*$').firstMatch(fullName);
    if (match != null) {
      final badgeNumber = match.group(1)!;
      final cleanName = fullName.substring(0, match.start).trim();
      return Row(
        children: [
          Flexible(
            child: Text(
              cleanName,
              style: GoogleFonts.changa(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.lightInk,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkGreenSoft : AppColors.chipTeal,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              ArabicNumbers.convert(badgeNumber),
              style: GoogleFonts.alexandria(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkPrimary : AppColors.chipTealText,
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      fullName,
      style: GoogleFonts.changa(
        fontSize: 19,
        fontWeight: FontWeight.bold,
        color: isDark ? AppColors.darkText : AppColors.lightInk,
      ),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }

  String _buildMetadataLine(
    GroupModel group,
    ActiveSessionInfo session,
    int sessionIndex,
    int totalInMonth,
    bool showQuotaBadge,
  ) {
    final parts = <String>[];

    // 1. المادة
    if (group.subject != null && group.subject!.trim().isNotEmpty) {
      parts.add(group.subject!.trim());
    }

    // 2. نوع/مكان المجموعة (سنتر / أونلاين / خاص)
    parts.add(group.type.label);

    // 3. ترتيب الحصة في الشهر (مع احترام إعداد إظهار كوتة الحصص)
    if (showQuotaBadge && sessionIndex > 0) {
      if (sessionIndex <= totalInMonth) {
        parts.add('الحصة ${ArabicNumbers.convert(sessionIndex)} من ${ArabicNumbers.convert(totalInMonth)}');
      } else {
        parts.add('إضافية (${ArabicNumbers.convert(sessionIndex)})');
      }
    }

    // 4. عدد الطلاب مع معالجة الصفر (Zero-student polish)
    // تجنب ظهور "· ٠ طالب" تماماً
    if (session.studentCount == 0) {
      parts.add('مفيش طلاب لسه');
    } else {
      parts.add(ArabicNumbers.formatStudentsCount(session.studentCount));
    }

    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final activeSessions = widget.homeP.activeSessions;
    final isDark = widget.isDark;

    // إذا لم يكن هناك مجموعات مجدولة اليوم نهائياً، تتولى HomeScreen عرض EmptyState الموحد
    if (widget.homeP.todaysGroups.isEmpty) {
      return const SizedBox.shrink();
    }

    // إذا انتهت كافة حصص اليوم ولم يعد هناك حصص نشطة
    if (activeSessions.isEmpty) {
      return _buildNoMoreSessionsTodayCard(context, widget.homeP, isDark);
    }

    if (_activeSessionIndex >= activeSessions.length) {
      _activeSessionIndex = 0;
    }

    final currentSession = activeSessions[_activeSessionIndex];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (activeSessions.length > 1) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(activeSessions.length, (idx) {
                final isSelected = idx == _activeSessionIndex;
                final sess = activeSessions[idx];
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text(sess.group.name),
                    selected: isSelected,
                    onSelected: (val) {
                      if (val) {
                        setState(() => _activeSessionIndex = idx);
                        _syncCurrentGroupAbsentCount();
                      }
                    },
                    selectedColor: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
                    labelStyle: GoogleFonts.alexandria(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: isSelected
                          ? (isDark ? AppColors.darkOnPrimary : const Color(0xFFF3EBD6))
                          : (isDark ? AppColors.darkText : AppColors.lightInk),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 10),
        ],
        _buildActiveSessionCard(context, currentSession, isDark),
      ],
    ).animate().fadeIn(duration: 350.ms, delay: 150.ms).slideY(begin: 0.1, end: 0);
  }

  Widget _buildActiveSessionCard(
    BuildContext context,
    ActiveSessionInfo session,
    bool isDark,
  ) {
    final group = session.group;
    final isRunning = session.isRunningNow;
    final isPrepared = widget.homeP.preparedGroupIds.contains(group.id);
    final absentCount = isPrepared
        ? (widget.homeP.stats?.absentToday == 0 ? 0 : (_groupAbsentCounts[group.id] ?? 0))
        : 0;

    final monthInfo = _getGroupMonthSessionInfo(group, DateTime.now());
    final sessionIndex = monthInfo['index'] as int;
    final totalInMonth = monthInfo['total'] as int;
    final showQuotaBadge = widget.showSessionQuotaBadge && group.paymentMode == 'monthly' && group.monthlyPrice > 0;

    final themePrimary = Theme.of(context).primaryColor;
    final tonalEmeraldColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isRunning && !isPrepared
              ? themePrimary
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: isRunning && !isPrepared ? 1.8 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (isRunning && !isPrepared ? themePrimary : Colors.black)
                .withValues(alpha: isDark ? 0.28 : 0.07),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. الصف العلوي: حالة الحصة (أو شارة تم التحضير بعد الرصد) + الوقت وقائمة الخيارات
          Row(
            children: [
              if (isPrepared)
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: tonalEmeraldColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        absentCount > 0
                            ? 'تم التحضير · ${ArabicNumbers.convert(absentCount)} غائبين'
                            : 'تم التحضير ✓',
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: tonalEmeraldColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                )
              else ...[
                // نقطة النبض التفاعلية الملونة
                AnimatedBuilder(
                  animation: widget.pulseAnimation,
                  builder: (context, child) {
                    return Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: isRunning ? AppColors.green : AppColors.orange,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: (isRunning ? AppColors.green : AppColors.orange).withValues(
                              alpha: 0.3 + (widget.pulseAnimation.value * 0.5),
                            ),
                            blurRadius: 4 + (widget.pulseAnimation.value * 6),
                            spreadRadius: widget.pulseAnimation.value * 2,
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(width: 8),

                // تصنيف الحصة باللهجة المصرية السلسة
                Expanded(
                  child: Text(
                    isRunning
                        ? (session.elapsedMinutes > 0
                            ? 'شغالة دلوقتي · عدى ${ArabicNumbers.convert(session.elapsedMinutes)} دقيقة'
                            : 'شغالة دلوقتي')
                        : 'الحصة الجاية النهاردة',
                    style: GoogleFonts.changa(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isRunning
                          ? (isDark ? const Color(0xFF34D399) : const Color(0xFF16A34A))
                          : (isDark ? AppColors.darkOrange : AppColors.orange),
                    ),
                  ),
                ),
              ],

              // توقيت الحصة بنظام 12 ساعة عربي نظيف (٥:٠٠ م)
              Text(
                ArabicNumbers.formatTime12(session.time),
                style: GoogleFonts.alexandria(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : AppColors.lightInk,
                ),
              ),
              const SizedBox(width: 2),

              // قائمة الخيارات الإدارية السريعة في زاوية الكارت (⋮)
              PopupMenuButton<String>(
                icon: Icon(
                  Icons.more_vert_rounded,
                  size: 20,
                  color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                onSelected: (val) {
                  if (val == 'add_student') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddEditStudentScreen(preselectedGroupId: group.id),
                      ),
                    );
                  } else if (val == 'whatsapp') {
                    GroupWhatsAppHelper.openOrAddWhatsAppGroup(
                      context,
                      group,
                      onUpdated: widget.onRefreshHome,
                    );
                  } else if (val == 'cancel_session') {
                    CancelSessionScreen.show(
                      context,
                      group: group,
                    ).then((res) {
                      if (res == true) widget.onRefreshHome();
                    });
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'add_student',
                    child: Row(
                      children: [
                        Icon(Icons.person_add_alt_1_rounded, size: 18, color: Theme.of(context).primaryColor),
                        const SizedBox(width: 8),
                        Text(
                          'إضافة طالب',
                          style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'whatsapp',
                    child: Row(
                      children: [
                        const Icon(Icons.chat_rounded, size: 18, color: Color(0xFF25D366)),
                        const SizedBox(width: 8),
                        Text(
                          group.hasWhatsAppLink ? 'رابط واتساب' : 'إضافة واتساب',
                          style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'cancel_session',
                    child: Row(
                      children: [
                        const Icon(Icons.event_busy_rounded, size: 18, color: AppColors.error),
                        const SizedBox(width: 8),
                        Text(
                          'إلغاء الحصة',
                          style: GoogleFonts.alexandria(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 10),

          // 2. المحتوى الرئيسي: اسم المجموعة وسطر البيانات الموحد (النقر يفتح بروفايل المجموعة)
          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => GroupProfileScreen(group: group),
                ),
              ).then((_) => widget.onRefreshHome());
            },
            borderRadius: BorderRadius.circular(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGroupNameWithBadge(group.name, isDark),
                const SizedBox(height: 6),
                Text(
                  _buildMetadataLine(group, session, sessionIndex, totalInMonth, showQuotaBadge),
                  style: GoogleFonts.alexandria(
                    fontSize: 12.5,
                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),

          // 3. الإجراء الأساسي المباشر: تسجيل الحضور أو إجراءات ما بعد التحضير
          _buildAttendanceActionArea(
            context: context,
            group: group,
            isPrepared: isPrepared,
            absentCount: absentCount,
            isDark: isDark,
          ),

          const SizedBox(height: 10),

          // 4. الصف الثانوي المتوازن: زران فقط (الماليات + امتحان)
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'الماليات',
                  icon: Icons.payments_outlined,
                  outlined: true,
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SubscriptionsScreen(
                          initialGroupId: group.id,
                          groupName: group.name,
                        ),
                      ),
                    ).then((_) => widget.onRefreshHome());
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: 'امتحان',
                  icon: Icons.quiz_outlined,
                  outlined: true,
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AddEditExamScreen(
                          initialGroupId: group.id,
                          preselectedGroupId: group.id,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceActionArea({
    required BuildContext context,
    required GroupModel group,
    required bool isPrepared,
    required int absentCount,
    required bool isDark,
  }) {
    if (!isPrepared) {
      return AppButton(
        label: 'تسجيل الحضور',
        icon: Icons.how_to_reg_rounded,
        onPressed: () => _openAttendance(group),
      );
    }

    if (absentCount == 0) {
      return AppButton(
        label: 'تعديل الحضور',
        icon: Icons.edit_calendar_rounded,
        outlined: true,
        width: double.infinity,
        onPressed: () => _openAttendance(group),
      );
    }

    final redColor = isDark ? AppColors.darkRed : AppColors.lightRed;
    final primaryColor = Theme.of(context).primaryColor;

    return Row(
      children: [
        Expanded(
          flex: 13,
          child: TextButton(
            onPressed: () => _openAbsentees(group),
            style: TextButton.styleFrom(
              backgroundColor: redColor.withValues(alpha: 0.10),
              foregroundColor: redColor,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.chat_rounded, size: 16, color: redColor),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'مراسلة الغائبين (${ArabicNumbers.convert(absentCount)})',
                      style: GoogleFonts.alexandria(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: redColor,
                      ),
                      maxLines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 10,
          child: OutlinedButton(
            onPressed: () => _openAttendance(group),
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryColor,
              side: BorderSide(color: primaryColor),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.edit_calendar_rounded, size: 16, color: primaryColor),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'تعديل الحضور',
                      style: GoogleFonts.alexandria(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: primaryColor,
                      ),
                      maxLines: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// كارت هادئ يظهر عند انتهاء كافة حصص اليوم
  Widget _buildNoMoreSessionsTodayCard(BuildContext context, HomeProvider homeP, bool isDark) {
    final remainingPrep = homeP.remainingPrepCount;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkGreenSoft : AppColors.chipTeal,
              shape: BoxShape.circle,
            ),
            child: Icon(
              remainingPrep == 0 ? Icons.task_alt_rounded : Icons.pending_actions_rounded,
              color: isDark ? AppColors.darkPrimary : AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  remainingPrep == 0 ? 'خلصت حصص النهاردة بنجاح' : 'انتهت مواعيد حصص النهاردة',
                  style: GoogleFonts.changa(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkText : AppColors.lightInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  remainingPrep == 0
                      ? 'سجلت حضور كل مجموعات النهاردة'
                      : 'تقدر تراجع وتسجل حضور المجموعات المتبقية تحت',
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 350.ms, delay: 150.ms).slideY(begin: 0.1, end: 0);
  }
}
