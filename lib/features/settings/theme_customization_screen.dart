import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_icon_style.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_preset.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import 'settings_provider.dart';

/// ═══════════════════════════════════════════════════════════════════════════════
/// 🎨 THEME & ICON CUSTOMIZATION CENTER
/// Simple, modern, and unified: Light/Dark modes, single Primary Color,
/// and Outline vs Filled icon styles.
/// ═══════════════════════════════════════════════════════════════════════════════
class ThemeCustomizationScreen extends StatefulWidget {
  const ThemeCustomizationScreen({super.key});

  @override
  State<ThemeCustomizationScreen> createState() => _ThemeCustomizationScreenState();
}

class _ThemeCustomizationScreenState extends State<ThemeCustomizationScreen> {
  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final rawPrimary = settings.customPrimaryColor ??
        (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);
    
    // In dark mode, ensure adequate luminance and contrast so it's never too dark to see
    final effectivePrimary = isDark
        ? AppThemePresets.ensureAccessibleDarkColor(rawPrimary)
        : rawPrimary;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.bg,
      appBar: AppBar(
        title: Text(
          'تخصيص المظهر والأيقونات',
          style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.restart_alt_rounded),
            tooltip: 'استعادة الإعدادات الافتراضية',
            onPressed: () => _confirmResetAll(context, settings),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          // 1. Live Interactive Preview Card
          _buildLivePreviewCard(context, settings, isDark, effectivePrimary),
          const SizedBox(height: 20),

          // 2. Mode Selector (Light & Dark only)
          _buildSectionHeader('وضع المظهر (Theme Mode)', isDark),
          _buildModeSelector(context, settings, isDark),
          const SizedBox(height: 22),

          // 3. Single Primary Color Selection
          _buildSectionHeader('اللون الرئيسي للتطبيق (Primary Color)', isDark),
          _buildPrimaryColorSection(context, settings, isDark, rawPrimary, effectivePrimary),
          const SizedBox(height: 24),

          // 4. UI Icon Style Section (Outline vs Filled only)
          _buildSectionHeader('نمط الأيقونات (Icon Style)', isDark),
          _buildIconStyleSection(context, settings, isDark, effectivePrimary),
          const SizedBox(height: 16),

          // 5. Individual Icon Selection
          _buildIndividualIconsCard(context, settings, isDark),
          const SizedBox(height: 26),

          // 6. Reset Button
          Center(
            child: OutlinedButton.icon(
              onPressed: () => _confirmResetAll(context, settings),
              icon: const Icon(Icons.restore_rounded, size: 18),
              label: Text(
                'استعادة المظهر والأيقونات الافتراضية',
                style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: isDark ? AppColors.darkMuted : AppColors.muted,
                side: BorderSide(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, right: 4),
      child: Text(
        title,
        style: GoogleFonts.changa(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: isDark ? AppColors.darkText : AppColors.primary,
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // 1. LIVE PREVIEW CARD
  // -------------------------------------------------------------
  Widget _buildLivePreviewCard(
    BuildContext context,
    SettingsProvider settings,
    bool isDark,
    Color primary,
  ) {
    final style = settings.iconStyleEnum;
    final overrides = settings.customIconOverrides;

    final background = isDark ? AppColors.darkBg : AppColors.lightBg;
    final contrastRatio = AppThemePresets.getContrastRatio(primary, background);
    final isGoodContrast = contrastRatio >= 3.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14201A) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: primary.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: isDark ? 0.20 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      AppIcons.get(AppIconKey.featureSettings, style: style, overrides: overrides),
                      color: primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'معاينة حية للمظهر الموحد',
                    style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: isGoodContrast
                      ? const Color(0xFF16A34A).withValues(alpha: 0.15)
                      : const Color(0xFFDC2626).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isGoodContrast ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                      size: 13,
                      color: isGoodContrast ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isGoodContrast
                          ? 'تباين ممتاز (${contrastRatio.toStringAsFixed(1)}:1)'
                          : 'تباين منخفض',
                      style: GoogleFonts.alexandria(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: isGoodContrast ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Sample Component Mockup
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A2620) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        AppIcons.get(AppIconKey.navStudents, style: style, overrides: overrides),
                        color: AppThemePresets.getAccessibleTextColor(primary),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مجموعة النخبة الثانوية', style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 13)),
                          Text('٢٤ طالب • سنتر الأوائل', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.muted)),
                        ],
                      ),
                    ),
                    // Light background chip using primary color
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: isDark ? 0.22 : 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'نشط',
                        style: GoogleFonts.alexandria(fontSize: 11.5, fontWeight: FontWeight.bold, color: primary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: AppThemePresets.getAccessibleTextColor(primary),
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {},
                        icon: Icon(AppIcons.get(AppIconKey.featureAttendance, style: style, overrides: overrides), size: 16),
                        label: Text('تسجيل حضور', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: primary,
                          side: BorderSide(color: primary.withValues(alpha: 0.6)),
                          backgroundColor: primary.withValues(alpha: isDark ? 0.12 : 0.05),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () {},
                        icon: Icon(AppIcons.get(AppIconKey.featureFinance, style: style, overrides: overrides), size: 16),
                        label: Text('الماليات', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // 2. DISPLAY MODE SELECTOR (Light & Dark only)
  // -------------------------------------------------------------
  Widget _buildModeSelector(BuildContext context, SettingsProvider settings, bool isDark) {
    final modes = [
      {'key': 'light', 'label': 'الوضع الفاتح (Light)', 'icon': Icons.light_mode_rounded},
      {'key': 'dark', 'label': 'الوضع الداكن (Dark)', 'icon': Icons.dark_mode_rounded},
    ];

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
      ),
      padding: const EdgeInsets.all(6),
      child: Row(
        children: modes.map((m) {
          final isSelected = settings.appThemeMode == m['key'];
          return Expanded(
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                settings.setAppThemeMode(m['key'] as String);
              },
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? const Color(0xFF1E382B) : const Color(0xFFE8F5E9))
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: isSelected
                      ? Border.all(color: isDark ? AppColors.darkPrimary : AppColors.primary, width: 1.5)
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      m['icon'] as IconData,
                      size: 19,
                      color: isSelected
                          ? (isDark ? AppColors.darkPrimary : AppColors.primary)
                          : (isDark ? AppColors.darkMuted : AppColors.muted),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      m['label'] as String,
                      style: GoogleFonts.alexandria(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                        color: isSelected
                            ? (isDark ? Colors.white : AppColors.ink)
                            : (isDark ? AppColors.darkMuted : AppColors.muted),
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

  // -------------------------------------------------------------
  // 3. SINGLE PRIMARY COLOR PICKER (Curated 6 Colors Only)
  // -------------------------------------------------------------
  Widget _buildPrimaryColorSection(
    BuildContext context,
    SettingsProvider settings,
    bool isDark,
    Color rawPrimary,
    Color effectivePrimary,
  ) {
    final currentColorName = AppThemePresets.getColorName(rawPrimary);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'لون موحد لكافة عناصر التطبيق:',
                      style: GoogleFonts.alexandria(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkText : AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'اللون الحالي: $currentColorName',
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: effectivePrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: effectivePrimary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: [
                    BoxShadow(
                      color: effectivePrimary.withValues(alpha: 0.5),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 6 Curated Colors in an Elegant Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: AppThemePresets.curatedPrimaries.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 2.8,
            ),
            itemBuilder: (context, index) {
              final color = AppThemePresets.curatedPrimaries[index];
              final isSelected = rawPrimary.toARGB32() == color.toARGB32();
              final colorName = AppThemePresets.getColorName(color);
              final onColor = AppThemePresets.getAccessibleTextColor(color);

              return InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  settings.setPrimaryColor(color);
                },
                borderRadius: BorderRadius.circular(14),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? color.withValues(alpha: isDark ? 0.25 : 0.12)
                        : (isDark ? const Color(0xFF16231D) : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected ? color : (isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
                      width: isSelected ? 2.0 : 1.0,
                    ),
                    boxShadow: [
                      if (isSelected)
                        BoxShadow(
                          color: color.withValues(alpha: 0.25),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.4),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: isSelected
                            ? Center(
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 16,
                                  color: onColor,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          colorName,
                          style: GoogleFonts.alexandria(
                            fontSize: 11.5,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                            color: isSelected
                                ? (isDark ? Colors.white : color)
                                : (isDark ? AppColors.darkText : AppColors.ink),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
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

  // -------------------------------------------------------------
  // 4. UI ICON STYLES (Outline & Filled only)
  // -------------------------------------------------------------
  Widget _buildIconStyleSection(
    BuildContext context,
    SettingsProvider settings,
    bool isDark,
    Color primary,
  ) {
    return Column(
      children: AppIcons.availableStyles.map((styleInfo) {
        final isSelected = settings.iconStyle == styleInfo.id;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? const Color(0xFF1E2E25) : const Color(0xFFF0FDF4))
                : Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? primary : (isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
              width: isSelected ? 2.0 : 1.0,
            ),
          ),
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              settings.setIconStyle(styleInfo.id);
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isSelected ? primary : (isDark ? const Color(0xFF1E2420) : const Color(0xFFF1F5F9)),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Icon(
                        styleInfo.sampleIcon,
                        color: isSelected ? Colors.white : (isDark ? Colors.white70 : AppColors.ink),
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          styleInfo.label,
                          style: GoogleFonts.changa(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: isSelected ? primary : (isDark ? Colors.white : AppColors.ink),
                          ),
                        ),
                        Text(
                          styleInfo.description,
                          style: GoogleFonts.alexandria(
                            fontSize: 11,
                            color: isDark ? AppColors.darkMuted : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Icons sampler strip
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(AppIcons.get(AppIconKey.navStudents, style: styleInfo.style), size: 19, color: isSelected ? primary : (isDark ? AppColors.darkMuted : AppColors.muted)),
                      const SizedBox(width: 6),
                      Icon(AppIcons.get(AppIconKey.featureFinance, style: styleInfo.style), size: 19, color: isSelected ? primary : (isDark ? AppColors.darkMuted : AppColors.muted)),
                      const SizedBox(width: 6),
                      Icon(AppIcons.get(AppIconKey.actionAdd, style: styleInfo.style), size: 19, color: isSelected ? primary : (isDark ? AppColors.darkMuted : AppColors.muted)),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Icon(
                    isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    color: isSelected ? primary : (isDark ? AppColors.darkMuted : Colors.grey.shade400),
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // -------------------------------------------------------------
  // 5. INDIVIDUAL ICON SELECTION CARD
  // -------------------------------------------------------------
  Widget _buildIndividualIconsCard(BuildContext context, SettingsProvider settings, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF6366F1).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.touch_app_rounded, color: Color(0xFF6366F1), size: 22),
        ),
        title: Text(
          'تخصيص أيقونات محددة فردياً',
          style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 13.5),
        ),
        subtitle: Text(
          'تغيير رمز أيقونة الطلاب، المجموعات، المالية، أو الحضور بشكل خاص',
          style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.muted),
        ),
        trailing: const Icon(Icons.chevron_left_rounded, size: 22),
        onTap: () => _showIndividualIconsSheet(context, settings, isDark),
      ),
    );
  }

  void _showIndividualIconsSheet(BuildContext context, SettingsProvider settings, bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.72,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'اختر الرمز المفضل لكل قسم',
                    style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: AppIcons.customizableIcons.entries.map((entry) {
                    final key = entry.key;
                    final options = entry.value;

                    String getSectionTitle(AppIconKey k) {
                      switch (k) {
                        case AppIconKey.navHome:
                          return 'أيقونة الرئيسية';
                        case AppIconKey.navGroups:
                          return 'أيقونة المجموعات';
                        case AppIconKey.navStudents:
                          return 'أيقونة الطلاب';
                        case AppIconKey.navSchedule:
                          return 'أيقونة الجدول';
                        case AppIconKey.featureFinance:
                          return 'أيقونة الماليات';
                        case AppIconKey.featureAttendance:
                          return 'أيقونة الحضور والغياب';
                        case AppIconKey.featureExams:
                          return 'أيقونة الامتحانات';
                        case AppIconKey.featureNotes:
                          return 'أيقونة الملاحظات';
                        default:
                          return k.name;
                      }
                    }

                    final currentSelectedId = settings.customIconOverrides[key.name];

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF18201C) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(getSectionTitle(key), style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 13)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: options.map((opt) {
                              final isChosen = currentSelectedId == opt.id;
                              return ChoiceChip(
                                label: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(opt.icon, size: 16),
                                    const SizedBox(width: 6),
                                    Text(opt.label, style: GoogleFonts.alexandria(fontSize: 11.5)),
                                  ],
                                ),
                                selected: isChosen,
                                onSelected: (val) {
                                  HapticFeedback.selectionClick();
                                  if (val) {
                                    settings.setIconOverride(key.name, opt.id);
                                  } else {
                                    settings.setIconOverride(key.name, '');
                                  }
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------
  // 6. CONFIRM RESET
  // -------------------------------------------------------------
  Future<void> _confirmResetAll(BuildContext context, SettingsProvider settings) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'استعادة الإعدادات الافتراضية؟',
      message: 'هل تريد إعادة ضبط المظهر العام، الألوان، وأنماط الأيقونات إلى النمط الافتراضي؟',
      confirmLabel: 'استعادة الافتراضي',
      danger: true,
    );

    if (confirmed == true && mounted && context.mounted) {
      await settings.resetTheme();
      await settings.resetIcons();
      if (context.mounted) {
        AppToast.showSuccess(context, 'تمت استعادة المظهر والأيقونات الافتراضية بنجاح');
      }
    }
  }
}
