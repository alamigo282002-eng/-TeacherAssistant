import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_toast.dart';
import '../../core/widgets/confirmation_dialog.dart';
import 'settings_provider.dart';

/// ═══════════════════════════════════════════════════════════════════════════════
/// 🔤 FONT SETTINGS SCREEN (شاشة إعدادات حجم وتنسيق الخط)
/// A unified typography center locked to the standard Arabic font (Alexandria)
/// with exactly TWO distinct font size options (عادي 100% / كبير 115%)
/// and font weight customization with a live dynamic preview.
/// ═══════════════════════════════════════════════════════════════════════════════
class FontSettingsScreen extends StatelessWidget {
  const FontSettingsScreen({super.key});

  TextStyle _getStyle({
    required double fontSize,
    FontWeight fontWeight = FontWeight.normal,
    Color? color,
    double? height,
  }) {
    return GoogleFonts.alexandria(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.bg,
      appBar: AppBar(
        title: Text(
          'حجم وتنسيق الخط',
          style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.restart_alt_rounded),
            tooltip: 'استعادة الإعدادات الافتراضية',
            onPressed: () => _confirmReset(context, settings),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          // 1. Live Interactive Preview Card
          _buildLivePreviewCard(context, settings, isDark, primaryColor),
          const SizedBox(height: 18),

          // 2. Quick Summary Badge Card
          _buildActiveSettingsSummaryCard(context, settings, isDark, primaryColor),
          const SizedBox(height: 22),

          // 3. Section: حجم الخط (حجمان: عادي / كبير)
          _buildSectionHeader('حجم الخط والنصوص', isDark),
          _buildTwoFontSizeSelector(context, settings, isDark, primaryColor),
          const SizedBox(height: 22),

          // 4. Section: وزن وسُمك الخط
          _buildSectionHeader('سُمك ووزن الخط', isDark),
          _buildFontWeightSection(context, settings, isDark, primaryColor),
          const SizedBox(height: 28),

          // 5. Reset to Defaults Button
          Center(
            child: OutlinedButton.icon(
              onPressed: () => _confirmReset(context, settings),
              icon: const Icon(Icons.restore_rounded, size: 18),
              label: Text(
                'استعادة الحجم والوزن الافتراضي',
                style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: isDark ? AppColors.darkMuted : AppColors.muted,
                side: BorderSide(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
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
  // 1. LIVE INTERACTIVE TYPOGRAPHY PREVIEW CARD
  // -------------------------------------------------------------
  Widget _buildLivePreviewCard(BuildContext context, SettingsProvider settings, bool isDark, Color primaryColor) {
    final scale = settings.fontScale;
    final isBold = settings.boldFont;
    final isLarge = settings.isLargeFont;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F1A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: primaryColor.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: primaryColor.withValues(alpha: isDark ? 0.08 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header with Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: primaryColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.preview_rounded, color: primaryColor, size: 18),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'معاينة حية ومباشرة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.changa(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: primaryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'تجوال · ${isLarge ? 'حجم كبير (115%)' : 'حجم عادي (100%)'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.alexandria(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: primaryColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Headline Sample
          Text(
            'مساعد المعلم - تقرير الحصة الأسبوعية',
            style: _getStyle(
              fontSize: 17 * scale,
              fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
              color: isDark ? Colors.white : AppColors.ink,
            ),
          ),
          const SizedBox(height: 8),

          // Body Text Sample
          Text(
            'تم تسجيل حضور 28 طالباً بنجاح، ومتابعة سداد الاشتراكات الشهرية وتحديث درجات الاختبار الأسبوعي بدقة واحترافية.',
            style: _getStyle(
              fontSize: 13.5 * scale,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.normal,
              color: isDark ? AppColors.darkMuted : const Color(0xFF475569),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),

          // Data Metrics Strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2A23) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? const Color(0xFF2A3D32) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceAround,
              spacing: 12,
              runSpacing: 8,
              children: [
                _buildMetricChip(
                  icon: Icons.people_outline_rounded,
                  label: '28 طالب',
                  scale: scale,
                  isBold: isBold,
                  isDark: isDark,
                ),
                _buildMetricChip(
                  icon: Icons.payments_outlined,
                  label: '3,400 ج.م',
                  scale: scale,
                  isBold: isBold,
                  isDark: isDark,
                ),
                _buildMetricChip(
                  icon: Icons.check_circle_outline_rounded,
                  label: 'نسبة الحضور 95%',
                  scale: scale,
                  isBold: isBold,
                  isDark: isDark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Sample interactive button preview
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: primaryColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.picture_as_pdf_rounded, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'تصدير التقرير PDF',
                    style: _getStyle(
                      fontSize: 12.5 * scale,
                      fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricChip({
    required IconData icon,
    required String label,
    required double scale,
    required bool isBold,
    required bool isDark,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF059669)),
        const SizedBox(width: 5),
        Text(
          label,
          style: _getStyle(
            fontSize: 12 * scale,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
            color: isDark ? Colors.white70 : const Color(0xFF334155),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------
  // 2. ACTIVE SETTINGS SUMMARY CARD
  // -------------------------------------------------------------
  Widget _buildActiveSettingsSummaryCard(BuildContext context, SettingsProvider settings, bool isDark, Color primaryColor) {
    final isLarge = settings.isLargeFont;
    final isBold = settings.boldFont;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1B2420) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF2A3830) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.format_size_rounded, color: primaryColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الحجم والتنسيق الحالي',
                  style: GoogleFonts.alexandria(
                    fontSize: 11,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'خط تجوال · ${isLarge ? 'حجم كبير (115%)' : 'حجم عادي (100%)'} · ${isBold ? 'خط عريض بارز' : 'خط قياسي متوازن'}',
                  style: GoogleFonts.alexandria(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : AppColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------
  // 3. TWO FONT SIZE OPTIONS (عادي 100% / كبير 115%)
  // -------------------------------------------------------------
  Widget _buildTwoFontSizeSelector(BuildContext context, SettingsProvider settings, bool isDark, Color primaryColor) {
    final isLarge = settings.isLargeFont;

    return Column(
      children: [
        // Option 1: عادي (1.0)
        _buildSizeOptionCard(
          context: context,
          title: 'حجم عادي (القياسي)',
          percentage: '100%',
          description: 'الحجم القياسي المتوازن، مناسب لكافة الشاشات والقوائم اليومية.',
          sampleText: 'مثال: قائمة الطلاب والحصص والمصروفات بالحجم العادي',
          isSelected: !isLarge,
          isDark: isDark,
          primaryColor: primaryColor,
          onTap: () async {
            HapticFeedback.selectionClick();
            await settings.setFontScale(1.0);
          },
        ),
        const SizedBox(height: 10),

        // Option 2: كبير (1.15)
        _buildSizeOptionCard(
          context: context,
          title: 'حجم كبير (مكبر وواضح)',
          percentage: '115%',
          description: 'نصوص وأرقام مكبرة لراحة فائقة في القراءة وسهولة الرؤية السريعة.',
          sampleText: 'مثال: قائمة الطلاب والحصص والمصروفات بالحجم الكبير',
          isSelected: isLarge,
          isDark: isDark,
          primaryColor: primaryColor,
          onTap: () async {
            HapticFeedback.selectionClick();
            await settings.setFontScale(1.15);
          },
        ),
      ],
    );
  }

  Widget _buildSizeOptionCard({
    required BuildContext context,
    required String title,
    required String percentage,
    required String description,
    required String sampleText,
    required bool isSelected,
    required bool isDark,
    required Color primaryColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? const Color(0xFF1E2E25) : const Color(0xFFEDF7F1))
              : (isDark ? AppColors.darkCard : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? primaryColor
                : (isDark ? const Color(0xFF2A352E) : const Color(0xFFE2E8F0)),
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: primaryColor.withValues(alpha: 0.10),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Radio Indicator
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                color: isSelected ? primaryColor : (isDark ? AppColors.darkMuted : const Color(0xFF94A3B8)),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.alexandria(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? primaryColor : (isDark ? Colors.white : AppColors.ink),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? primaryColor.withValues(alpha: 0.15)
                              : (isDark ? const Color(0xFF26332C) : const Color(0xFFF1F5F9)),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          percentage,
                          style: GoogleFonts.changa(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? primaryColor : (isDark ? AppColors.darkMuted : AppColors.muted),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      color: isDark ? AppColors.darkMuted : const Color(0xFF64748B),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF141C18) : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isDark ? const Color(0xFF24332A) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Text(
                      sampleText,
                      style: GoogleFonts.alexandria(
                        fontSize: percentage == '115%' ? 13.5 : 12,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white70 : const Color(0xFF334155),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // 4. FONT WEIGHT & BOLDNESS SECTION
  // -------------------------------------------------------------
  Widget _buildFontWeightSection(BuildContext context, SettingsProvider settings, bool isDark, Color primaryColor) {
    return Material(
      color: isDark ? AppColors.darkCard : Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: isDark ? const Color(0xFF2A352E) : const Color(0xFFE2E8F0),
        ),
      ),
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        secondary: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: primaryColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.format_bold_rounded, color: primaryColor, size: 22),
        ),
        title: Text(
          'خط عريض مميز',
          style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          settings.boldFont
              ? 'مفعّل (يمنح كل النصوص والأرقام سماكة مضاعفة ووضوحاً فائقاً)'
              : 'قياسي (الوزن الافتراضي المتوازن للنصوص)',
          style: GoogleFonts.alexandria(
            fontSize: 12,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
          ),
        ),
        value: settings.boldFont,
        activeThumbColor: primaryColor,
        onChanged: (val) async {
          HapticFeedback.selectionClick();
          await settings.setBoldFont(val);
        },
      ),
    );
  }

  // -------------------------------------------------------------
  // 5. RESET TO DEFAULTS FLOW
  // -------------------------------------------------------------
  Future<void> _confirmReset(BuildContext context, SettingsProvider settings) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'استعادة حجم وتنسيق الخط',
      message: 'هل تريد استعادة الإعدادات الافتراضية (الحجم العادي 100% والخط المتوازن)؟',
      confirmLabel: 'استعادة',
      danger: false,
    );

    if (confirmed == true && context.mounted) {
      await settings.resetFontSettings();
      if (context.mounted) {
        AppToast.showSuccess(context, 'تمت استعادة إعدادات الخط الافتراضية بنجاح');
      }
    }
  }
}
