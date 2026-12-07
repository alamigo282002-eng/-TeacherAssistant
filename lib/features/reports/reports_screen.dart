import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';
import '../certificates/certificate_editor_screen.dart';
import '../certificates/certificates_screen.dart';
import '../exams/exams_screen.dart';
import '../finance/finance_screen.dart';
import '../notes/notes_screen.dart';
import '../settings/backup_screen.dart';
import '../settings/cloud_backup_provider.dart';
import '../settings/settings_screen.dart';
import '../students/student_detail_screen.dart';
import 'activity_logs_screen.dart';
import 'reports_provider.dart';
import 'screens/attendance_reports_screen.dart';
import '../pdf_exam/pdf_exams_list_screen.dart';
import '../online_quiz/screens/online_quizzes_list_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ReportsProvider>().loadReportsData(silent: true);
    });
  }

  Future<void> _navigateAndRefresh(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (!mounted) return;
    context.read<ReportsProvider>().loadReportsData(silent: true);
  }

  Future<void> _openReport(String title, Widget content, bool isDark) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          appBar: AppBar(
            backgroundColor: isDark
                ? AppColors.darkCard
                : Theme.of(context).primaryColor,
            foregroundColor: const Color(0xFFF3EBD6),
            title: Text(
              title,
              style: GoogleFonts.changa(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFF3EBD6),
              ),
            ),
          ),
          body: content,
        ),
      ),
    );
    if (!mounted) return;
    context.read<ReportsProvider>().loadReportsData(silent: true);
  }

  T? _maybeWatch<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: true);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cloud = _maybeWatch<CloudBackupProvider>(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
          children: [
            // Header
            _buildHeader(isDark),
            const SizedBox(height: 18),

            // Section 1: المتابعة والتقارير
            _SectionGroup(
              title: 'المتابعة والتقارير',
              isDark: isDark,
              children: [
                _SectionTile(
                  title: 'الماليات والاشتراكات',
                  subtitle: 'متابعة الاشتراكات والمصروفات وكشوف الحساب',
                  icon: Icons.account_balance_wallet_rounded,
                  sectionColor: isDark
                      ? const Color(0xFF10B981)
                      : const Color(0xFF059669),
                  onTap: () =>
                      _navigateAndRefresh(const FinanceScreen()),
                  isDark: isDark,
                ),
                _buildTileDivider(isDark),
                _SectionTile(
                  title: 'تقارير الحضور والغياب',
                  subtitle: 'سجل الحصص ونسب الالتزام والغياب',
                  icon: Icons.calendar_month_rounded,
                  sectionColor: isDark
                      ? const Color(0xFF10B981)
                      : const Color(0xFF059669),
                  onTap: () => _navigateAndRefresh(
                    AttendanceReportsScreen(
                      initialGroups: context
                              .read<ReportsProvider>()
                              .groups
                              .isNotEmpty
                          ? context.read<ReportsProvider>().groups
                          : null,
                    ),
                  ),
                  isDark: isDark,
                ),
                _buildTileDivider(isDark),
                _SectionTile(
                  title: 'سجل الاختبارات والتقييم',
                  subtitle: 'رصد درجات الطلاب والتقييم الدوري',
                  icon: Icons.quiz_rounded,
                  sectionColor: isDark
                      ? const Color(0xFF10B981)
                      : const Color(0xFF059669),
                  onTap: () =>
                      _navigateAndRefresh(const ExamsScreen()),
                  isDark: isDark,
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Section 2: أدوات المعلم
            _SectionGroup(
              title: 'أدوات المعلم',
              isDark: isDark,
              children: [
                _SectionTile(
                  title: 'كويز أونلاين للطلاب',
                  subtitle: 'إنشاء ومشاركة اختبارات إلكترونية برابط',
                  icon: Icons.cloud_done_rounded,
                  sectionColor: isDark
                      ? const Color(0xFF38BDF8)
                      : const Color(0xFF0284C7),
                  onTap: () => _navigateAndRefresh(
                    const OnlineQuizzesListScreen(),
                  ),
                  isDark: isDark,
                ),
                _buildTileDivider(isDark),
                _SectionTile(
                  title: 'تجهيز امتحان من PDF',
                  subtitle: 'استخراج وتنسيق أسئلة الامتحان من ملفات PDF',
                  icon: Icons.picture_as_pdf_rounded,
                  sectionColor: isDark
                      ? const Color(0xFF38BDF8)
                      : const Color(0xFF0284C7),
                  onTap: () => _navigateAndRefresh(
                    const PdfExamsListScreen(),
                  ),
                  isDark: isDark,
                ),
                _buildTileDivider(isDark),
                _SectionTile(
                  title: 'دفتر الملاحظات',
                  subtitle: 'تدوين ملاحظات الحصص والواجبات',
                  icon: Icons.menu_book_rounded,
                  sectionColor: isDark
                      ? const Color(0xFF38BDF8)
                      : const Color(0xFF0284C7),
                  onTap: () =>
                      _navigateAndRefresh(const NotesScreen()),
                  isDark: isDark,
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Section 3: التحفيز والتكريم
            _SectionGroup(
              title: 'التحفيز والتكريم',
              isDark: isDark,
              children: [
                _SectionTile(
                  title: 'لوحة الشرف والمتفوقين',
                  subtitle: 'ترتيب الأوائل ونقاط التميز',
                  icon: Icons.emoji_events_rounded,
                  sectionColor: isDark
                      ? const Color(0xFFFBBF24)
                      : const Color(0xFFD97706),
                  onTap: () => _openReport(
                    'لوحة الشرف والمتفوقين',
                    Consumer<ReportsProvider>(
                      builder: (context, rP, _) => _buildLeaderboardTab(
                        isDark,
                        rP.groups,
                        rP.leaderboard,
                      ),
                    ),
                    isDark,
                  ),
                  isDark: isDark,
                ),
                _buildTileDivider(isDark),
                _SectionTile(
                  title: 'شهادات التقدير',
                  subtitle: 'تصميم وإصدار شهادات تكريم للطلاب',
                  icon: Icons.workspace_premium_rounded,
                  sectionColor: isDark
                      ? const Color(0xFFFBBF24)
                      : const Color(0xFFD97706),
                  badge: '${ArabicNumbers.convert(9)} قوالب',
                  onTap: () => _navigateAndRefresh(
                    const CertificatesScreen(),
                  ),
                  isDark: isDark,
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Section 4: النظام والإدارة
            _SectionGroup(
              title: 'النظام والإدارة',
              isDark: isDark,
              children: [
                _SectionTile(
                  title: cloud != null && cloud.isSignedIn
                      ? 'النسخ السحابي (${cloud.account!.email})'
                      : 'تسجيل الدخول والنسخ السحابي',
                  subtitle: cloud != null && cloud.isSignedIn
                      ? 'حساب Google متصل · حفظ واستعادة مشفّرة'
                      : 'ربط حساب Google Drive لحفظ واستعادة بياناتك',
                  icon: cloud != null && cloud.isSignedIn
                      ? Icons.cloud_done_rounded
                      : Icons.cloud_sync_rounded,
                  sectionColor:
                      isDark ? AppColors.darkPrimary : AppColors.primary,
                  onTap: () => _navigateAndRefresh(const BackupScreen()),
                  isDark: isDark,
                ),
                _buildTileDivider(isDark),
                _SectionTile(
                  title: 'سجل النشاطات والعمليات',
                  subtitle: 'سجل زمني لعمليات وتعديلات التطبيق',
                  icon: Icons.history_edu_rounded,
                  sectionColor: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF475569),
                  onTap: () => _navigateAndRefresh(
                    const ActivityLogsScreen(),
                  ),
                  isDark: isDark,
                ),
                _buildTileDivider(isDark),
                _SectionTile(
                  title: 'الإعدادات العامة',
                  subtitle: 'المظهر، الأمان، وقوالب التواصل',
                  icon: Icons.settings_rounded,
                  sectionColor: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF475569),
                  onTap: () =>
                      _navigateAndRefresh(const SettingsScreen()),
                  isDark: isDark,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // =============================================================
  // 1. SLIM UNIFIED HEADER
  // =============================================================
  Widget _buildHeader(bool isDark) {
    return Row(
      children: [
        Icon(
          Icons.grid_view_rounded,
          color: isDark ? AppColors.darkPrimary : AppColors.primary,
          size: 24,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'التقارير والخدمات',
                style: GoogleFonts.changa(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : AppColors.ink,
                  height: 1.15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                'كل أدواتك وتقاريرك في مكان واحد',
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =============================================================
  // 2. TILE DIVIDER
  // =============================================================
  Widget _buildTileDivider(bool isDark) {
    return Divider(
      height: 1,
      thickness: 1,
      indent: 68,
      endIndent: 14,
      color: isDark
          ? AppColors.darkBorder.withValues(alpha: 0.5)
          : AppColors.lightBorder.withValues(alpha: 0.7),
    );
  }

  // =============================================================
  // LEADERBOARD TAB (Solid Colors & Adaptive Podium)
  // =============================================================
  Widget _buildLeaderboardTab(
    bool isDark,
    List<GroupModel> groups,
    List<StudentModel> leaderboard,
  ) {
    if (leaderboard.isEmpty) {
      return Center(
        child: Text(
          'لا توجد بيانات متفوقين بعد',
          style: GoogleFonts.changa(
            fontSize: 16,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
          ),
        ),
      );
    }

    final groupMap = {for (final g in groups) g.id: g.name};

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Reset Points Banner Action (Solid Colors)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF133224) : AppColors.lightCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.stars_rounded,
                      color: Color(0xFFD97706),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'إدارة نقاط الطلاب',
                      style: GoogleFonts.changa(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AppColors.darkText
                            : AppColors.lightInk,
                      ),
                    ),
                  ],
                ),
                AppScaleButton(
                  onTap: () => _confirmResetAllPoints(context, isDark),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF2E1515)
                          : const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkRed.withValues(alpha: 0.4)
                            : const Color(0xFFFECACA),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.restart_alt_rounded,
                          size: 15,
                          color: isDark
                              ? AppColors.darkRed
                              : AppColors.lightRed,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'تصفير النقاط',
                          style: GoogleFonts.alexandria(
                            color: isDark
                                ? AppColors.darkRed
                                : AppColors.lightRed,
                            fontWeight: FontWeight.bold,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Podium (Adaptive for 1, 2, or 3+ students)
          if (leaderboard.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (leaderboard.length >= 2)
                    _buildPodiumSpot(
                      student: leaderboard[1],
                      rank: 2,
                      height: 120,
                      color: const Color(0xFF94A3B8),
                      isDark: isDark,
                    ),
                  if (leaderboard.length >= 2) const SizedBox(width: 8),
                  _buildPodiumSpot(
                    student: leaderboard[0],
                    rank: 1,
                    height: 150,
                    color: const Color(0xFFF59E0B),
                    isDark: isDark,
                  ),
                  if (leaderboard.length >= 3) const SizedBox(width: 8),
                  if (leaderboard.length >= 3)
                    _buildPodiumSpot(
                      student: leaderboard[2],
                      rank: 3,
                      height: 100,
                      color: const Color(0xFFB45309),
                      isDark: isDark,
                    ),
                ],
              ),
            ),

          const SizedBox(height: 16),

          // Leaderboard List
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leaderboard.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (itemCtx, idx) {
              final student = leaderboard[idx];
              final rank = idx + 1;
              final groupName = groupMap[student.groupId] ?? '';

              return AppScaleButton(
                onTap: () {
                  Navigator.push(
                    itemCtx,
                    MaterialPageRoute(
                      builder: (_) =>
                          StudentDetailScreen(studentId: student.id),
                    ),
                  ).then((_) {
                    if (mounted) {
                      context.read<ReportsProvider>().loadReportsData();
                    }
                  });
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: rank == 1
                              ? const Color(0xFFF59E0B)
                              : (rank == 2
                                    ? const Color(0xFF94A3B8)
                                    : (rank == 3
                                          ? const Color(0xFFB45309)
                                          : (isDark
                                                ? const Color(0xFF133224)
                                                : AppColors.lightBg))),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            ArabicNumbers.convert(rank),
                            style: GoogleFonts.changa(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: rank <= 3
                                  ? const Color(0xFFF3EBD6)
                                  : (isDark
                                        ? AppColors.darkText
                                        : AppColors.lightInk),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    student.name,
                                    style: GoogleFonts.changa(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? AppColors.darkText
                                          : AppColors.lightInk,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 12,
                                  color: isDark
                                      ? AppColors.darkMuted
                                      : AppColors.muted,
                                ),
                              ],
                            ),
                            Text(
                              'مجموعة: $groupName',
                              style: GoogleFonts.alexandria(
                                fontSize: 12,
                                color: isDark
                                    ? AppColors.darkMuted
                                    : AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF2A2000)
                              : const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF451A03)
                                : const Color(0xFFFDE68A),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '${ArabicNumbers.convert(student.points)} نقطة',
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? const Color(0xFFFCD34D)
                                : const Color(0xFF92400E),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        icon: const Icon(
                          Icons.workspace_premium_rounded,
                          color: Color(0xFFF59E0B),
                          size: 22,
                        ),
                        tooltip: 'إصدار شهادة تقدير',
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CertificateEditorScreen(
                                initialStudent: student,
                                initialReason:
                                    'التفوق في نقاط المشاركة والالتزام',
                                initialRank:
                                    'المركز #${ArabicNumbers.convert(rank)}',
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPodiumSpot({
    required StudentModel student,
    required int rank,
    required double height,
    required Color color,
    required bool isDark,
  }) {
    return Expanded(
      child: AppScaleButton(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => StudentDetailScreen(studentId: student.id),
            ),
          ).then((_) {
            if (mounted) context.read<ReportsProvider>().loadReportsData();
          });
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              rank == 1
                  ? Icons.emoji_events_rounded
                  : (rank == 2
                        ? Icons.military_tech_rounded
                        : Icons.workspace_premium_rounded),
              size: 28,
              color: color,
            ),
            const SizedBox(height: 4),
            Text(
              student.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.changa(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Container(
              height: height,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '#${ArabicNumbers.convert(rank)}',
                      style: GoogleFonts.changa(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '${ArabicNumbers.convert(student.points)} نقطة',
                      style: GoogleFonts.alexandria(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'عرض الملف',
                      style: GoogleFonts.alexandria(
                        fontSize: 9.5,
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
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

  void _confirmResetAllPoints(BuildContext ctx, bool isDark) {
    showDialog(
      context: ctx,
      builder: (dCtx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'تصفير نقاط جميع الطلاب',
          style: GoogleFonts.changa(
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkText : AppColors.lightInk,
          ),
          textAlign: TextAlign.center,
        ),
        content: Text(
          'هل أنت متأكد من رغبتك في إعادة ضبط نقاط جميع الطلاب إلى ٠؟ لا يمكن التراجع عن هذه الخطوة.',
          style: GoogleFonts.alexandria(
            fontSize: 13,
            color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
          ),
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: Text(
              'إلغاء',
              style: GoogleFonts.alexandria(
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dCtx);
              final success = await context
                  .read<ReportsProvider>()
                  .resetAllPoints();
              if (mounted && success) {
                AppToast.showSuccess(
                  context,
                  'تم تصفير نقاط جميع الطلاب بنجاح',
                  belowAppBar: true,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark ? AppColors.darkRed : AppColors.lightRed,
              foregroundColor: const Color(0xFFF3EBD6),
            ),
            child: Text(
              'تصفير الآن',
              style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================
// SECTION GROUP & TILE WIDGETS
// =============================================================

class _SectionGroup extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final bool isDark;

  const _SectionGroup({
    required this.title,
    required this.children,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final cardBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
          child: Text(
            title,
            style: GoogleFonts.changa(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder, width: 1.0),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              children: children,
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color sectionColor;
  final VoidCallback onTap;
  final bool isDark;
  final String? badge;

  const _SectionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.sectionColor,
    required this.onTap,
    required this.isDark,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: sectionColor.withValues(alpha: isDark ? 0.12 : 0.08),
        highlightColor: sectionColor.withValues(alpha: isDark ? 0.06 : 0.04),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              // Right: Soft-tonal icon box (40x40px)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: sectionColor.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Center(
                  child: Icon(
                    icon,
                    color: sectionColor,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(width: 14),

              // Center (Expanded): Title + Subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.changa(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                        height: 1.25,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: GoogleFonts.alexandria(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                        height: 1.3,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // Left: Optional factual badge + subtle RTL chevron
              if (badge != null) ...[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: sectionColor.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge!,
                    style: GoogleFonts.alexandria(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: sectionColor,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Icon(
                Icons.chevron_left_rounded,
                size: 20,
                color: isDark
                    ? AppColors.darkMuted.withValues(alpha: 0.45)
                    : AppColors.muted.withValues(alpha: 0.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

