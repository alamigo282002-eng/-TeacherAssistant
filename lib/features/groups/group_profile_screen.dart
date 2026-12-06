import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/finance_pdf_service.dart';
import '../../core/widgets/pdf_viewer_screen.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/contact_helper.dart';
import '../../core/utils/date_helper.dart';
import '../../core/utils/finance_calculator.dart';
import '../../core/pdf/generation/pdf_theme.dart';
import '../../core/utils/pdf_generator.dart';
import '../settings/settings_provider.dart';
import '../../core/widgets/app_animations.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../core/widgets/dot_grid_pattern.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/exam_model.dart';
import '../../data/models/group_model.dart';
import '../../data/models/payment_model.dart';
import '../../data/models/student_model.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/group_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../attendance/attendance_screen.dart';
import '../exams/exams_screen.dart';
import '../finance/finance_provider.dart';
import '../finance/subscriptions_screen.dart';
import '../students/add_edit_student_screen.dart';
import '../students/student_detail_screen.dart';
import 'add_edit_group_screen.dart';
import 'groups_provider.dart';
import 'widgets/add_whatsapp_link_dialog.dart';
import 'widgets/cancel_session_sheet.dart';
import 'widgets/whatsapp_qr_dialog.dart';

class GroupProfileScreen extends StatefulWidget {
  final GroupModel group;

  const GroupProfileScreen({super.key, required this.group});

  @override
  State<GroupProfileScreen> createState() => _GroupProfileScreenState();
}

class _GroupProfileScreenState extends State<GroupProfileScreen> {
  late GroupModel _group;
  List<StudentModel> _students = [];
  bool _isLoading = true;
  String _studentSearchQuery = '';
  String _paymentFilter = 'all'; // 'all', 'unpaid', 'paid', 'discounts'
  double _attendanceRate = 1.0;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _group = widget.group;
    _loadGroupData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final fp = context.read<FinanceProvider>();
        if (fp.summaries.isEmpty) {
          fp.loadPayments();
        }
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGroupData() async {
    setState(() => _isLoading = true);
    final repo = StudentRepository();
    final attRepo = AttendanceRepository();
    GroupModel? latestGroup;
    try {
      latestGroup = await GroupRepository().getById(_group.id);
    } catch (_) {}
    final list = await repo.getByGroup(_group.id);
    final rate = await attRepo.getGroupAttendanceRate(_group.id);
    if (mounted) {
      setState(() {
        if (latestGroup != null) {
          _group = latestGroup;
        }
        _students = list;
        _attendanceRate = rate;
        _isLoading = false;
      });
      context.read<FinanceProvider>().loadPayments();
    }
  }

  bool _isPerSessionStudent(StudentModel student) =>
      _group.isPerSession || student.paymentMode == 'per_session';

  double _effectiveDueForStudent(
    StudentModel student,
    StudentPaymentStatus? status,
    GroupPaymentSummary? groupSummary,
  ) {
    if (student.isExempt) return 0.0;
    if (status != null) {
      return status.effectiveDue(groupSummary?.basePrice ?? _group.basePrice);
    }
    return _isPerSessionStudent(student)
        ? 0.0
        : student.calculateDueAmount(_group.monthlyPrice);
  }

  bool _isZeroSessionNoDues(
    StudentModel student,
    StudentPaymentStatus? status,
    double dueAmount,
  ) {
    if (student.isExempt || !_isPerSessionStudent(student)) return false;
    final amountPaid = status?.amountPaid ?? 0.0;
    final sessionsCount = status?.attendedSessionsCount ?? 0;
    return dueAmount <= 0 && amountPaid <= 0 && sessionsCount == 0;
  }

  bool _isAdvanceSurplus(
    StudentModel student,
    StudentPaymentStatus? status,
    double dueAmount,
  ) {
    if (student.isExempt || !_isPerSessionStudent(student)) return false;
    final amountPaid = status?.amountPaid ?? 0.0;
    return dueAmount <= 0 && amountPaid > 0;
  }

  bool _isStudentPaid(
    StudentModel student,
    StudentPaymentStatus? status,
    double dueAmount,
  ) {
    if (student.isExempt) return true;
    final amountPaid = status?.amountPaid ?? 0.0;
    if (_isPerSessionStudent(student)) {
      if (dueAmount <= 0) {
        return amountPaid > 0;
      }
      return amountPaid >= dueAmount;
    }
    if (dueAmount == 0) return true;
    return status != null &&
        (status.paymentType == PaymentType.full || amountPaid >= dueAmount);
  }

