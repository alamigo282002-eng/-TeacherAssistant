import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/animated_counter_text.dart';
import '../../../core/widgets/app_scale_button.dart';
import '../home_provider.dart';
import 'absentees_bottom_sheet.dart';

/// ويدجت شريط المؤشرات الرئيسية للشاشة الرئيسية (KPI Row)
/// صف متوازن من عمودين متساويين: "كل الطلاب" و"الغياب النهاردة" مع أرقام بارزة مهيمنة
class HomeStatsRow extends StatelessWidget {
  final HomeProvider homeP;
  final bool isDark;
  final Function(int tabIndex)? onNavigateTab;
  final VoidCallback onRefreshHome;

  const HomeStatsRow({
    super.key,
    required this.homeP,
    required this.isDark,
    this.onNavigateTab,
    required this.onRefreshHome,
  });

  @override
  Widget build(BuildContext context) {
    final totalStudents = homeP.stats?.totalStudents ?? 0;
    final absentCount = homeP.stats?.absentToday ?? 0;

    return Row(
      children: [
        // 1. المستطيل الأول: كل الطلاب
        Expanded(
          child: _buildKpiCard(
            context: context,
            title: 'كل الطلاب',
            count: totalStudents,
            icon: Icons.people_alt_rounded,
            iconColor: isDark ? AppColors.darkPrimary : AppColors.lightPrimary,
            iconBg: isDark ? const Color(0xFF133224) : const Color(0xFFEADBCE),
            isAlert: false,
            onTap: () => onNavigateTab?.call(2),
          ),
        ),

        const SizedBox(width: 10),

        // 2. المستطيل الثاني: الغياب النهاردة
        Expanded(
          child: _buildKpiCard(
            context: context,
            title: 'الغياب النهاردة',
            count: absentCount,
            icon: Icons.person_off_rounded,
            iconColor: absentCount > 0
                ? (isDark ? AppColors.darkRed : AppColors.lightRed)
                : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary),
            iconBg: absentCount > 0
                ? (isDark ? const Color(0xFF3B1E1E) : const Color(0xFFFEE2E2))
                : (isDark ? const Color(0xFF133224) : const Color(0xFFEADBCE)),
            isAlert: absentCount > 0,
            onTap: () => AbsenteesBottomSheet.show(
              context,
              hasRecordedAttendanceToday: homeP.preparedGroupIds.isNotEmpty,
            ).then((_) => onRefreshHome()),
          ),
        ),
      ],
    ).animate().fadeIn(duration: 350.ms, delay: 100.ms).slideY(begin: 0.12, end: 0);
  }

  Widget _buildKpiCard({
    required BuildContext context,
    required String title,
    required int count,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required bool isAlert,
    required VoidCallback onTap,
  }) {
    final isZero = count == 0;

    return AppScaleButton(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkCard : AppColors.lightCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isAlert
                ? (isDark ? AppColors.darkRed : AppColors.lightRed)
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isAlert
                      ? (isDark ? AppColors.darkRed : AppColors.lightRed)
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: 0.8,
                ),
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedCounterText(
                    count: count,
                    style: TextStyle(
                      fontSize: isZero ? 30 : 24, // زيادة وضوح الصفر العربي المشرقي (٠) مقارنة بباقي الأرقام
                      fontWeight: isZero ? FontWeight.w900 : FontWeight.w800,
                      color: isAlert
                          ? (isDark ? AppColors.darkRed : AppColors.lightRed)
                          : (isDark ? AppColors.darkText : AppColors.lightInk),
                      height: isZero ? 0.9 : 1.1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    style: GoogleFonts.alexandria(
                      fontSize: 12, // 12-13sp muted label
                      fontWeight: FontWeight.w600,
                      color: isAlert
                          ? (isDark ? AppColors.darkRed : AppColors.lightRed)
                          : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
