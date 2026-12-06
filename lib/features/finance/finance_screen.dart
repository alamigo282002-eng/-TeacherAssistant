import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/finance_pdf_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_helper.dart';
import '../../core/utils/finance_calculator.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/pdf_viewer_screen.dart';
import '../../data/models/student_model.dart';
import 'expenses_screen.dart';
import 'finance_provider.dart';
import 'payment_history_screen.dart';
import 'subscriptions_screen.dart';
import 'widgets/payment_method_selector.dart';

class FinanceScreen extends StatefulWidget {
  const FinanceScreen({super.key});

  @override
  State<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends State<FinanceScreen>
    with AutomaticKeepAliveClientMixin {
  bool _exporting = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final now = DateTime.now();
      context.read<FinanceProvider>().loadForMonth(now.month, now.year);
    });
  }

  Future<void> _exportToPdf(FinanceProvider provider) async {
    setState(() => _exporting = true);
    try {
      final file = await FinancePdfService().exportFinanceReport(
        month: provider.month,
        year: provider.year,
        summaries: provider.summaries,
        totalExpected: provider.totalExpected,
        totalCollected: provider.totalCollected,
        totalRemaining: provider.totalRemaining,
      );

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PdfViewerScreen(
              filePath: file.path,
              title: 'التقرير المالي الشامل - ${AppDateUtils.arabicMonthName(provider.month)} ${ArabicNumbers.convert(provider.year)}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'فشل في تصدير التقرير المالي: $e',
          belowAppBar: true,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final provider = context.watch<FinanceProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'المالية الرئيسية',
          style: GoogleFonts.ibmPlexSansArabic(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            tooltip: 'سجل المعاملات واليومية',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PaymentHistoryScreen()),
              );
            },
          ),
          IconButton(
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(color: Color(0xFFF3EBD6), strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_rounded),
            tooltip: 'تصدير التقرير المالي الشامل',
            onPressed: _exporting ? null : () => _exportToPdf(provider),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.loadForMonth(provider.month, provider.year),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Month Navigator Bar
                    _buildMonthNavigator(provider, isDark),
                    const SizedBox(height: 16),

                    // 2. Net Profit & Main Financial Hero Card
                    _buildNetProfitHeroCard(provider, isDark),
                    const SizedBox(height: 22),

                    // 3. Primary Navigation Hub (التحصيل والاشتراكات + إدارة المصروفات)
                    Text(
                      'أقسام الإدارة المالية',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.lightInk,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        // Card 1: Subscriptions & Collections
                        Expanded(
                          child: _buildActionHubCard(
                            title: 'التحصيل والاشتراكات',
                            subtitle: '${ArabicNumbers.formatPercent((provider.overallRate * 100).round())} معدل السداد',
                            icon: Icons.payments_rounded,
                            gradient: isDark
                                ? const [Color(0xFF133224), Color(0xFF1A422F)]
                                : const [Color(0xFF1A422F), Color(0xFF2F6B4D)],
                            shadowColor: const Color(0xFF1A422F),
                            isDark: isDark,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const SubscriptionsScreen()),
                              ).then((_) => provider.loadForMonth(provider.month, provider.year));
                            },
                          ),
                        ),
                        const SizedBox(width: 12),

                        // Card 2: Expenses Management
                        Expanded(
                          child: _buildActionHubCard(
                            title: 'إدارة المصروفات',
                            subtitle: '${ArabicNumbers.formatCurrency(provider.totalExpenses)} مصروفات',
                            icon: Icons.receipt_long_rounded,
                            gradient: isDark
                                ? const [Color(0xFF2B1916), Color(0xFF3B221E)]
                                : const [Color(0xFF963222), Color(0xFFA83825)],
                            shadowColor: const Color(0xFF963222),
                            isDark: isDark,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const ExpensesScreen()),
                              ).then((_) => provider.loadForMonth(provider.month, provider.year));
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'finance_quick_pay_fab',
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Theme.of(context).colorScheme.onPrimary,
        elevation: 2,
        icon: const Icon(Icons.payments_rounded, size: 20),
        label: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            'سداد سريع',
            style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold, fontSize: 13.5),
          ),
        ),
        onPressed: () => _openQuickPaySearchSheet(context, provider, isDark),
      ),
    );
  }

  void _openQuickPaySearchSheet(BuildContext context, FinanceProvider provider, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _QuickPaySearchSheet(
        provider: provider,
        isDark: isDark,
      ),
    );
  }

  Widget _buildMonthNavigator(FinanceProvider provider, bool isDark) {
    final cardColor = Theme.of(context).cardColor;
    final primary = Theme.of(context).primaryColor;
    final textColor = Theme.of(context).colorScheme.onSurface;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(Icons.chevron_right_rounded, textDirection: TextDirection.ltr, color: primary),
            tooltip: 'الشهر السابق',
            onPressed: provider.prevMonth,
          ),
          Row(
            children: [
              Icon(Icons.calendar_month_rounded, size: 20, color: primary),
              const SizedBox(width: 8),
              Text(
                '${AppDateUtils.arabicMonthName(provider.month)} ${ArabicNumbers.convert(provider.year)}',
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
            ],
          ),
          IconButton(
            icon: Icon(Icons.chevron_left_rounded, textDirection: TextDirection.ltr, color: primary),
            tooltip: 'الشهر التالي',
            onPressed: provider.nextMonth,
          ),
        ],
      ),
    );
  }

  Widget _buildNetProfitHeroCard(FinanceProvider provider, bool isDark) {
    final theme = Theme.of(context);
    final netProfit = provider.netProfit;
    final isPositive = netProfit >= 0;
    final primaryCol = theme.colorScheme.primary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final errorCol = isDark ? AppColors.darkRed : AppColors.lightRed;
    final warnCol = isDark ? AppColors.darkOrange : AppColors.lightOrange;
    final deficitTextCol = isDark ? AppColors.darkRed : const Color(0xFFB43222);
    final expectedCol = isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
    final collectedCol = isDark ? AppColors.darkPrimary : AppColors.green;
    final mutedCol = isDark ? AppColors.darkMuted : AppColors.lightMuted;

    final statusFg = isPositive ? primaryCol : deficitTextCol;
    final statusBg = isPositive
        ? primaryCol.withValues(alpha: isDark ? 0.16 : 0.10)
        : errorCol.withValues(alpha: isDark ? 0.16 : 0.10);

    final absFormatted = ArabicNumbers.formatGroupedNumber(netProfit.abs());
    final heroNumber = isPositive ? absFormatted : '- $absFormatted';
    final heroValueColor = isPositive
        ? (isDark ? AppColors.darkText : AppColors.lightPrimary)
        : deficitTextCol;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: cardBorder,
          width: 1.0,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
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
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryCol.withValues(alpha: isDark ? 0.16 : 0.09),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.account_balance_wallet_rounded,
                        color: primaryCol,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'صافي أرباح الشهر',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: mutedCol,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isPositive ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                      size: 14,
                      color: statusFg,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isPositive ? 'فائض مالي' : 'عجز مالي',
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: statusFg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // True Net Profit Value (shows real negative amount when in deficit)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  heroNumber,
                  textDirection: TextDirection.ltr,
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: heroValueColor,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'ج.م',
                  style: GoogleFonts.ibmPlexSansArabic(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isPositive ? (isDark ? mutedCol : AppColors.lightPrimary) : deficitTextCol,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: cardBorder),
          const SizedBox(height: 14),

          // 4 Interactive Metrics: Expected, Collected, Expenses, Remaining
          Row(
            children: [
              Expanded(
                child: _buildMetricItem(
                  title: 'المتوقع',
                  value: provider.totalExpected,
                  color: expectedCol,
                  isDark: isDark,
                  onTap: () => _showMetricDetailDialog(
                    context: context,
                    title: 'إجمالي المتوقع',
                    value: provider.totalExpected,
                    color: expectedCol,
                    icon: Icons.trending_up_rounded,
                    description: 'إجمالي المستحقات المالية المتوقعة من اشتراكات جميع الطلاب المسجلين لهذا الشهر.',
                    isDark: isDark,
                  ),
                ),
              ),
              Container(width: 1, height: 34, color: cardBorder),
              Expanded(
                child: _buildMetricItem(
                  title: 'المقبوضات',
                  value: provider.totalCollected,
                  color: collectedCol,
                  isDark: isDark,
                  onTap: () => _showMetricDetailDialog(
                    context: context,
                    title: 'إجمالي المقبوضات',
                    value: provider.totalCollected,
                    color: collectedCol,
                    icon: Icons.payments_rounded,
                    description: 'إجمالي المبالغ التي تم تحصيلها واستلامها فعلياً من الطلاب.',
                    subtext: provider.totalExpected > 0
                        ? 'نسبة التحصيل: ${ArabicNumbers.formatPercent((provider.totalCollected / provider.totalExpected * 100).round())} من المتوقع'
                        : null,
                    isDark: isDark,
                  ),
                ),
              ),
              Container(width: 1, height: 34, color: cardBorder),
              Expanded(
                child: _buildMetricItem(
                  title: 'المصروفات',
                  value: provider.totalExpenses,
                  color: errorCol,
                  isDark: isDark,
                  onTap: () => _showMetricDetailDialog(
                    context: context,
                    title: 'إجمالي المصروفات',
                    value: provider.totalExpenses,
                    color: errorCol,
                    icon: Icons.receipt_long_rounded,
                    description: 'إجمالي النفقات والمصاريف المسجلة في بنود القاعات، المذكرات، والمستلزمات.',
                    isDark: isDark,
                  ),
                ),
              ),
              Container(width: 1, height: 34, color: cardBorder),
              Expanded(
                child: _buildMetricItem(
                  title: 'المتبقي',
                  value: provider.totalRemaining,
                  color: warnCol,
                  isDark: isDark,
                  onTap: () => _showMetricDetailDialog(
                    context: context,
                    title: 'المتبقي والديون',
                    value: provider.totalRemaining,
                    color: warnCol,
                    icon: Icons.pending_actions_rounded,
                    description: 'إجمالي الاشتراكات المستحقة التي لم يتم دفعها حتى الآن من الطلاب.',
                    isDark: isDark,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showMetricDetailDialog({
    required BuildContext context,
    required String title,
    required double value,
    required Color color,
    required String description,
    required IconData icon,
    required bool isDark,
    String? subtext,
  }) {
    final parentTheme = Theme.of(context);
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: title,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, anim1, anim2) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Center(
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: MediaQuery.of(context).size.width * 0.86,
                constraints: const BoxConstraints(maxWidth: 380),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: parentTheme.cardColor,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: cardBorder,
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Icon Badge
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: color, size: 32),
                    ),
                    const SizedBox(height: 16),
                    // Title
                    Text(
                      title,
                      style: GoogleFonts.changa(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // Amount with thousand separators
                    Text(
                      ArabicNumbers.formatCurrency(value),
                      style: GoogleFonts.ibmPlexSansArabic(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Description
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.alexandria(
                        fontSize: 13,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                        height: 1.5,
                      ),
                    ),
                    if (subtext != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: parentTheme.colorScheme.onSurface.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          subtext,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkText : AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    // Close Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: parentTheme.colorScheme.primary,
                          foregroundColor: parentTheme.colorScheme.onPrimary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          'إغلاق',
                          style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim1, anim2, child) {
        return FadeTransition(
          opacity: anim1,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(
              CurvedAnimation(parent: anim1, curve: Curves.easeOutCubic),
            ),
            child: child,
          ),
        );
      },
    );
  }

  Widget _buildMetricItem({
    required String title,
    required double value,
    required Color color,
    required bool isDark,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          children: [
            Text(
              title,
              style: GoogleFonts.ibmPlexSansArabic(
                fontSize: 11.5,
                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                ArabicNumbers.formatCurrency(value),
                style: GoogleFonts.ibmPlexSansArabic(
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionHubCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Color> gradient,
    required Color shadowColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return AppScaleButton(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: gradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: isDark ? Border.all(color: Colors.white.withValues(alpha: 0.08)) : null,
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: shadowColor.withValues(alpha: 0.18),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: GoogleFonts.ibmPlexSansArabic(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFF3EBD6),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: GoogleFonts.ibmPlexSansArabic(
                fontSize: 12,
                color: const Color(0xFFF3EBD6).withValues(alpha: 0.85),
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3EBD6).withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_forward_rounded, color: Color(0xFFF3EBD6), size: 14),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickPaySearchSheet extends StatefulWidget {
  final FinanceProvider provider;
  final bool isDark;

  const _QuickPaySearchSheet({
    required this.provider,
    required this.isDark,
  });

  @override
  State<_QuickPaySearchSheet> createState() => _QuickPaySearchSheetState();
}

class _QuickPaySearchSheetState extends State<_QuickPaySearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final provider = context.watch<FinanceProvider>();

    // Collect all students across all groups
    final items = <_QuickStudentItem>[];
    for (final summary in provider.summaries) {
      for (final status in summary.studentStatuses) {
        final matchesQuery = _query.isEmpty ||
            status.student.name.toLowerCase().contains(_query.toLowerCase()) ||
            status.student.phone.contains(_query) ||
            status.student.parentPhone.contains(_query) ||
            summary.groupName.toLowerCase().contains(_query.toLowerCase());

        if (matchesQuery) {
          items.add(_QuickStudentItem(
            student: status.student,
            summary: summary,
            status: status,
          ));
        }
      }
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: isDark ? 0.18 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.payments_outlined,
                    color: Theme.of(context).colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'سداد سريع لاشتراك طالب',
                        style: GoogleFonts.ibmPlexSansArabic(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'ابحث عن أي طالب وسدد اشتراكه بضغطة واحدة',
                        style: GoogleFonts.ibmPlexSansArabic(
                          fontSize: 11.5,
                          color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Search Field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: TextField(
              controller: _searchController,
              autofocus: false,
              style: GoogleFonts.ibmPlexSansArabic(fontSize: 13.5),
              decoration: InputDecoration(
                hintText: 'ابحث باسم الطالب أو الهاتف أو المجموعة...',
                hintStyle: GoogleFonts.ibmPlexSansArabic(fontSize: 13),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: isDark ? AppColors.darkBg : Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.5),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: isDark ? AppColors.darkBorder : context.customColors.cardBorder),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
              ),
              onChanged: (val) => setState(() => _query = val),
            ),
          ),
          const SizedBox(height: 6),
          const Divider(height: 1),

          // Students List
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off_rounded,
                          size: 48,
                          color: (isDark ? AppColors.darkMuted : AppColors.lightMuted).withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'لا يوجد طلاب مطابقين للبحث',
                          style: GoogleFonts.ibmPlexSansArabic(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    itemCount: items.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      indent: 60,
                      color: (isDark ? AppColors.darkBorder : context.customColors.cardBorder).withValues(alpha: 0.6),
                    ),
                    itemBuilder: (ctx, idx) {
                      final item = items[idx];
                      final s = item.student;
                      final summary = item.summary;
                      final status = item.status;
                      final due = status.effectiveDue(summary.basePrice);
                      final remaining = status.remaining(summary.basePrice);
                      final isPaid = status.isPaid(summary.basePrice);
                      final isExempt = s.isExempt;
                      final isPerSession = summary.paymentMode == 'per_session' || s.paymentMode == 'per_session';
                      final theme = Theme.of(context);
                      final colorScheme = theme.colorScheme;
                      final primaryCol = colorScheme.primary;
                      final onPrimaryCol = colorScheme.onPrimary;
                      final errorCol = colorScheme.error;
                      final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;

                      return InkWell(
                        onTap: () => _openQuickPayDialog(context, status, summary, provider, isDark),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 19,
                                backgroundColor: isExempt
                                    ? (isDark ? const Color(0xFF362814) : const Color(0xFFFEF3C7))
                                    : isPaid
                                        ? primaryCol.withValues(alpha: isDark ? 0.18 : 0.10)
                                        : errorCol.withValues(alpha: isDark ? 0.18 : 0.10),
                                child: isExempt
                                    ? const Icon(Icons.workspace_premium_rounded, size: 18, color: Color(0xFFD97706))
                                    : Text(
                                        s.initial,
                                        style: GoogleFonts.ibmPlexSansArabic(
                                          fontWeight: FontWeight.bold,
                                          color: isPaid ? primaryCol : errorCol,
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.name,
                                      style: GoogleFonts.ibmPlexSansArabic(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.bold,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                    Text(
                                      isExempt
                                          ? '${summary.groupName} · إعفاء'
                                          : isPerSession
                                              ? '${summary.groupName} · متبقي الشهر: ${ArabicNumbers.formatCurrency(remaining)} · المدفوع: ${ArabicNumbers.formatCurrency(status.amountPaid)}'
                                              : '${summary.groupName} · المستحق: ${ArabicNumbers.formatCurrency(due)} · المدفوع: ${ArabicNumbers.formatCurrency(status.amountPaid)}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.ibmPlexSansArabic(
                                        fontSize: 11,
                                        color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),

                              // Quick pay button
                              if (isExempt)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF362814) : const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text('معفى', style: GoogleFonts.ibmPlexSansArabic(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFFD97706))),
                                )
                              else if (isPerSession && status.attendedSessionsCount == 0 && status.amountPaid == 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: colorScheme.onSurface.withValues(alpha: isDark ? 0.08 : 0.05),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: cardBorder),
                                  ),
                                  child: Text('لا توجد حصص', style: GoogleFonts.ibmPlexSansArabic(fontSize: 11, fontWeight: FontWeight.w600, color: isDark ? AppColors.darkMuted : AppColors.lightMuted)),
                                )
                              else if (isPerSession && due <= 0 && status.amountPaid > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: (isDark ? AppColors.darkOrange : AppColors.lightOrange).withValues(alpha: isDark ? 0.14 : 0.10),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: (isDark ? AppColors.darkOrange : AppColors.lightOrange).withValues(alpha: 0.28)),
                                  ),
                                  child: Text(
                                    'رصيد مقدم',
                                    style: GoogleFonts.ibmPlexSansArabic(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? AppColors.darkOrange : AppColors.lightOrange,
                                    ),
                                  ),
                                )
                              else if (isPaid && remaining <= 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: primaryCol.withValues(alpha: isDark ? 0.16 : 0.10),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text('مسدد', style: GoogleFonts.ibmPlexSansArabic(fontSize: 11, fontWeight: FontWeight.bold, color: primaryCol)),
                                )
                              else
                                AppScaleButton(
                                  enableHaptics: false,
                                  onTap: () async {
                                    HapticFeedback.lightImpact();
                                    await provider.setPaymentExact(
                                      studentId: s.id,
                                      groupId: summary.groupId,
                                      type: PaymentType.full,
                                      totalDue: due,
                                      exactAmountPaid: due,
                                      paymentDate: DateTime.now(),
                                    );
                                    if (ctx.mounted) {
                                      AppToast.showSuccess(
                                        ctx,
                                        'تم سداد (${ArabicNumbers.formatCurrency(due)}) للطالب ${s.name} بنجاح',
                                        belowAppBar: true,
                                        enableHaptics: false,
                                      );
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: primaryCol,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      isPerSession
                                          ? 'سداد الشهر (${ArabicNumbers.formatCurrency(remaining)})'
                                          : 'سداد ${ArabicNumbers.formatCurrency(remaining)}',
                                      style: GoogleFonts.ibmPlexSansArabic(fontSize: 11.5, fontWeight: FontWeight.bold, color: onPrimaryCol),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _openQuickPayDialog(
    BuildContext context,
    StudentPaymentStatus status,
    GroupPaymentSummary summary,
    FinanceProvider provider,
    bool isDark,
  ) {
    final due = status.effectiveDue(summary.basePrice);
    final remaining = status.remaining(summary.basePrice);
    final initialValue = remaining > 0 ? remaining : (status.amountPaid > 0 ? status.amountPaid : due);
    final controller = TextEditingController(text: initialValue.toStringAsFixed(0));
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final primaryCol = colorScheme.primary;
    final onPrimaryCol = colorScheme.onPrimary;
    final cardBorder = isDark ? AppColors.darkBorder : context.customColors.cardBorder;
    final s = status.student;
    final isPerSession = summary.paymentMode == 'per_session' || s.paymentMode == 'per_session';
    String selectedMethod = 'cash';

    showDialog(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDialogState) => AlertDialog(
          backgroundColor: Theme.of(dlgCtx).cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: cardBorder),
          ),
          title: Text(
            '${isPerSession ? 'سداد الشهر' : 'سداد اشتراك'}: ${s.name}',
            style: GoogleFonts.ibmPlexSansArabic(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('المجموعة: ${summary.groupName}', style: GoogleFonts.ibmPlexSansArabic(fontSize: 12)),
                const SizedBox(height: 6),
                Text(
                  isPerSession
                      ? 'متبقي الشهر: ${ArabicNumbers.formatCurrency(remaining)} · المستحق: ${ArabicNumbers.formatCurrency(due)} · المدفوع: ${ArabicNumbers.formatCurrency(status.amountPaid)}'
                      : 'المستحق: ${ArabicNumbers.formatCurrency(due)} · المدفوع حالياً: ${ArabicNumbers.formatCurrency(status.amountPaid)}',
                  style: GoogleFonts.ibmPlexSansArabic(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  autofocus: true,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9\u0660-\u0669.]')),
                  ],
                  decoration: InputDecoration(
                    labelText: 'المبلغ المدفوع (ج.م)',
                    suffixText: 'ج.م',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                PaymentMethodSelector(
                  selectedMethod: selectedMethod,
                  onSelected: (method) => setDialogState(() => selectedMethod = method),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dlgCtx),
              child: Text('إلغاء', style: GoogleFonts.ibmPlexSansArabic()),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryCol,
                foregroundColor: onPrimaryCol,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                final paid = FinanceCalculator.parseAmount(controller.text) ?? 0.0;
                Navigator.pop(dlgCtx);
                final type = paid >= due ? PaymentType.full : (paid > 0 ? PaymentType.partial : PaymentType.unpaid);
                await provider.setPaymentExact(
                  studentId: s.id,
                  groupId: summary.groupId,
                  type: type,
                  totalDue: due,
                  exactAmountPaid: paid,
                  paymentDate: DateTime.now(),
                  paymentMethod: selectedMethod,
                );
                if (context.mounted) {
                  AppToast.showSuccess(
                    context,
                    'تم تسجيل سداد (${ArabicNumbers.formatCurrency(paid)}) للطالب ${s.name}',
                    belowAppBar: true,
                  );
                }
              },
              child: Text('تأكيد السداد', style: GoogleFonts.ibmPlexSansArabic(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickStudentItem {
  final StudentModel student;
  final GroupPaymentSummary summary;
  final StudentPaymentStatus status;

  _QuickStudentItem({
    required this.student,
    required this.summary,
    required this.status,
  });
}