  List<StudentModel> get _filteredStudents {
    var list = _students;
    if (_paymentFilter != 'all') {
      final fp = context.read<FinanceProvider>();
      final summary = fp.summaries.where((s) => s.groupId == _group.id).firstOrNull;
      final statusMap = {for (final s in summary?.studentStatuses ?? <StudentPaymentStatus>[]) s.student.id: s};

      if (_paymentFilter == 'unpaid') {
        list = list.where((s) {
          if (s.isExempt) return false;
          final status = statusMap[s.id];
          final due = _effectiveDueForStudent(s, status, summary);
          if (due <= 0) return false;
          return !_isStudentPaid(s, status, due);
        }).toList();
      } else if (_paymentFilter == 'paid') {
        list = list.where((s) {
          if (s.isExempt) return true;
          final status = statusMap[s.id];
          final due = _effectiveDueForStudent(s, status, summary);
          if (_isZeroSessionNoDues(s, status, due)) return false;
          return _isStudentPaid(s, status, due);
        }).toList();
      } else if (_paymentFilter == 'discounts') {
        list = list.where((s) => s.hasDiscount || s.isExempt).toList();
      }
    }
    if (_studentSearchQuery.trim().isEmpty) return list;
    final q = _studentSearchQuery.trim().toLowerCase();
    return list.where((s) => s.name.toLowerCase().contains(q) || s.phone.contains(q) || s.parentPhone.contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final groupsP = context.watch<GroupsProvider>();
    final financeP = context.watch<FinanceProvider>();
    final groupSummary = financeP.summaries.where((s) => s.groupId == _group.id).firstOrNull;
    final isPaused = _group.status == GroupStatus.paused;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        centerTitle: false,
        title: Text(
          _group.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.description_outlined),
            tooltip: 'تقرير المجموعة',
            onPressed: () => _showExportOptionsSheet(context, _group),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'تعديل المجموعة',
            onPressed: () => _openEditGroup(context),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            tooltip: 'المزيد',
            onSelected: (val) => _handleMenuAction(val, groupsP, isPaused),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'cancel_session',
                child: Row(children: [
                  const Icon(Icons.event_busy_rounded, size: 18, color: AppColors.orange),
                  const SizedBox(width: 8),
                  Text('إلغاء حصة ومراسلة الطلاب', style: GoogleFonts.alexandria()),
                ]),
              ),
              PopupMenuItem(
                value: 'toggle_pause',
                child: Row(children: [
                  Icon(isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded, size: 18, color: AppColors.orange),
                  const SizedBox(width: 8),
                  Text(isPaused ? 'تنشيط المجموعة' : 'إيقاف مؤقت', style: GoogleFonts.alexandria()),
                ]),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'delete',
                child: Row(children: [
                  const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                  const SizedBox(width: 8),
                  Text('حذف المجموعة', style: GoogleFonts.alexandria(color: AppColors.error)),
                ]),
              ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: _loadGroupData,
              color: AppColors.primary,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Group Hero Overview Card
                    _buildGroupHeroCard(isDark, isPaused)
                        .animate()
                        .fadeIn(duration: 250.ms)
                        .slideY(begin: 0.05, end: 0),
                    const SizedBox(height: 14),

                    // Smart Group Health & Capacity Radar Card
                    _buildSmartGroupHealthCard(isDark, _students.length, _attendanceRate),

                    // 2. Main Attendance Action Button
                    _buildPrimaryAttendanceButton(isDark, isPaused)
                        .animate()
                        .fadeIn(duration: 250.ms, delay: 50.ms)
                        .slideY(begin: 0.05, end: 0),
                    const SizedBox(height: 12),

                    // 3. Quick Action Tonal Row (Finance, Exams, WhatsApp)
                    _buildQuickActionsRow(isDark)
                        .animate()
                        .fadeIn(duration: 250.ms, delay: 100.ms)
                        .slideY(begin: 0.05, end: 0),
                    const SizedBox(height: 16),

                    // 4. Students Section (List & Search & Actions)
                    _buildStudentsSection(isDark, groupSummary, financeP),
                  ],
                ),
              ),
            ),
    );
  }

  // ── 1. Hero Card ──
  Widget _buildGroupHeroCard(bool isDark, bool isPaused) {
    final daysSummary = _group.days.map((d) => '${d.day} (${ArabicNumbers.formatTime12(d.time)})').join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isPaused
              ? AppColors.orange.withValues(alpha: 0.5)
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header banner
          DotGridSurface(
            gradient: isPaused
                ? LinearGradient(colors: [AppColors.orange.withValues(alpha: 0.8), AppColors.darkOrange])
                : LinearGradient(
                    colors: [
                      _group.color,
                      _group.color.withValues(alpha: 0.82),
                    ],
                  ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(21)),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Hero(
                    tag: 'group_icon_${_group.id}',
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _group.type == GroupType.online
                            ? Icons.videocam_rounded
                            : (_group.type == GroupType.center ? Icons.domain_rounded : Icons.groups_rounded),
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Hero(
                          tag: 'group_title_${_group.id}',
                          flightShuttleBuilder: AppHeroHelper.flightShuttleBuilder,
                          child: Material(
                            color: Colors.transparent,
                            child: Text(
                              _group.name,
                              style: GoogleFonts.changa(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (_group.subject != null && _group.subject!.isNotEmpty)
                              Text(
                                _group.subject!,
                                style: GoogleFonts.alexandria(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.95),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isPaused ? 'متوقفة' : 'نشطة',
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Schedule & Details line
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.location_on_outlined, size: 14, color: isDark ? AppColors.darkMuted : AppColors.muted),
                          const SizedBox(width: 4),
                          Text(
                            _group.type.label,
                            style: GoogleFonts.alexandria(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkText : AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppScaleButton(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SubscriptionsScreen(
                              initialGroupId: _group.id,
                              groupName: _group.name,
                            ),
                          ),
                        ).then((_) => _loadGroupData());
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkGreenSoft : AppColors.chipTeal,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.payments_outlined, size: 14, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                            const SizedBox(width: 4),
                            Text(
                              _group.paymentMode == 'per_session'
                                  ? '${ArabicNumbers.formatCurrency(_group.sessionPrice)} / حصة'
                                  : '${ArabicNumbers.formatCurrency(_group.monthlyPrice)} / شهر',
                              style: GoogleFonts.alexandria(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: isDark ? AppColors.darkPrimary : AppColors.chipTealText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (daysSummary.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.access_time_rounded, size: 16, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          daysSummary,
                          style: GoogleFonts.alexandria(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkMuted : const Color(0xFF475569),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (_group.notes != null && _group.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.sticky_note_2_outlined, size: 16, color: AppColors.orange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _group.notes!,
                            style: GoogleFonts.alexandria(
                              fontSize: 12,
                              color: isDark ? AppColors.darkText : AppColors.ink,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Smart Group Health & Capacity Radar ──
  Widget _buildSmartGroupHealthCard(bool isDark, int studentsCount, double attendanceRate) {
    final bool isHighCapacity = studentsCount >= 18;
    final bool isVeryHigh = studentsCount >= 22;
    final bool isLowAttendance = attendanceRate < 0.75 && studentsCount > 0;
    final bool isExcellent = attendanceRate >= 0.90 && studentsCount >= 5 && !isHighCapacity;

    if (!isHighCapacity && !isLowAttendance && !isExcellent && studentsCount > 0) {
      return const SizedBox.shrink();
    }

    String title;
    String description;
    IconData icon;
    Color color;
    Color bgColor;

    if (isVeryHigh) {
      title = 'تنبيه: سعة المجموعة مكتملة (كثافة عالية)';
      description = 'تضم المجموعة ${ArabicNumbers.convert(studentsCount)} طالباً. يوصى بإغلاق باب الانضمام أو تقسيم المجموعة لفوجين لضمان استيعاب أفضل.';
      icon = Icons.group_off_rounded;
      color = isDark ? AppColors.darkRed : AppColors.red;
      bgColor = isDark ? AppColors.darkRedSoft : AppColors.redSoft;
    } else if (isHighCapacity) {
      title = 'تنبيه: اقتراب المجموعة من السعة القصوى';
      description = 'تضم المجموعة ${ArabicNumbers.convert(studentsCount)} طالباً. اقتربت من حاجز الـ 20 طالباً، يُفضل مراجعة الطاقة الاستيعابية للمكان.';
      icon = Icons.bolt_rounded;
      color = isDark ? AppColors.darkOrange : AppColors.orange;
      bgColor = isDark ? AppColors.darkOrangeSoft : AppColors.orangeSoft;
    } else if (isLowAttendance) {
      title = 'تنبيه: انخفاض معدل الحضور العام';
      description = 'نسبة الحضور الحالية ${ArabicNumbers.convert((attendanceRate * 100).round())}٪. يوصى بمتابعة الطلاب المتغيبين والتواصل مع أولياء أمورهم.';
      icon = Icons.trending_down_rounded;
      color = isDark ? AppColors.darkOrange : AppColors.orange;
      bgColor = isDark ? AppColors.darkOrangeSoft : AppColors.orangeSoft;
    } else if (isExcellent) {
      title = 'مؤشر ممتاز: التزام وانضباط دراسي';
      description = 'نسبة الحضور ممتازة ${ArabicNumbers.convert((attendanceRate * 100).round())}٪ مع كثافة طلابية متوازنة (${ArabicNumbers.convert(studentsCount)} طالب).';
      icon = Icons.verified_rounded;
      color = isDark ? AppColors.darkPrimary : AppColors.primary;
      bgColor = isDark ? AppColors.darkGreenSoft : AppColors.greenSoft;
    } else {
      title = 'المجموعة خالية من الطلاب';
      description = 'لا يوجد طلاب مسجلون في هذه المجموعة حالياً. اضغط على زر "إضافة طالب" بالأسفل لبدء إدخال بيانات طلابك.';
      icon = Icons.person_add_rounded;
      color = isDark ? AppColors.darkMuted : AppColors.muted;
      bgColor = isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1.0),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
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
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    height: 1.35,
                    color: isDark ? AppColors.darkText : const Color(0xFF334155),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── 2. Primary Attendance Button ──
  Widget _buildPrimaryAttendanceButton(bool isDark, bool isPaused) {
    final colorScheme = Theme.of(context).colorScheme;
    final bgColor = isPaused
        ? (isDark ? AppColors.darkCardAlt : Colors.grey.shade600)
        : colorScheme.primary;
    final fgColor = isPaused
        ? (isDark ? AppColors.darkMuted : Colors.white)
        : colorScheme.onPrimary;

    return AppScaleButton(
      onTap: isPaused
          ? null
          : () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AttendanceScreen(
                    groupId: _group.id,
                    groupName: _group.name,
                  ),
                ),
              ).then((_) => _loadGroupData());
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: isPaused && isDark
              ? Border.all(color: AppColors.darkBorder, width: 1.0)
              : null,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: fgColor.withValues(alpha: 0.16),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.how_to_reg_rounded, size: 22, color: fgColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'تسجيل الحضور والغياب',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.changa(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: fgColor,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_back_rounded,
              textDirection: TextDirection.ltr,
              color: fgColor,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  // ── 3. Quick Actions Tonal Row ──
  Widget _buildQuickActionsRow(bool isDark) {
    return Row(
      children: [
        Expanded(
          child: _buildTonalActionButton(
            icon: Icons.payments_outlined,
            label: 'الماليات',
            isDark: isDark,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SubscriptionsScreen(
                    initialGroupId: _group.id,
                    groupName: _group.name,
                  ),
                ),
              ).then((_) => _loadGroupData());
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildTonalActionButton(
            icon: Icons.quiz_outlined,
            label: 'الاختبارات',
            isDark: isDark,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ExamsScreen(groupId: _group.id, groupName: _group.name),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildTonalActionButton(
            icon: Icons.chat_bubble_outline_rounded,
            label: 'واتساب',
            isDark: isDark,
            onTap: () {
              if (_group.hasWhatsAppLink) {
                WhatsAppQrDialog.show(context, _group);
              } else {
                GroupWhatsAppHelper.showAddLinkDialog(
                  context,
                  _group,
                  onUpdated: _loadGroupData,
                );
              }
            },
          ),
        ),
      ],
    );
  }

  Widget _buildTonalActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primary = colorScheme.primary;

    return AppScaleButton(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: isDark ? 0.14 : 0.09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: primary),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                textAlign: TextAlign.center,
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 4. Students Section ──
  Widget _buildStudentsSection(
    bool isDark,
    GroupPaymentSummary? groupSummary,
    FinanceProvider financeP,
  ) {
    final filtered = _filteredStudents;
    final statusMap = {for (final s in groupSummary?.studentStatuses ?? <StudentPaymentStatus>[]) s.student.id: s};

    int unpaidCount = 0;
    int paidCount = 0;
    int discountsCount = 0;

    for (final s in _students) {
      if (s.isExempt) {
        paidCount++;
        discountsCount++;
      } else {
        final status = statusMap[s.id];
        final due = _effectiveDueForStudent(s, status, groupSummary);
        if (!_isZeroSessionNoDues(s, status, due)) {
          if (_isStudentPaid(s, status, due)) {
            paidCount++;
          } else if (due > 0) {
            unpaidCount++;
          }
        }
        if (s.hasDiscount) {
          discountsCount++;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  'طلاب المجموعة',
                  style: GoogleFonts.changa(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkGreenSoft : AppColors.chipTeal,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    ArabicNumbers.convert(_students.length),
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkPrimary : AppColors.chipTealText,
                    ),
                  ),
                ),
              ],
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AddEditStudentScreen(preselectedGroupId: _group.id),
                  ),
                ).then((_) => _loadGroupData());
              },
              icon: const Icon(Icons.add, size: 16),
              label: Text('إضافة طالب', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Quick Payment Filter Tabs
        if (_students.isNotEmpty) ...[
          _buildFilterTabsRow(isDark, unpaidCount, paidCount, discountsCount),
          const SizedBox(height: 10),
        ],

        // Search within group students
        if (_students.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _studentSearchQuery = v),
              style: GoogleFonts.alexandria(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'بحث في طلاب هذه المجموعة...',
                hintStyle: GoogleFonts.alexandria(fontSize: 12, color: isDark ? AppColors.darkMuted : AppColors.muted),
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                suffixIcon: _studentSearchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _studentSearchQuery = '');
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),

        if (_students.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.person_add_rounded, size: 40, color: isDark ? AppColors.darkMuted : AppColors.muted),
                  const SizedBox(height: 10),
                  Text(
                    'لا يوجد طلاب مسجلون في هذه المجموعة بعد',
                    style: GoogleFonts.changa(fontSize: 13.5, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
                  AppButton(
                    label: 'إضافة أول طالب للمجموعة',
                    icon: Icons.add,
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AddEditStudentScreen(preselectedGroupId: _group.id),
                        ),
                      ).then((_) => _loadGroupData());
                    },
                  ),
                ],
              ),
            ),
          )
        else if (filtered.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: EmptyState.search(
                onClear: () {
                  setState(() {
                    _searchCtrl.clear();
                    _studentSearchQuery = '';
                    _paymentFilter = 'all';
                  });
                },
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (ctx, index) {
              final student = filtered[index];
              final status = statusMap[student.id];
              return _buildStudentItemTile(student, isDark, status, financeP, index: index)
                  .animate()
                  .fadeIn(duration: 200.ms, delay: Duration(milliseconds: 20 * (index % 8)))
                  .slideY(begin: 0.05, end: 0);
            },
          ),
      ],
    );
  }

  Widget _buildFilterTabsRow(bool isDark, int unpaidCount, int paidCount, int discountsCount) {
    final tabs = [
      {'key': 'all', 'label': 'الكل', 'count': _students.length, 'color': AppColors.primary},
      {'key': 'unpaid', 'label': 'غير مسدد', 'count': unpaidCount, 'color': AppColors.red},
      {'key': 'paid', 'label': 'مسدد', 'count': paidCount, 'color': const Color(0xFF10B981)},
      {'key': 'discounts', 'label': 'خصومات', 'count': discountsCount, 'color': const Color(0xFFD97706)},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: tabs.map((t) {
          final isSelected = _paymentFilter == t['key'];
          final count = t['count'] as int;
          final color = t['color'] as Color;

          return Padding(
            padding: const EdgeInsets.only(left: 6),
            child: InkWell(
              onTap: () => setState(() => _paymentFilter = t['key'] as String),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected ? color : Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? color : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t['label'] as String,
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                        color: isSelected
                            ? (color.computeLuminance() > 0.35 ? const Color(0xFF02120B) : Colors.white)
                            : (isDark ? AppColors.darkText : AppColors.ink),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (color.computeLuminance() > 0.35 ? Colors.black12 : Colors.white24)
                            : color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        ArabicNumbers.convert(count),
                        style: GoogleFonts.changa(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isSelected
                              ? (color.computeLuminance() > 0.35 ? const Color(0xFF02120B) : Colors.white)
                              : color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildStudentItemTile(
    StudentModel student,
    bool isDark,
    StudentPaymentStatus? paymentStatus,
    FinanceProvider financeP, {
    int index = 0,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final groupSummary = financeP.summaries.where((s) => s.groupId == _group.id).firstOrNull;
    final dueAmount = _effectiveDueForStudent(student, paymentStatus, groupSummary);
    final amountPaid = paymentStatus?.amountPaid ?? 0.0;
    final isExempt = student.isExempt;
    final isZeroSessionsNoDues = _isZeroSessionNoDues(student, paymentStatus, dueAmount);
    final isAdvanceSurplus = _isAdvanceSurplus(student, paymentStatus, dueAmount);
    final isPaid = !isExempt && !isZeroSessionsNoDues && !isAdvanceSurplus &&
        _isStudentPaid(student, paymentStatus, dueAmount);
    final isPartial = !isExempt && !isZeroSessionsNoDues && !isAdvanceSurplus &&
        amountPaid > 0 && amountPaid < dueAmount;
    final remaining = (dueAmount - amountPaid).clamp(0.0, double.infinity);

    final mutedColor = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final inkColor = isDark ? AppColors.darkText : AppColors.lightInk;
    final borderDefault = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final redColor = isDark ? AppColors.darkRed : AppColors.lightRed;
    final orangeColor = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final paidTonalColor = isDark ? AppColors.darkPrimary : AppColors.lightSecondary;

    final hasPhone = student.phone.isNotEmpty || student.parentPhone.isNotEmpty;
    final displayPhone = student.phone.isNotEmpty ? student.phone : student.parentPhone;
    final showPayCta = !isExempt &&
        !isPaid &&
        !isZeroSessionsNoDues &&
        !isAdvanceSurplus &&
        dueAmount > 0;

    // Fee subtitle text & color
    final String feeLabel;
    final Color feeColor;
    if (isExempt) {
      feeLabel = 'بدون رسوم شهرية';
      feeColor = mutedColor;
    } else if (isZeroSessionsNoDues) {
      feeLabel = 'لا توجد حصص مسجلة';
      feeColor = mutedColor;
    } else if (isAdvanceSurplus) {
      feeLabel = 'مدفوع ${ArabicNumbers.formatCurrency(amountPaid)} · بدون حصص مستحقة';
      feeColor = orangeColor;
    } else if (isPaid) {
      final paidDisplay = amountPaid > 0 ? amountPaid : dueAmount;
      feeLabel = 'مدفوع ${ArabicNumbers.formatCurrency(paidDisplay)}';
      feeColor = mutedColor;
    } else if (isPartial) {
      feeLabel =
          'مدفوع ${ArabicNumbers.convert(amountPaid.toInt())} · المطلوب: ${ArabicNumbers.formatCurrency(remaining)}';
      feeColor = orangeColor;
    } else {
      feeLabel = 'المطلوب: ${ArabicNumbers.formatCurrency(dueAmount)}';
      feeColor = redColor;
    }

    // Status pill widget
    final Widget statusPill;
    if (isExempt) {
      statusPill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCardAlt : AppColors.lightBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderDefault, width: 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.stars_rounded, size: 13, color: mutedColor),
            const SizedBox(width: 4),
            Text(
              'معفى',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.alexandria(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: mutedColor,
              ),
            ),
          ],
        ),
      );
    } else if (isZeroSessionsNoDues) {
      statusPill = Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _showPaymentOptionsSheet(student, dueAmount, paymentStatus, financeP),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCardAlt : AppColors.lightBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderDefault, width: 1.0),
            ),
            child: Text(
              'لا توجد حصص',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.alexandria(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: mutedColor,
              ),
            ),
          ),
        ),
      );
    } else if (isAdvanceSurplus) {
      statusPill = Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _showPaymentOptionsSheet(student, dueAmount, paymentStatus, financeP),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: orangeColor.withValues(alpha: isDark ? 0.14 : 0.10),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: orangeColor.withValues(alpha: 0.28), width: 1.0),
            ),
            child: Text(
              'رصيد مقدم',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.alexandria(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: orangeColor,
              ),
            ),
          ),
        ),
      );
    } else if (isPaid) {
      statusPill = Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _showPaymentOptionsSheet(student, dueAmount, paymentStatus, financeP),
          onLongPress: () => _handleQuickFullPay(student, dueAmount, financeP),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: paidTonalColor.withValues(alpha: isDark ? 0.14 : 0.10),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: paidTonalColor.withValues(alpha: isDark ? 0.30 : 0.25),
                width: 1.0,
              ),
            ),
            child: Text(
              'تم الدفع ✓',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.alexandria(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: paidTonalColor,
              ),
            ),
          ),
        ),
      );
    } else {
      final pillColor = isPartial ? orangeColor : redColor;
      final pillIcon = isPartial ? Icons.hourglass_top_rounded : Icons.payments_outlined;
      final pillText = isPartial
          ? 'باقي ${ArabicNumbers.convert(remaining.toInt())} ج'
          : 'غير مدفوع';
      statusPill = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: pillColor.withValues(alpha: isDark ? 0.14 : 0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: pillColor.withValues(alpha: 0.28), width: 1.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(pillIcon, size: 13, color: pillColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                pillText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.alexandria(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: pillColor,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final cardBorderColor = showPayCta
        ? redColor.withValues(alpha: isDark ? 0.35 : 0.28)
        : borderDefault;

    final card = Container(
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorderColor, width: 1.0),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => StudentDetailScreen(studentId: student.id),
              ),
            ).then((_) => _loadGroupData());
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Avatar + Name + Discount Tag + Status Pill
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: colorScheme.primary.withValues(alpha: 0.12),
                      child: Text(
                        student.name.isNotEmpty ? student.name[0] : 'ط',
                        style: GoogleFonts.changa(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                flex: 3,
                                child: Text(
                                  student.name,
                                  style: GoogleFonts.changa(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: inkColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (!isExempt && student.hasDiscount) ...[
                                const SizedBox(width: 6),
                                Flexible(
                                  flex: 2,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: orangeColor.withValues(alpha: isDark ? 0.16 : 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      student.discountType == 'percent'
                                          ? 'خصم ${ArabicNumbers.convert(student.discountAmount.toInt())}٪'
                                          : 'خصم ${ArabicNumbers.formatCurrency(student.discountAmount)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.alexandria(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: orangeColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              if (hasPhone) ...[
                                Icon(Icons.phone_android_rounded, size: 12, color: mutedColor),
                                const SizedBox(width: 4),
                                Flexible(
                                  flex: 4,
                                  child: Text(
                                    displayPhone,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textDirection: TextDirection.ltr,
                                    style: GoogleFonts.changa(fontSize: 11, color: mutedColor),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                flex: 5,
                                child: Text(
                                  feeLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.alexandria(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: feeColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: statusPill,
                    ),
                  ],
                ),

                // Bottom Action Bar: shown only when contact buttons or unpaid Pay CTA exist
                if (hasPhone || showPayCta) ...[
                  const SizedBox(height: 10),
                  Divider(height: 1, thickness: 0.7, color: borderDefault),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (hasPhone) ...[
                        Flexible(
                          fit: FlexFit.loose,
                          child: InkWell(
                            onTap: () => ContactHelper.showContactOptions(
                              context,
                              student,
                              isWhatsApp: true,
                              whatsappText:
                                  'السلام عليكم، رسالة بخصوص الطالب ${student.name} في مجموعة ${_group.name}',
                            ),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              height: 32,
                              padding: const EdgeInsets.symmetric(horizontal: 9),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.darkCardAlt : const Color(0xFFF3F6F4),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: borderDefault, width: 0.9),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 14,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'واتساب',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.alexandria(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: inkColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          fit: FlexFit.loose,
                          child: InkWell(
                            onTap: () => ContactHelper.showContactOptions(
                              context,
                              student,
                              isWhatsApp: false,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              height: 32,
                              padding: const EdgeInsets.symmetric(horizontal: 9),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.darkCardAlt : const Color(0xFFF3F6F4),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: borderDefault, width: 0.9),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.call_outlined, size: 14, color: colorScheme.primary),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      'اتصال',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.alexandria(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: inkColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (showPayCta) ...[
                        if (hasPhone) const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onLongPress: () =>
                                  _handleQuickFullPay(student, dueAmount, financeP),
                              onTap: () => _showPaymentOptionsSheet(
                                student,
                                dueAmount,
                                paymentStatus,
                                financeP,
                              ),
                              child: Container(
                                height: 32,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.payments_outlined,
                                      size: 14,
                                      color: colorScheme.onPrimary,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        'سداد ${ArabicNumbers.formatCurrency(isPartial ? remaining : dueAmount)}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.alexandria(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: colorScheme.onPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return index < 10 ? card.animateEntrance(index: index) : card;
  }

  Future<void> _handleQuickFullPay(StudentModel student, double due, FinanceProvider financeP) async {
    if (student.isExempt || due == 0) return;
    HapticFeedback.heavyImpact();
    // FIN-01: النتيجة تحدد هل سُجِّلت حركة جديدة فعلًا (المبلغ قد يكون مطابقًا للمحصل)
    final result = await financeP.setPaymentExact(
      studentId: student.id,
      groupId: _group.id,
      type: PaymentType.full,
      totalDue: due,
      exactAmountPaid: due,
    );
    if (!mounted) return;
    final isRecorded = result == PaymentSaveResult.recorded;
    AppSnackBar.show(
      context,
      message: isRecorded
          ? 'تم سداد كامل المبلغ للطالب ${student.name} (${ArabicNumbers.convert(due.toInt())} ج.م)'
          : 'هذا المبلغ مسجَّل بالفعل للطالب ${student.name} — لم تُسجَّل حركة جديدة',
      textStyle: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
      backgroundColor: isRecorded ? const Color(0xFF10B981) : const Color(0xFF0F766E),
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        label: 'تراجع',
        textColor: Colors.white,
        onPressed: () {
          financeP.cancelPayment(student.id, _group.id);
        },
      ),
    );
  }

  void _showPaymentOptionsSheet(
    StudentModel student,
    double due,
    StudentPaymentStatus? status,
    FinanceProvider financeP,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentMonth = financeP.month;
    final monthName = AppDateUtils.arabicMonth(currentMonth);
    final isPerSession = _isPerSessionStudent(student);
    final isPaid = _isStudentPaid(student, status, due);
    final amountPaid = status?.amountPaid ?? 0.0;
    final remaining = (due - amountPaid).clamp(0.0, double.infinity);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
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
            const SizedBox(height: 16),
            Text(
              'سداد مصاريف: ${student.name}',
              style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 16),
              textAlign: TextAlign.center,
            ),
            Text(
              isPerSession && due <= 0
                  ? 'شهر $monthName · المسدد: ${ArabicNumbers.formatCurrency(amountPaid)} (بدون حصص مستحقة)'
                  : 'شهر $monthName · المطلوب: ${ArabicNumbers.convert(due.toInt())} ج.م · المسدد: ${ArabicNumbers.convert(amountPaid.toInt())} ج.م',
              style: GoogleFonts.alexandria(color: isDark ? AppColors.darkMuted : AppColors.muted, fontSize: 12.5),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),

            // Option 1: Full Payment (only when due > 0)
            if (due > 0) ...[
              Material(
                color: isDark ? const Color(0xFF172B21) : const Color(0xFFF3F6F4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: 0.9),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isDark ? const Color(0xFF132B1F) : const Color(0xFFE8F4EE),
                    child: Icon(Icons.check_circle_rounded, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                  ),
                  title: Text('سداد بالكامل (${ArabicNumbers.convert(due.toInt())} ج.م)', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, color: isDark ? AppColors.darkText : AppColors.lightInk)),
                  subtitle: Text('تسجيل سداد كامل المبلغ المطلوب للشهر', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.lightMuted)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final result = await financeP.setPaymentExact(
                      studentId: student.id,
                      groupId: _group.id,
                      type: PaymentType.full,
                      totalDue: due,
                      exactAmountPaid: due,
                    );
                    if (!mounted) return;
                    final isRecorded = result == PaymentSaveResult.recorded;
                    final msg = isRecorded
                        ? 'تم تسجيل سداد كامل لـ ${student.name} (${ArabicNumbers.convert(due.toInt())} ج)'
                        : 'هذا المبلغ مسجَّل بالفعل لـ ${student.name} — لم تُسجَّل حركة جديدة';
                    if (isRecorded) {
                      AppToast.showSuccess(context, msg, belowAppBar: true);
                    } else {
                      AppToast.showInfo(context, msg, belowAppBar: true);
                    }
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],

            // Option 2: Partial Payment
            Material(
              color: isDark ? const Color(0xFF172B21) : const Color(0xFFF3F6F4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: 0.9),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isDark ? const Color(0xFF2A2216) : const Color(0xFFFBF6EE),
                  child: Icon(Icons.edit_note_rounded, color: isDark ? AppColors.darkOrange : AppColors.lightOrange),
                ),
                title: Text('دفع جزئي / إدخال مبلغ محدد', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, color: isDark ? AppColors.darkText : AppColors.lightInk)),
                subtitle: Text('إدخال المبلغ الذي سدده الطالب بدقة', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.lightMuted)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                onTap: () {
                  Navigator.pop(ctx);
                  _showPartialAmountDialog(student, due, amountPaid, financeP);
                },
              ),
            ),
            const SizedBox(height: 8),

            // Option 3: WhatsApp Receipt (If paid or partial)
            if (amountPaid > 0) ...[
              Material(
                color: isDark ? const Color(0xFF172B21) : const Color(0xFFF3F6F4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: 0.9),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isDark ? const Color(0xFF132B1F) : const Color(0xFFE8F4EE),
                    child: Icon(Icons.receipt_long_rounded, color: isDark ? AppColors.darkPrimary : AppColors.primary),
                  ),
                  title: Text('إرسال إيصال استلام واتساب', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, color: isDark ? AppColors.darkText : AppColors.lightInk)),
                  subtitle: Text('إرسال رسالة شكر وإيصال استلام رسمي لولي الأمر', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.lightMuted)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  onTap: () {
                    Navigator.pop(ctx);
                    final settings = context.read<SettingsProvider>();
                    final text = ContactHelper.formatTemplate(
                      settings.templatePaymentReceipt,
                      studentName: student.name,
                      groupName: _group.name,
                      month: monthName,
                      paid: ArabicNumbers.convert(amountPaid.toInt()),
                      remaining: remaining > 0 ? ArabicNumbers.convert(remaining.toInt()) : '0',
                      amount: ArabicNumbers.convert(amountPaid.toInt()),
                    );
                    ContactHelper.showContactOptions(
                      context,
                      student,
                      isWhatsApp: true,
                      whatsappText: text,
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],

            // Option 4: WhatsApp Reminder (If unpaid or partial and due > 0)
            if (!isPaid && !student.isExempt && due > 0) ...[
              Material(
                color: isDark ? const Color(0xFF172B21) : const Color(0xFFF3F6F4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: 0.9),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isDark ? const Color(0xFF16252B) : const Color(0xFFEEF5F8),
                    child: Icon(Icons.forward_to_inbox_rounded, color: isDark ? const Color(0xFF38BDF8) : const Color(0xFF2E6B7A)),
                  ),
                  title: Text('إرسال تذكير سداد لولي الأمر', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, color: isDark ? AppColors.darkText : AppColors.lightInk)),
                  subtitle: Text('تذكير لطيف بالمبلغ المتبقي عبر واتساب', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.lightMuted)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  onTap: () {
                    Navigator.pop(ctx);
                    final settings = context.read<SettingsProvider>();
                    final text = ContactHelper.formatTemplate(
                      settings.templatePayment,
                      studentName: student.name,
                      groupName: _group.name,
                      month: monthName,
                      amount: ArabicNumbers.convert(remaining.toInt()),
                    );
                    ContactHelper.showContactOptions(
                      context,
                      student,
                      isWhatsApp: true,
                      whatsappText: text,
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],

            // Option 5: Cancel / Reset Payment
            if (amountPaid > 0)
              Material(
                color: isDark ? const Color(0xFF221A1A) : const Color(0xFFFBF1EE),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: 0.9),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: isDark ? const Color(0xFF291A1A) : const Color(0xFFFBF1EE),
                    child: Icon(Icons.cancel_outlined, color: isDark ? AppColors.darkRed : AppColors.lightRed),
                  ),
                  title: Text('إلغاء السداد (تعيين كغير مدفوع)', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, color: isDark ? AppColors.darkRed : AppColors.lightRed)),
                  subtitle: Text('تصفير المبلغ المسدد لهذا الشهر', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.lightMuted)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  onTap: () {
                    Navigator.pop(ctx);
                    financeP.cancelPayment(student.id, _group.id);
                    AppToast.showInfo(
                      context,
                      'تم إلغاء سداد الطالب ${student.name}',
                      belowAppBar: true,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showPartialAmountDialog(
    StudentModel student,
    double due,
    double currentPaid,
    FinanceProvider financeP,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ctrl = TextEditingController(text: currentPaid > 0 ? currentPaid.toInt().toString() : '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('دفع جزئي: ${student.name}', style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              due > 0
                  ? 'المبلغ الكامل المطلوب: ${ArabicNumbers.convert(due.toInt())} ج.م'
                  : 'المسدد حالياً: ${ArabicNumbers.convert(currentPaid.toInt())} ج.م',
              style: GoogleFonts.alexandria(fontSize: 12.5, color: isDark ? AppColors.darkMuted : AppColors.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩.,٫]')),
              ],
              style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: 'المبلغ المدفوع (ج.م)',
                labelStyle: GoogleFonts.alexandria(fontSize: 13),
                prefixIcon: const Icon(Icons.payments_rounded, color: Color(0xFFD97706)),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('إلغاء', style: GoogleFonts.alexandria(color: isDark ? AppColors.darkMuted : AppColors.muted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              final val = FinanceCalculator.parseAmount(ctrl.text.trim()) ?? 0.0;
              if (val <= 0) return;
              Navigator.pop(ctx);
              final isFull = due > 0 ? val >= due : true;
              final finalAmount = due > 0 ? val.clamp(0.0, due) : val;
              financeP.setPaymentExact(
                studentId: student.id,
                groupId: _group.id,
                type: isFull ? PaymentType.full : PaymentType.partial,
                totalDue: due,
                exactAmountPaid: finalAmount,
              );
              AppToast.showSuccess(
                context,
                'تم تسجيل سداد ${ArabicNumbers.convert(finalAmount.toInt())} ج.م للطالب ${student.name}',
                belowAppBar: true,
              );
            },
            child: Text('حفظ المبلغ', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _openEditGroup(BuildContext ctx) {
    Navigator.push(
      ctx,
      MaterialPageRoute(builder: (_) => AddEditGroupScreen(group: _group)),
    ).then((_) {
      if (mounted) {
        context.read<GroupsProvider>().loadGroups();
        _loadGroupData();
      }
    });
  }

  void _showExportOptionsSheet(BuildContext ctx, GroupModel group) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;

    showModalBottomSheet(
      context: ctx,
      backgroundColor: Colors.transparent,
      builder: (bCtx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(ctx).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black12,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkPrimary.withValues(alpha: 0.15) : AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.picture_as_pdf_rounded, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تقارير المجموعة الرسمية',
                          style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'اختر نوع التقرير المطلوب لتصديره ومعاينته فوراً بصيغة PDF',
                          style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Option 1: Comprehensive Full Group Report
              _buildReportOptionTile(
                title: 'تقرير المجموعة الشامل والموسّع',
                subtitle: 'سجل كامل لمصفوفة الحضور والغياب، التسميع، الواجبات، الاختبارات، والتحصيل المالي',
                icon: Icons.auto_awesome_motion_rounded,
                color: AppColors.primary,
                isDark: isDark,
                onTap: () {
                  Navigator.pop(bCtx);
                  _exportComprehensiveGroupPdf(group);
                },
              ),
              const SizedBox(height: 10),

              // Option 2: Specific Exam Report
              _buildReportOptionTile(
                title: 'كشف نتائج اختبار محدد وترتيب الأوائل',
                subtitle: 'استخراج كشف رسمي لدرجات امتحان معين مع نسب النجاح وترتيب الطلاب',
                icon: Icons.military_tech_rounded,
                color: const Color(0xFFD97706),
                isDark: isDark,
                onTap: () {
                  Navigator.pop(bCtx);
                  _selectExamAndExport(group);
                },
              ),
              const SizedBox(height: 10),

              // Option 3: Financial Collection Report
              _buildReportOptionTile(
                title: 'كشف الاشتراكات والتحصيل المالي',
                subtitle: 'كشف مالي خاص باشتراكات طلاب المجموعة والمسددين والمتبقي عليهم',
                icon: Icons.account_balance_wallet_rounded,
                color: const Color(0xFF10B981),
                isDark: isDark,
                onTap: () {
                  Navigator.pop(bCtx);
                  _exportFinanceGroupPdf(group);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReportOptionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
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
                    style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Future<void> _exportComprehensiveGroupPdf(GroupModel group) async {
    final theme = PdfTheme.withPrimary(context.read<SettingsProvider>().pdfPrimaryColor);
    try {
      AppToast.showInfo(
        context,
        'جاري إنشاء تقرير المجموعة الشامل بصيغة PDF...',
        belowAppBar: true,
      );

      final db = DatabaseHelper();
      final studentsData = await db.query(AppConstants.tableStudents, where: 'group_id = ?', whereArgs: [group.id]);
      final students = studentsData.map((s) => StudentModel.fromMap(s)).toList();

      final attendanceData = await db.query(AppConstants.tableAttendance, where: 'group_id = ?', whereArgs: [group.id]);
      final attendance = attendanceData.map((a) => AttendanceModel.fromMap(a)).toList();

      final examsData = await db.query(AppConstants.tableExams, where: 'group_id = ?', whereArgs: [group.id]);
      final exams = examsData.map((e) => ExamModel.fromMap(e)).toList();

      final List<ExamResultModel> examResults = [];
      for (final exam in exams) {
        final resultsData = await db.query(AppConstants.tableExamResults, where: 'exam_id = ?', whereArgs: [exam.id]);
        examResults.addAll(resultsData.map((r) => ExamResultModel.fromMap(r)));
      }

      final paymentsData = await db.query(AppConstants.tablePayments, where: 'group_id = ?', whereArgs: [group.id]);
      final payments = paymentsData.map((p) => PaymentModel.fromMap(p)).toList();

      final file = await PdfGenerator.generateComprehensiveGroupReport(
        group: group,
        students: students,
        attendanceRecords: attendance,
        exams: exams,
        examResults: examResults,
        payments: payments,
        theme: theme,
      );

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PdfViewerScreen(
              file: file,
              title: 'التقرير الشامل: ${group.name}',
              defaultFileName: 'تقرير_شامل_${group.name}.pdf',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'فشل التصدير: $e', belowAppBar: true);
      }
    }
  }

  Future<void> _selectExamAndExport(GroupModel group) async {
    final db = DatabaseHelper();
    final examsData = await db.query(AppConstants.tableExams, where: 'group_id = ?', whereArgs: [group.id]);
    final exams = examsData.map((e) => ExamModel.fromMap(e)).toList();

    if (!mounted) return;

    if (exams.isEmpty) {
      AppToast.showWarning(
        context,
        'لا توجد اختبارات مسجلة لهذه المجموعة بعد',
        belowAppBar: true,
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (bCtx) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'اختر الاختبار لتصدير كشف درجاته',
                style: GoogleFonts.changa(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ...exams.map((ex) => ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.quiz_rounded, color: Color(0xFFD97706), size: 20),
                    ),
                    title: Text(ex.name, style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
                    subtitle: Text('الدرجة العظمى: ${ex.totalMarks.toInt()} | التاريخ: ${DateFormat("yyyy/MM/dd").format(ex.date)}', style: GoogleFonts.alexandria(fontSize: 11)),
                    trailing: const Icon(Icons.picture_as_pdf_rounded, color: AppColors.primary),
                    onTap: () {
                      Navigator.pop(bCtx);
                      _exportSpecificExamPdf(group, ex);
                    },
                  )),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportSpecificExamPdf(GroupModel group, ExamModel exam) async {
    final theme = PdfTheme.withPrimary(context.read<SettingsProvider>().pdfPrimaryColor);
    try {
      AppToast.showInfo(
        context,
        'جاري إنشاء كشف درجات الاختبار بصيغة PDF...',
        belowAppBar: true,
      );

      final db = DatabaseHelper();
      final studentsData = await db.query(AppConstants.tableStudents, where: 'group_id = ?', whereArgs: [group.id]);
      final students = studentsData.map((s) => StudentModel.fromMap(s)).toList();

      final resultsData = await db.query(AppConstants.tableExamResults, where: 'exam_id = ?', whereArgs: [exam.id]);
      final results = resultsData.map((r) => ExamResultModel.fromMap(r)).toList();

      final file = await PdfGenerator.generateExamReport(
        exam: exam,
        group: group,
        students: students,
        results: results,
        theme: theme,
      );

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PdfViewerScreen(
              file: file,
              title: 'كشف درجات: ${exam.name}',
              defaultFileName: 'كشف_درجات_${exam.name}.pdf',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'فشل التصدير: $e', belowAppBar: true);
      }
    }
  }

  Future<void> _exportFinanceGroupPdf(GroupModel group) async {
    try {
      AppToast.showInfo(
        context,
        'جاري التصدير المالي إلى PDF...',
        belowAppBar: true,
      );

      final db = DatabaseHelper();
      final studentsData = await db.query(AppConstants.tableStudents, where: 'group_id = ?', whereArgs: [group.id]);
      final students = studentsData.map((s) => StudentModel.fromMap(s)).toList();

      final attendanceData = await db.query(AppConstants.tableAttendance, where: 'group_id = ?', whereArgs: [group.id]);
      final attendance = attendanceData.map((a) => AttendanceModel.fromMap(a)).toList();

      final examsData = await db.query(AppConstants.tableExams, where: 'group_id = ?', whereArgs: [group.id]);
      final exams = examsData.map((e) => ExamModel.fromMap(e)).toList();

      final List<ExamResultModel> examResults = [];
      for (final exam in exams) {
        final resultsData = await db.query(AppConstants.tableExamResults, where: 'exam_id = ?', whereArgs: [exam.id]);
        examResults.addAll(resultsData.map((r) => ExamResultModel.fromMap(r)));
      }

      final paymentsData = await db.query(AppConstants.tablePayments, where: 'group_id = ?', whereArgs: [group.id]);
      final payments = paymentsData.map((p) => PaymentModel.fromMap(p)).toList();

      final file = await FinancePdfService().exportGroupToPdf(
        group: group,
        students: students,
        attendanceRecords: attendance,
        exams: exams,
        examResults: examResults,
        payments: payments,
      );

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PdfViewerScreen(
              file: file,
              title: 'التقرير المالي: ${group.name}',
              defaultFileName: 'financial_${group.name}.pdf',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(context, 'فشل التصدير: $e', belowAppBar: true);
      }
    }
  }

  Future<void> _handleMenuAction(String val, GroupsProvider groupsP, bool isPaused) async {
    if (val == 'toggle_pause') {
      if (isPaused) {
        await groupsP.restoreGroup(_group.id);
        if (!mounted) return;
        setState(() => _group = _group.copyWith(status: GroupStatus.active));
      } else {
        await groupsP.pauseGroup(_group.id);
        if (!mounted) return;
        setState(() => _group = _group.copyWith(status: GroupStatus.paused));
      }
    } else if (val == 'cancel_session') {
      CancelSessionSheet.show(context, group: _group);
    } else if (val == 'delete') {
      final deleted = await _confirmDelete(groupsP);
      if (!mounted) return;
      if (deleted) Navigator.pop(context);
    }
  }

  Future<bool> _confirmDelete(GroupsProvider provider) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'حذف المجموعة',
      message: 'هل أنت متأكد من حذف مجموعة "${_group.name}"؟ سيتم حذف جميع بياناتها وسجلاتها.',
      confirmLabel: 'حذف نهائي',
      danger: true,
    );
    if (confirmed == true) {
      await provider.deleteGroup(_group.id);
      return true;
    }
    return false;
  }
}

