import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/dot_grid_pattern.dart';
import '../home_provider.dart';
import 'home_live_clock.dart';
import 'home_stats_row.dart';

/// ويدجت الترويسة الذكية العلوية للشاشة الرئيسية (Modern Slim Smart Header)
/// تعتمد على اللون الزمردي الأنيق ونمط النقاط الهادئ مع احترام كامل لمنطقة شريط الحالة
class HomeHeaderSection extends StatelessWidget {
  final HomeProvider homeP;
  final bool isDark;
  final String teacherName;
  final Function(int tabIndex)? onNavigateTab;
  final VoidCallback onRefreshHome;

  const HomeHeaderSection({
    super.key,
    required this.homeP,
    required this.isDark,
    required this.teacherName,
    this.onNavigateTab,
    required this.onRefreshHome,
  });

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour >= 4 && hour < 12) return 'صباح الخير';
    if (hour >= 12 && hour < 17) return 'مساء الخير';
    return 'مساء الخير';
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final formattedTeacherName = teacherName.startsWith('أ.')
        ? teacherName
        : 'أ. $teacherName';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: DotGridSurface(
        color: const Color(0xFF1A422F),
        border: isDark ? Border(bottom: BorderSide(color: AppColors.darkBorder, width: 1)) : null,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        child: SafeArea(
          top: true,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, topPadding > 0 ? 8 : 14, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // الصف العلوي: التحية + فاصل + ويدجت التاريخ والأرقام الشرقية
                Row(
                  children: [
                    Text(
                      _getGreeting(),
                      style: GoogleFonts.alexandria(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFF3EBD6).withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '·',
                      style: TextStyle(
                        color: const Color(0xFFF3EBD6).withValues(alpha: 0.5),
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: HomeLiveClockWidget(),
                    ),
                  ],
                ),
                const SizedBox(height: 4),

                // اسم المعلم
                Text(
                  formattedTeacherName,
                  style: GoogleFonts.changa(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFF3EBD6),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 14),

                // صف المؤشرات الرئيسية المتوازن (كل الطلاب + الغياب النهاردة)
                HomeStatsRow(
                  homeP: homeP,
                  isDark: isDark,
                  onNavigateTab: onNavigateTab,
                  onRefreshHome: onRefreshHome,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
