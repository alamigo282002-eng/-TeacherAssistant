import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/app_logger.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/shared_widgets.dart';
import '../settings/backup_screen.dart';
import '../settings/cloud_backup_provider.dart';
import '../settings/settings_provider.dart';
import 'home_provider.dart';
import 'widgets/home_active_sessions_section.dart';
import 'widgets/home_header_section.dart';
import 'widgets/home_quick_note_sheet.dart';
import 'widgets/home_today_groups_section.dart';

/// الشاشة الرئيسية الذكية لتطبيق Tutorly
/// تم تفتيتها وتحسين كفاءة إعادة البناء (Rebuilds) لأعلى أداء وسلاسة (120Hz)
class HomeScreen extends StatefulWidget {
  final Function(int tabIndex)? onNavigateTab;

  const HomeScreen({super.key, this.onNavigateTab});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  @override
  bool get wantKeepAlive => true;

  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadHome();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadHome();
    }
  }

  Future<void> _loadHome() {
    final homeProvider = context.read<HomeProvider>();
    return homeProvider.loadData().catchError((e) {
      if (mounted) {
        AppLogger.e('Error loading home data in HomeScreen', tag: 'HomeScreen', error: e);
      }
    });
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

    // Selector-based state isolation: only rebuild when specific settings change
    final teacherName = context.select<SettingsProvider, String>((s) => s.teacherName);
    final showQuotaBadge = context.select<SettingsProvider, bool>((s) => s.showSessionQuotaBadge);
    final mySubjectsKey = context.select<SettingsProvider, String>((s) => s.mySubjects.join('\u0000'));
    final mySubjects = mySubjectsKey.isEmpty ? const <String>[] : mySubjectsKey.split('\u0000');

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: () => context.read<HomeProvider>().loadData(),
        color: Theme.of(context).primaryColor,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. الترويسة الذكية وشريط الإحصائيات العلوي
              Consumer<HomeProvider>(
                builder: (context, homeP, _) => HomeHeaderSection(
                  homeP: homeP,
                  isDark: isDark,
                  teacherName: teacherName,
                  onNavigateTab: widget.onNavigateTab,
                  onRefreshHome: _loadHome,
                ),
              ),

              const SizedBox(height: 12),

              // 2. شريط الملاحظة السريعة الدائم أسفل الترويسة (Always-Visible Slim Quick Note Strip)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Consumer<HomeProvider>(
                  builder: (context, homeP, _) {
                    final todayNote = homeP.todayNote;
                    final hasNote = todayNote.trim().isNotEmpty;
                    final customColors = context.customColors;

                    return AppScaleButton(
                      onTap: () => HomeQuickNoteSheet.show(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkCard : AppColors.lightCard,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: hasNote
                                ? (isDark ? AppColors.darkOrange : AppColors.lightOrange)
                                    .withValues(alpha: 0.45)
                                : customColors.cardBorder,
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            // أيقونة الملاحظة (تُضاء بالعنبري عند وجود ملاحظة)
                            Icon(
                              hasNote ? Icons.sticky_note_2_rounded : Icons.sticky_note_2_outlined,
                              size: 18,
                              color: hasNote
                                  ? (isDark ? AppColors.darkOrange : AppColors.lightOrange)
                                  : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                            ),
                            const SizedBox(width: 10),

                            // نص الملاحظة أو النص البديل المؤقت
                            Expanded(
                              child: Text(
                                hasNote ? todayNote : 'اكتب ملاحظة للنهاردة...',
                                style: GoogleFonts.alexandria(
                                  fontSize: 13,
                                  fontWeight: hasNote ? FontWeight.w600 : FontWeight.normal,
                                  color: hasNote
                                      ? (isDark ? AppColors.darkText : AppColors.lightInk)
                                      : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),

                            // سهم الانتقال لاتجاه الـ RTL (يشير لليسار)
                            Icon(
                              Icons.chevron_left_rounded,
                              textDirection: TextDirection.ltr,
                              size: 20,
                              color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 12),

              // 3. محتوى الشاشة الرئيسي
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Consumer<HomeProvider>(
                  builder: (context, homeP, _) {
                    if (homeP.errorMessage != null && homeP.stats == null) {
                      return AppErrorState(
                        message: homeP.errorMessage!,
                        subtitle: 'تعذر جلب بيانات الشاشة الرئيسية، يرجى إعادة المحاولة',
                        onRetry: _loadHome,
                      );
                    }

                    // الحالة الفارغة الموحدة لليوم الخالي من الحصص (تجنب تكديس كارتين فارغين)
                    if (homeP.todaysGroups.isEmpty && !homeP.loading) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            EmptyState(
                              icon: Icons.event_available_rounded,
                              message: 'يومك فاضي النهاردة',
                              subtitle:
                                  'مفيش حصص في جدولك النهاردة، استمتع بوقتك أو راجع جدول الأسبوع.',
                              actionLabel: 'عرض جدول الأسبوع',
                              onAction: () => widget.onNavigateTab?.call(3),
                            ),
                            if (_shouldShowCloudReminder(homeP, cloud)) ...[
                              const SizedBox(height: 16),
                              _buildCloudReminderCard(
                                context: context,
                                cloud: cloud!,
                                isDark: isDark,
                              ),
                            ],
                          ],
                        ),
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // بطاقة الحصة النشطة/القادمة الموحدة
                        HomeActiveSessionsSection(
                          homeP: homeP,
                          isDark: isDark,
                          pulseAnimation: _pulseController,
                          showSessionQuotaBadge: showQuotaBadge,
                          onRefreshHome: _loadHome,
                          onNavigateTab: widget.onNavigateTab,
                        ),

                        const SizedBox(height: 12),

                        // قائمة باقي مجموعات اليوم (تخفي نفسها تلقائياً في حال كانت الحصة الوحيدة معروضة بالأعلى)
                        HomeTodayGroupsSection(
                          homeP: homeP,
                          isDark: isDark,
                          showSessionQuotaBadge: showQuotaBadge,
                          teacherSubjects: mySubjects,
                          onRefreshHome: _loadHome,
                        ),

                        if (_shouldShowCloudReminder(homeP, cloud)) ...[
                          const SizedBox(height: 14),
                          _buildCloudReminderCard(
                            context: context,
                            cloud: cloud!,
                            isDark: isDark,
                          ),
                        ],

                        const SizedBox(height: 36),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _shouldShowCloudReminder(
    HomeProvider homeP,
    CloudBackupProvider? cloud,
  ) {
    if (cloud == null || !cloud.initialized) return false;
    if (cloud.isSignedIn || cloud.cloudPromptDismissed) return false;
    final hasAnyData = (homeP.stats?.totalGroups ?? 0) > 0 ||
        (homeP.stats?.totalStudents ?? 0) > 0;
    return hasAnyData;
  }

  Widget _buildCloudReminderCard({
    required BuildContext context,
    required CloudBackupProvider cloud,
    required bool isDark,
  }) {
    final primary = isDark ? AppColors.darkPrimary : AppColors.primary;
    final muted = isDark ? AppColors.darkMuted : AppColors.lightMuted;
    final customColors = context.customColors;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 14, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: customColors.cardBorder, width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  Icons.cloud_sync_rounded,
                  color: primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'احمِ بياناتك بنسخة سحابية مجانية',
                      style: GoogleFonts.changa(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'سجّل بحساب Google لحفظ نسخة احتياطية مشفّرة على Drive.',
                      style: GoogleFonts.alexandria(
                        fontSize: 12,
                        height: 1.45,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'إخفاء التنبيه',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(Icons.close_rounded, size: 18, color: muted),
                onPressed: () => cloud.dismissCloudPrompt(),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BackupScreen()),
              ),
              style: TextButton.styleFrom(
                foregroundColor: primary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.login_rounded, size: 16),
              label: Text(
                'تسجيل الدخول وربط Drive',
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
