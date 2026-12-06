import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/contact_helper.dart';
import '../../core/utils/date_helper.dart';
import '../../core/utils/pdf_generator.dart';
import '../../core/widgets/app_animations.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import '../../core/widgets/shared_widgets.dart';
import '../../core/widgets/pdf_viewer_screen.dart';
import '../../data/models/attendance_model.dart';
import '../../data/models/group_model.dart';
import '../../data/models/note_model.dart';
import '../../data/models/payment_model.dart';
import '../../data/models/student_model.dart';
import '../certificates/certificate_editor_screen.dart';
import '../finance/student_financial_details_screen.dart';
import '../groups/groups_provider.dart';
import '../settings/settings_provider.dart';
import '../../core/pdf/generation/pdf_theme.dart';
import '../notes/add_note_screen.dart';
import '../notes/notes_provider.dart';
import 'add_edit_student_screen.dart';
import 'students_provider.dart';

enum _SemanticPillTone { positive, warning, negative, info, neutral }

class StudentDetailScreen extends StatefulWidget {
  final String studentId;

  const StudentDetailScreen({super.key, required this.studentId});

  @override
  State<StudentDetailScreen> createState() => _StudentDetailScreenState();
}

class _StudentDetailScreenState extends State<StudentDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<StudentsProvider>().loadStudentDetail(widget.studentId);
    });
  }

  Future<void> _loadData() async {
    await context.read<StudentsProvider>().loadStudentDetail(widget.studentId);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _generatePdf(StudentDetailData detail, dynamic group) async {
    AppToast.showInfo(
      context,
      'جارٍ إنشاء تقرير شامل للطالب بصيغة PDF...',
      duration: const Duration(seconds: 1),
      belowAppBar: true,
    );
    try {
      final theme = PdfTheme.withPrimary(context.read<SettingsProvider>().pdfPrimaryColor);
      final file = await PdfGenerator.generateStudentReport(
        detail.student,
        detail.attendance,
        detail.examHistory,
        detail.notes,
        payments: detail.payments,
        group: group is GroupModel ? group : null,
        theme: theme,
      );
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PdfViewerScreen(
              file: file,
              title: 'تقرير الطالب: ${detail.student.name}',
              defaultFileName: 'تقرير_${detail.student.name}.pdf',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'حدث خطأ أثناء تصدير التقرير: $e',
          belowAppBar: true,
        );
      }
    }
  }

  Future<void> _showTransferDialog(StudentModel student) async {
    final groupsP = context.read<GroupsProvider>();
    final groups = groupsP.groups.where((g) => g.id != student.groupId).toList();
    final colorScheme = Theme.of(context).colorScheme;

    if (groups.isEmpty) {
      AppToast.showWarning(
        context,
        'لا توجد فصول/مجموعات أخرى لنقل الطالب إليها',
        belowAppBar: true,
      );
      return;
    }

    String? selectedGroupId = groups.first.id;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(Icons.swap_horiz_rounded, color: colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'نقل الطالب لفصل آخر',
                  style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('اختر الفصل أو المجموعة الجديدة للطالب "${student.name}":', style: GoogleFonts.alexandria(fontSize: 13)),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedGroupId,
                decoration: InputDecoration(
                  labelText: 'الفصل الجديد',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                items: groups.map((g) => DropdownMenuItem(
                  value: g.id,
                  child: Text(g.name, style: GoogleFonts.alexandria()),
                )).toList(),
                onChanged: (val) {
                  setDlgState(() => selectedGroupId = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('إلغاء', style: GoogleFonts.alexandria()),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                'تأكيد النقل',
                style: GoogleFonts.alexandria(
                  color: colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    if (confirm == true && selectedGroupId != null) {
      final studentsP = context.read<StudentsProvider>();
      await studentsP.transferStudentGroup(student.id, selectedGroupId!);
      if (!mounted) return;
      AppToast.showSuccess(
        context,
        'تم نقل الطالب إلى الفصل الجديد بنجاح',
        belowAppBar: true,
      );
      _loadData();
    }
  }

  Future<void> _archiveOrUnarchiveStudent(StudentModel student) async {
    final isArchived = student.status == StudentStatus.archived;
    final title = isArchived ? 'إلغاء أرشفة الطالب' : 'أرشفة الطالب';
    final message = isArchived
        ? 'هل تريد إعادة تفعيل حساب الطالب "${student.name}" واسترجاعه لقائمة الطلاب النشطين؟'
        : 'هل تريد أرشفة الطالب "${student.name}"؟ ستبقى جميع درجاته وحصصه محفوظة، ولن يظهر في القوائم النشطة.';
    final confirm = await ConfirmationDialog.show(
      context,
      title: title,
      message: message,
      confirmLabel: isArchived ? 'إلغاء الأرشفة' : 'أرشفة',
      danger: false,
    );

    if (!mounted) return;
    if (confirm == true) {
      final studentsP = context.read<StudentsProvider>();
      if (isArchived) {
        await studentsP.unarchiveStudent(student.id);
      } else {
        await studentsP.archiveStudent(student.id);
      }
      if (!mounted) return;
      AppToast.showSuccess(
        context,
        isArchived ? 'تم إلغاء أرشفة الطالب وتنشيطه' : 'تم نقل الطالب للأرشيف بنجاح',
        belowAppBar: true,
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final studentsP = context.watch<StudentsProvider>();
    final detail = studentsP.selectedStudentDetail;

    if (studentsP.detailLoading && detail == null) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
        ),
      );
    }
    if (detail == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('ملف الطالب')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: AppErrorState(
              message: 'تعذر العثور على بيانات هذا الطالب أو تم نقله لسلة المهملات',
              subtitle: 'يرجى التأكد من معرف الطالب أو إعادة المحاولة',
              onRetry: _loadData,
            ),
          ),
        ),
      );
    }

    final student = detail.student;
    final attendance = detail.attendance;
    final examHistory = detail.examHistory;
    final notes = detail.notes;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final groupsP = context.watch<GroupsProvider>();
    final group = groupsP.groups.where((g) => g.id == student.groupId).firstOrNull ??
        groupsP.pausedGroups.where((g) => g.id == student.groupId).firstOrNull;

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final warningCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'ملف الطالب',
          style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'تعديل البيانات',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AddEditStudentScreen(
                    student: student,
                    groups: groupsP.groups,
                  ),
                ),
              ).then((_) => _loadData());
            },
          ),
          IconButton(
            icon: const Icon(Icons.description_outlined),
            tooltip: 'تقرير الطالب',
            onPressed: () => _generatePdf(detail, group),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            tooltip: 'خيارات إضافية',
            color: theme.cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: cardBorder),
            ),
            onSelected: (val) {
              if (val == 'transfer') {
                _showTransferDialog(student);
              } else if (val == 'certificate') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CertificateEditorScreen(
                      initialStudent: student,
                      initialGroup: group,
                    ),
                  ),
                );
              } else if (val == 'archive') {
                _archiveOrUnarchiveStudent(student);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'transfer',
                child: Row(
                  children: [
                    Icon(Icons.swap_horiz_rounded, size: 20, color: colorScheme.primary),
                    const SizedBox(width: 8),
                    Text('نقل لمجموعة أخرى', style: GoogleFonts.alexandria(color: colorScheme.onSurface)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'certificate',
                child: Row(
                  children: [
                    Icon(Icons.workspace_premium_outlined, size: 20, color: warningCol),
                    const SizedBox(width: 8),
                    Text('إصدار شهادة تقدير', style: GoogleFonts.alexandria(color: colorScheme.onSurface)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'archive',
                child: Row(
                  children: [
                    Icon(
                      student.status == StudentStatus.archived
                          ? Icons.unarchive_outlined
                          : Icons.archive_outlined,
                      size: 20,
                      color: warningCol,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      student.status == StudentStatus.archived ? 'إلغاء الأرشفة' : 'أرشفة الطالب',
                      style: GoogleFonts.alexandria(color: warningCol),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. Flexible Student Profile Header Card
          _buildProfileHeader(student, group, isDark)
              .animate()
              .fadeIn(duration: 250.ms)
              .slideY(begin: 0.05, end: 0),

          // 2. Styled Segmented TabBar
          _buildStyledTabBar(isDark),

          // 3. Tab Views Content
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                _buildAttendanceTab(isDark, attendance),
                _buildExamsTab(isDark, examHistory),
                _buildInfoTab(student, group, isDark, detail.payments),
                _buildNotesTab(isDark, notes),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // 1. PROFILE HEADER CARD (Clean, slim, balanced hero card)
  // -------------------------------------------------------------
  Widget _buildProfileHeader(StudentModel student, dynamic group, bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final warningCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final hasPhone = student.phone.isNotEmpty || student.parentPhone.isNotEmpty;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Row: Avatar + Name + Inline Group & Subject
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Hero(
                tag: 'student_avatar_${student.id}',
                flightShuttleBuilder: AppHeroHelper.flightShuttleBuilder,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: primaryCol,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      student.name.isNotEmpty ? student.name[0] : 'ط',
                      style: GoogleFonts.changa(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: onPrimaryCol,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.name,
                      maxLines: 2,
                      softWrap: true,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.changa(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                        height: 1.25,
                      ),
                    ),
                    if (group != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        (group.subject != null && group.subject!.isNotEmpty)
                            ? '${group.name}  |  ${group.subject!}'
                            : group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.alexandria(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: mutedCol,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          // Discount / Exemption Banner (if active)
          if (student.hasDiscount) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: student.isExempt
                    ? primaryCol.withValues(alpha: isDark ? 0.14 : 0.08)
                    : warningCol.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: student.isExempt
                      ? primaryCol.withValues(alpha: 0.25)
                      : warningCol.withValues(alpha: 0.28),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    student.isExempt ? Icons.verified_rounded : Icons.loyalty_rounded,
                    size: 18,
                    color: student.isExempt ? primaryCol : warningCol,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          student.isExempt
                              ? 'طالب معفى من المصروفات تماماً ${student.discountReason.isNotEmpty ? "(${student.discountReason})" : ""}'
                              : 'خصم خاص: ${ArabicNumbers.convert(student.discountDescription)}',
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: student.isExempt ? primaryCol : warningCol,
                          ),
                        ),
                        if (group != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            () {
                              final basePrice = group.isPerSession
                                  ? group.sessionPrice
                                  : group.monthlyPrice;
                              final unitSuffix = group.isPerSession ? ' / حصة' : '';
                              return student.isExempt
                                  ? 'السعر الأصلي للمجموعة: ${ArabicNumbers.formatCurrency(basePrice)}$unitSuffix · المطلوب: ٠ ج.م'
                                  : 'السعر الأصلي: ${ArabicNumbers.formatCurrency(basePrice)}$unitSuffix · المطلوب بعد الخصم: ${ArabicNumbers.formatCurrency(student.calculateDueAmount(basePrice))}$unitSuffix';
                            }(),
                            style: GoogleFonts.alexandria(
                              fontSize: 10.5,
                              color: mutedCol,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          Divider(height: 1, color: cardBorder),
          const SizedBox(height: 10),

          // Bottom Row: Points & Level (right) + Soft Tonal Actions (left)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF332612) : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark
                              ? const Color(0xFF78350F).withValues(alpha: 0.45)
                              : const Color(0xFFFDE68A),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star_rounded, size: 15, color: warningCol),
                          const SizedBox(width: 4),
                          Text(
                            '${ArabicNumbers.convert(student.points)} نقطة',
                            style: GoogleFonts.changa(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.05),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        student.levelLabel,
                        style: GoogleFonts.alexandria(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface.withValues(alpha: 0.8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Unified 36x36 Borderless Soft-Tonal Rounded Action Buttons
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasPhone) ...[
                    TonalIconButton(
                      icon: Icons.phone_outlined,
                      tooltip: 'اتصال هاتفي',
                      size: 36,
                      iconSize: 18,
                      borderRadius: 10,
                      onTap: () => ContactHelper.showContactOptions(
                        context,
                        student,
                        isWhatsApp: false,
                      ),
                    ),
                    const SizedBox(width: 6),
                    TonalIconButton(
                      icon: Icons.chat_bubble_outline_rounded,
                      tooltip: 'مراسلة واتساب',
                      size: 36,
                      iconSize: 18,
                      borderRadius: 10,
                      onTap: () => ContactHelper.showWhatsAppTemplateSheet(
                        context,
                        student,
                        groupName: group?.name,
                        dueAmount: group != null
                            ? (group.isPerSession
                                ? student.calculateDueAmount(group.sessionPrice)
                                : student.calculateDueAmount(group.monthlyPrice))
                            : null,
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  TonalIconButton(
                    icon: Icons.workspace_premium_outlined,
                    tooltip: 'إصدار شهادة تقدير',
                    size: 36,
                    iconSize: 18.5,
                    borderRadius: 10,
                    color: warningCol,
                    backgroundColor: warningCol.withValues(alpha: isDark ? 0.16 : 0.12),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CertificateEditorScreen(
                            initialStudent: student,
                            initialGroup: group,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // 2. STYLED 4-TAB SEGMENTED CONTROL (Zero clipping, zero black line)
  // -------------------------------------------------------------
  Widget _buildStyledTabBar(bool isDark) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    const labels = ['الحضور', 'الاختبارات', 'البيانات', 'الملاحظات'];
    final labelStyle = GoogleFonts.alexandria(
      fontSize: 12.5,
      fontWeight: FontWeight.bold,
    );

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: TabBar(
        controller: _tabCtrl,
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
        indicator: BoxDecoration(
          color: primaryCol,
          borderRadius: BorderRadius.circular(10),
        ),
        labelColor: onPrimaryCol,
        unselectedLabelColor: mutedCol,
        labelStyle: labelStyle,
        unselectedLabelStyle: labelStyle.copyWith(fontWeight: FontWeight.w500),
        tabs: labels
            .map(
              (text) => Tab(
                height: 36,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(text, maxLines: 1),
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  String _formatArabicShortDate(DateTime dt) {
    return '${ArabicNumbers.convert(dt.day)} ${AppDateUtils.arabicMonthName(dt.month)} ${ArabicNumbers.convert(dt.year)}';
  }

  String _formatCleanScore(double value) {
    final raw = value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
    return ArabicNumbers.convert(raw);
  }

  ({Color bg, Color border, Color text}) _resolveSemanticPillPalette(
    _SemanticPillTone tone,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final primaryCol = theme.colorScheme.primary;
    final warnColor = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final negColor = isDark ? AppColors.darkRed : AppColors.lightRed;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    const infoColor = Color(0xFF0284C7);

    return switch (tone) {
      _SemanticPillTone.positive => (
          bg: primaryCol.withValues(alpha: isDark ? 0.14 : 0.10),
          border: primaryCol.withValues(alpha: isDark ? 0.30 : 0.25),
          text: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
        ),
      _SemanticPillTone.warning => (
          bg: warnColor.withValues(alpha: isDark ? 0.14 : 0.10),
          border: warnColor.withValues(alpha: isDark ? 0.30 : 0.25),
          text: isDark ? AppColors.darkOrange : const Color(0xFF92400E),
        ),
      _SemanticPillTone.negative => (
          bg: negColor.withValues(alpha: isDark ? 0.14 : 0.10),
          border: negColor.withValues(alpha: isDark ? 0.30 : 0.25),
          text: isDark ? AppColors.darkRed : const Color(0xFFB43222),
        ),
      _SemanticPillTone.info => (
          bg: infoColor.withValues(alpha: isDark ? 0.16 : 0.10),
          border: infoColor.withValues(alpha: isDark ? 0.32 : 0.24),
          text: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0369A1),
        ),
      _SemanticPillTone.neutral => (
          bg: theme.colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.04),
          border: cardBorder,
          text: isDark ? AppColors.darkMuted : AppColors.lightMuted,
        ),
    };
  }

  _SemanticPillTone _resolveRatingTone(String value) {
    if (value.contains('ضعيف') || value.contains('لم') || value.contains('غير')) {
      return _SemanticPillTone.negative;
    }
    if (value.contains('مقبول') || value.contains('ناقص') || value.contains('متوسط')) {
      return _SemanticPillTone.warning;
    }
    if (value.contains('ممتاز') ||
        value.contains('متفوق') ||
        value.contains('جيد') ||
        value.contains('تفاعل') ||
        value.contains('مشارك')) {
      return _SemanticPillTone.positive;
    }
    return _SemanticPillTone.neutral;
  }

  Widget _buildSemanticTag(
    String label,
    _SemanticPillTone tone,
    bool isDark, {
    double fontSize = 10.5,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  }) {
    final palette = _resolveSemanticPillPalette(tone, isDark);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(8),
        border: tone == _SemanticPillTone.neutral
            ? Border.all(color: palette.border, width: 0.8)
            : null,
      ),
      child: Text(
        label,
        style: GoogleFonts.alexandria(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          color: palette.text,
        ),
      ),
    );
  }

  Widget _buildAttendanceSummaryColumn({
    required String label,
    required String value,
    required Color valueColor,
    required Color labelColor,
    TextDirection? valueDirection,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            textDirection: valueDirection,
            style: GoogleFonts.changa(
              fontSize: 19.5,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GoogleFonts.alexandria(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: labelColor,
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // TAB 1: ATTENDANCE & DAILY FOLLOW-UP LOG
  // -------------------------------------------------------------
  Widget _buildAttendanceTab(bool isDark, List<AttendanceModel> attendance) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final errorCol = colorScheme.error;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    if (attendance.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_busy_outlined, size: 54, color: mutedCol),
            const SizedBox(height: 12),
            Text(
              'مفيش سجلات حضور للطالب لسه',
              style: GoogleFonts.changa(fontSize: 15, color: mutedCol),
            ),
          ],
        ),
      );
    }

    final presentCount = attendance.where((a) => a.status == AttendanceStatus.present).length;
    final absentCount = attendance.where((a) => a.status == AttendanceStatus.absent).length;
    final total = attendance.length;
    final rate = total > 0 ? (presentCount / total * 100).round() : 0;

    // Sort by date descending (most recent session first)
    final sorted = List<AttendanceModel>.from(attendance)..sort((a, b) => b.date.compareTo(a.date));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      children: [
        // 1. Unified 3-column summary card (clear 19.5sp numerals, 1px vertical dividers)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _buildAttendanceSummaryColumn(
                  label: 'نسبة الالتزام',
                  value: '${ArabicNumbers.convert(rate)}٪',
                  valueDirection: TextDirection.rtl,
                  valueColor: primaryCol,
                  labelColor: mutedCol,
                ),
                VerticalDivider(width: 1, thickness: 1, indent: 4, endIndent: 4, color: cardBorder),
                _buildAttendanceSummaryColumn(
                  label: 'حضور',
                  value: ArabicNumbers.convert(presentCount),
                  valueColor: primaryCol,
                  labelColor: mutedCol,
                ),
                VerticalDivider(width: 1, thickness: 1, indent: 4, endIndent: 4, color: cardBorder),
                _buildAttendanceSummaryColumn(
                  label: 'غياب',
                  value: ArabicNumbers.convert(absentCount),
                  valueColor: absentCount > 0 ? errorCol : mutedCol,
                  labelColor: mutedCol,
                ),
              ],
            ),
          ),
        ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.05, end: 0),
        const SizedBox(height: 14),

        // Section header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'سجل الحصص والمتابعة اليومية بالأيام',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold, color: colorScheme.onSurface),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${ArabicNumbers.convert(sorted.length)} حصة',
              style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: mutedCol),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 2. Comprehensive Daily Session Cards
        ...sorted.indexed.map((entry) {
          final record = entry.$2;
          final dateStr = ArabicNumbers.convert(AppDateUtils.formatArabicDate(record.date));
          final _SemanticPillTone statusTone;
          final String statusText;
          final IconData statusIcon;

          switch (record.status) {
            case AttendanceStatus.present:
              statusTone = _SemanticPillTone.positive;
              statusText = 'حاضر';
              statusIcon = Icons.check_circle_rounded;
              break;
            case AttendanceStatus.absent:
              statusTone = _SemanticPillTone.negative;
              statusText = 'غائب';
              statusIcon = Icons.cancel_rounded;
              break;
            case AttendanceStatus.excused:
              statusTone = _SemanticPillTone.info;
              statusText = 'مستأذن';
              statusIcon = Icons.info_rounded;
              break;
            case AttendanceStatus.cancelled:
              statusTone = _SemanticPillTone.warning;
              statusText = 'ملغاة';
              statusIcon = Icons.event_busy_rounded;
              break;
          }
          final statusPalette = _resolveSemanticPillPalette(statusTone, isDark);

          // Homework text & semantic tone
          String hwText = 'لا يوجد واجب';
          _SemanticPillTone hwTone = _SemanticPillTone.neutral;
          if (record.homeworkStatus == 'done' || record.homeworkDone) {
            hwText = 'واجب كامل';
            hwTone = _SemanticPillTone.positive;
          } else if (record.homeworkStatus == 'partial') {
            hwText = 'واجب ناقص';
            hwTone = _SemanticPillTone.warning;
          } else if (record.homeworkStatus == 'notDone') {
            hwText = 'لم يُسلَم';
            hwTone = _SemanticPillTone.negative;
          }

          final hasRecitation = record.recitationRating != 'none' && record.recitationRating.isNotEmpty;
          final hasParticipation = record.participation != 'none' && record.participation.isNotEmpty;
          final hasNote = record.note.isNotEmpty;

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: record.status == AttendanceStatus.absent
                    ? errorCol.withValues(alpha: 0.35)
                    : cardBorder,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.14 : 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Date + Attendance Status Badge
                Row(
                  children: [
                    Icon(statusIcon, color: statusPalette.text, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        dateStr,
                        style: GoogleFonts.alexandria(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    _buildSemanticTag(
                      statusText,
                      statusTone,
                      isDark,
                      fontSize: 11,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                  ],
                ),

                // Metrics Row: Homework, Recitation, Participation Pills
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildSemanticTag(hwText, hwTone, isDark),
                    if (hasRecitation)
                      _buildSemanticTag(
                        'تسميع: ${record.recitationRating}',
                        _resolveRatingTone(record.recitationRating),
                        isDark,
                      ),
                    if (hasParticipation)
                      _buildSemanticTag(
                        record.participation,
                        _resolveRatingTone(record.participation),
                        isDark,
                      ),
                  ],
                ),

                // Note bubble (if exists)
                if (hasNote) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withValues(alpha: isDark ? 0.06 : 0.04),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: cardBorder),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.note_outlined, size: 13, color: mutedCol),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            record.note,
                            style: GoogleFonts.alexandria(
                              fontSize: 11,
                              color: mutedCol,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ).animate().fadeIn(duration: 200.ms, delay: Duration(milliseconds: 20 * (entry.$1 % 8))).slideY(begin: 0.05, end: 0);
        }),
      ],
    );
  }

  // -------------------------------------------------------------
  // TAB 2: EXAMS (Clean integers without .0 & Eastern Arabic dates)
  // -------------------------------------------------------------
  Widget _buildExamsTab(bool isDark, List<Map<String, dynamic>> examHistory) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final errorCol = colorScheme.error;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    if (examHistory.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.assignment_outlined, size: 54, color: mutedCol),
            const SizedBox(height: 12),
            Text('لا توجد نتائج اختبارات مسجلة', style: GoogleFonts.changa(fontSize: 15, color: mutedCol)),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      itemCount: examHistory.length,
      separatorBuilder: (_, index) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final exam = examHistory[idx];
        final examName = exam['name']?.toString() ?? 'اختبار';
        final num? rawMarks = exam['marks'] as num?;
        final num? rawTotal = (exam['total_marks'] as num?) ?? (exam['total'] as num?);
        final totalMarks = rawTotal?.toDouble() ?? 100.0;
        final marks = rawMarks?.toDouble();
        final percent = (marks != null && totalMarks > 0) ? (marks / totalMarks * 100) : null;
        final date = exam['date'] != null ? DateTime.tryParse(exam['date'].toString()) : null;
        final dateStr = date != null ? _formatArabicShortDate(date) : '';

        final isPass = (percent ?? 0) >= 50;
        final statusColor = isPass ? primaryCol : errorCol;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: isDark ? 0.16 : 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isPass ? Icons.emoji_events_rounded : Icons.warning_amber_rounded,
                  color: statusColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      examName,
                      style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold, color: colorScheme.onSurface),
                      softWrap: true,
                    ),
                    if (dateStr.isNotEmpty)
                      Text(
                        dateStr,
                        style: GoogleFonts.alexandria(fontSize: 11, color: mutedCol),
                      ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Score badge (no unnecessary .0, proper RTL %)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (marks != null) ...[
                    Text(
                      '${_formatCleanScore(marks)} / ${_formatCleanScore(totalMarks)}',
                      style: GoogleFonts.changa(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                    if (percent != null)
                      Text(
                        '${ArabicNumbers.convert(percent.round())}٪ · ${isPass ? "ناجح" : "راسب"}',
                        textDirection: TextDirection.rtl,
                        style: GoogleFonts.alexandria(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                  ] else ...[
                    Text(
                      'لم تُرصد بعد',
                      style: GoogleFonts.alexandria(fontSize: 12, color: mutedCol),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ).animate().fadeIn(duration: 200.ms, delay: Duration(milliseconds: 25 * (idx % 8))).slideY(begin: 0.05, end: 0);
      },
    );
  }

  // -------------------------------------------------------------
  // TAB 3: INFO / DATA & CONSOLIDATED FINANCE SUMMARY
  // -------------------------------------------------------------
  Widget _buildInfoTab(StudentModel student, dynamic group, bool isDark, List<PaymentModel> payments) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    final sortedPayments = List<PaymentModel>.from(payments)
      ..sort((a, b) => b.date.compareTo(a.date));
    final recentPayments = sortedPayments.take(2).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
      children: [
        _buildInfoCard(
          title: 'أرقام وبيانات الاتصال',
          icon: Icons.contacts_rounded,
          isDark: isDark,
          children: [
            _buildPhoneContactTile(
              label: 'رقم هاتف الطالب',
              phone: student.phone,
              icon: Icons.phone_android_rounded,
              isDark: isDark,
              primaryCol: primaryCol,
              onCall: student.phone.isNotEmpty
                  ? () => ContactHelper.showContactOptions(context, student, isWhatsApp: false)
                  : null,
              onWhatsApp: student.phone.isNotEmpty
                  ? () => ContactHelper.showWhatsAppTemplateSheet(context, student, groupName: group?.name)
                  : null,
            ),
            const SizedBox(height: 8),
            _buildPhoneContactTile(
              label: 'رقم هاتف ولي الأمر',
              phone: student.parentPhone,
              icon: Icons.family_restroom_rounded,
              isDark: isDark,
              primaryCol: primaryCol,
              onCall: student.parentPhone.isNotEmpty
                  ? () => ContactHelper.showContactOptions(context, student, isWhatsApp: false)
                  : null,
              onWhatsApp: student.parentPhone.isNotEmpty
                  ? () => ContactHelper.showWhatsAppTemplateSheet(context, student, groupName: group?.name)
                  : null,
            ),
          ],
        ),

        const SizedBox(height: 14),

        _buildInfoCard(
          title: 'المجموعة والدراسة',
          icon: Icons.school_rounded,
          isDark: isDark,
          children: [
            _buildInfoRow('المجموعة', group?.name ?? 'بدون مجموعة', isDark),
            if (group?.subject != null) ...[
              const Divider(height: 16),
              _buildInfoRow('المادة الدراسية', group.subject!, isDark),
            ],
            const Divider(height: 16),
            _buildInfoRow('المستوى الأكاديمي', student.levelLabel, isDark),
            const Divider(height: 16),
            _buildInfoRow('تاريخ التسجيل', _formatArabicShortDate(student.createdAt), isDark),
          ],
        ),

        const SizedBox(height: 14),

        // Single Consolidated Finance & Subscription Card
        _buildInfoCard(
          title: 'الماليات والاشتراك',
          icon: Icons.account_balance_wallet_rounded,
          isDark: isDark,
          children: [
            _buildInfoRow(
              'طريقة الدفع للمجموعة',
              (group?.isPerSession ?? false)
                  ? 'دفع بالحصة (${ArabicNumbers.formatCurrency(group?.sessionPrice ?? 0)})'
                  : 'دفع شهري (${ArabicNumbers.formatCurrency(group?.monthlyPrice ?? 0)})',
              isDark,
            ),
            if (student.hasDiscount) ...[
              const Divider(height: 16),
              _buildInfoRow(
                'الخصم المالي',
                student.isExempt
                    ? 'إعفاء كامل (مجاني)'
                    : (student.isSiblingDiscount
                        ? 'خصم أخوة (${ArabicNumbers.formatCurrency(student.discountAmount)}) مع ${student.siblingName ?? "طالب"}'
                        : (student.discountType == 'percent'
                            ? 'خصم ${ArabicNumbers.formatPercent(student.discountAmount.round())}'
                            : 'خصم ${ArabicNumbers.formatCurrency(student.discountAmount)}')),
                isDark,
              ),
              if (student.discountReason.isNotEmpty) ...[
                const Divider(height: 16),
                _buildInfoRow('سبب الخصم', student.discountReason, isDark),
              ],
            ],
            if (student.specialNote.isNotEmpty) ...[
              const Divider(height: 16),
              _buildInfoRow('ملاحظة خاصة', student.specialNote, isDark),
            ],

            if (recentPayments.isNotEmpty) ...[
              const Divider(height: 20),
              Text(
                'آخر المدفوعات المسجلة',
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: mutedCol,
                ),
              ),
              const SizedBox(height: 8),
              ...recentPayments.map((p) {
                final tone = p.isPaid
                    ? _SemanticPillTone.positive
                    : (p.isPartial ? _SemanticPillTone.warning : _SemanticPillTone.negative);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withValues(alpha: isDark ? 0.06 : 0.04),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: cardBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${AppDateUtils.arabicMonthName(p.month)} ${ArabicNumbers.convert(p.year)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.alexandria(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                _formatArabicShortDate(p.date),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.alexandria(fontSize: 11, color: mutedCol),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildSemanticTag(
                          '${ArabicNumbers.formatCurrency(p.amount)} · ${p.type.label}',
                          tone,
                          isDark,
                          fontSize: 11.5,
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],

            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => StudentFinancialDetailsScreen(
                        student: student,
                        initialGroupId: student.groupId,
                      ),
                    ),
                  ).then((_) => _loadData());
                },
                icon: const Icon(Icons.account_balance_wallet_rounded, size: 18),
                label: Text(
                  'كشف الحساب الكامل',
                  style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryCol,
                  foregroundColor: onPrimaryCol,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoCard({
    required String title,
    required IconData icon,
    required bool isDark,
    required List<Widget> children,
  }) {
    final theme = Theme.of(context);
    final primaryCol = theme.colorScheme.primary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: primaryCol, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.changa(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: primaryCol,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ).animate().fadeIn(duration: 250.ms).slideY(begin: 0.05, end: 0);
  }

  Widget _buildPhoneContactTile({
    required String label,
    required String phone,
    required IconData icon,
    required bool isDark,
    required Color primaryCol,
    required VoidCallback? onCall,
    required VoidCallback? onWhatsApp,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final hasPhone = phone.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.onSurface.withValues(alpha: isDark ? 0.06 : 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: primaryCol.withValues(alpha: isDark ? 0.16 : 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: primaryCol, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.alexandria(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: mutedCol,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    hasPhone ? phone : 'غير مسجل',
                    textDirection: TextDirection.ltr,
                    style: GoogleFonts.changa(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                      color: hasPhone ? colorScheme.onSurface : mutedCol,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (hasPhone) ...[
            TonalIconButton(
              icon: Icons.phone_outlined,
              tooltip: 'اتصال هاتفي',
              size: 36,
              iconSize: 18,
              borderRadius: 10,
              onTap: onCall,
            ),
            const SizedBox(width: 6),
            TonalIconButton(
              icon: Icons.chat_bubble_outline_rounded,
              tooltip: 'مراسلة واتساب',
              size: 36,
              iconSize: 18,
              borderRadius: 10,
              onTap: onWhatsApp,
            ),
            const SizedBox(width: 6),
            TonalIconButton(
              icon: Icons.copy_rounded,
              tooltip: 'نسخ الرقم',
              size: 36,
              iconSize: 17,
              borderRadius: 10,
              color: mutedCol,
              backgroundColor: colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.05),
              onTap: () {
                Clipboard.setData(ClipboardData(text: phone));
                AppToast.showSuccess(
                  context,
                  'تم نسخ الرقم ($phone)',
                  duration: const Duration(seconds: 1),
                  belowAppBar: true,
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, bool isDark) {
    final colorScheme = Theme.of(context).colorScheme;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.alexandria(fontSize: 13, color: mutedCol),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                value.isNotEmpty ? value : 'غير مسجل',
                textAlign: TextAlign.end,
                softWrap: true,
                textDirection: RegExp(r'^[0-9]').hasMatch(value) ? TextDirection.ltr : null,
                style: GoogleFonts.changa(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // TAB 4: NOTES (Clean Arabic 12h timestamps & crisp cards)
  // -------------------------------------------------------------
  Widget _buildNotesTab(bool isDark, List<NoteModel> notes) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final errorCol = colorScheme.error;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: AppScaleButton(
        onTap: _showAddNoteDialog,
        child: IgnorePointer(
          child: FloatingActionButton.extended(
            onPressed: () {},
            backgroundColor: primaryCol,
            icon: Icon(Icons.add_rounded, color: onPrimaryCol),
            label: Text(
              'إضافة ملاحظة',
              style: GoogleFonts.changa(
                fontWeight: FontWeight.bold,
                color: onPrimaryCol,
              ),
            ),
          ),
        ),
      ),
      body: notes.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.note_alt_outlined, size: 54, color: mutedCol),
                  const SizedBox(height: 12),
                  Text(
                    'لا توجد ملاحظات مسجلة لهذا الطالب',
                    style: GoogleFonts.changa(fontSize: 15, color: mutedCol),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              itemCount: notes.length,
              separatorBuilder: (_, index) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final note = notes[idx];
                final dateTimeStr =
                    '${_formatArabicShortDate(note.createdAt)} · ${ArabicNumbers.formatTime(note.createdAt)}';

                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              dateTimeStr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.alexandria(fontSize: 11.5, color: mutedCol),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'حذف الملاحظة',
                            icon: Icon(Icons.delete_outline_rounded, size: 18, color: errorCol),
                            onPressed: () async {
                              await context.read<NotesProvider>().deleteNote(note.id);
                              _loadData();
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        note.content,
                        style: GoogleFonts.alexandria(
                          fontSize: 13.5,
                          height: 1.45,
                          color: colorScheme.onSurface,
                        ),
                        softWrap: true,
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 200.ms, delay: Duration(milliseconds: 25 * (idx % 8))).slideY(begin: 0.05, end: 0);
              },
            ),
    );
  }

  void _showAddNoteDialog() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddNoteScreen(
          initialStudentId: widget.studentId,
        ),
      ),
    );
    if (result == true) {
      _loadData();
    }
  }
}

