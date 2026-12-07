import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/contact_helper.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../auth/lock_provider.dart';
import '../developer/developer_options_screen.dart';
import '../onboarding/app_setup_screen.dart';
import 'backup_screen.dart';
import 'cloud_backup_provider.dart';
import 'font_settings_screen.dart';
import 'privacy_policy_screen.dart';
import 'settings_provider.dart';
import 'theme_customization_screen.dart';
import 'trash_screen.dart';
import 'whatsapp_templates_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  T? _maybeWatch<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: true);
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final lockP = context.watch<LockProvider>();
    final cloud = _maybeWatch<CloudBackupProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isExam = settings.examMode;

    return Scaffold(
      backgroundColor: isExam
          ? AppColors.examBg
          : (isDark ? AppColors.darkBg : AppColors.bg),
      appBar: AppBar(
        title: Text(
          'الإعدادات',
          style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          if (cloud != null) ...[
            _buildSectionHeader(
              title: 'الحساب والنسخ السحابي',
              icon: Icons.account_circle_rounded,
              iconColor: isDark ? AppColors.darkPrimary : AppColors.primary,
              isDark: isDark,
            ),
            _groupedCard(
              isDark: isDark,
              children: [
                _buildCloudAccountTopRow(context, cloud, isDark),
              ],
            ),
          ],

          // ── 1. المظهر والخط ──
          _buildSectionHeader(
            title: 'المظهر والخط',
            icon: Icons.palette_rounded,
            iconColor: isDark ? AppColors.darkPrimary : AppColors.primary,
            isDark: isDark,
          ),
          _groupedCard(
            isDark: isDark,
            children: [
              _buildThemeModeRow(context, settings, isDark),
              _buildFontSettingsRow(context, settings, isDark),
            ],
          ),

          // ── 2. قوالب التواصل والمراسلة ──
          _buildSectionHeader(
            title: 'قوالب التواصل والمراسلة',
            icon: Icons.chat_bubble_outline_rounded,
            iconColor: isDark ? AppColors.darkPrimary : AppColors.primary,
            isDark: isDark,
          ),
          _groupedCard(
            isDark: isDark,
            children: [
              _buildWhatsAppTemplatesRow(context, isDark),
            ],
          ),

          // ── 3. الأمان وقفل التطبيق ──
          _buildSectionHeader(
            title: 'الأمان وقفل التطبيق',
            icon: Icons.lock_outline_rounded,
            iconColor: isDark ? AppColors.darkPrimary : AppColors.primary,
            isDark: isDark,
          ),
          _buildSecurityCard(context, lockP, isDark),
          const SizedBox(height: 10),

          // ── 4. البيانات ──
          _buildSectionHeader(
            title: 'البيانات',
            icon: Icons.folder_rounded,
            iconColor: isDark ? AppColors.darkPrimary : AppColors.primary,
            isDark: isDark,
          ),
          _groupedCard(
            isDark: isDark,
            children: [
              _buildBackupRow(context, isDark),
              _buildTrashRow(context, isDark),
            ],
          ),

          // ── 5. النظام ومعلومات التطبيق ──
          _buildSectionHeader(
            title: 'النظام ومعلومات التطبيق',
            icon: Icons.info_outline_rounded,
            iconColor: isDark ? AppColors.darkPrimary : AppColors.primary,
            isDark: isDark,
          ),
          _groupedCard(
            isDark: isDark,
            children: [
              _buildAppSetupPermissionsRow(context, isDark),
              _buildBetaVersionAndChangelogRow(context, isDark),
              if (settings.developerMode)
                _buildDeveloperOptionsRow(context, isDark),
            ],
          ),

          const SizedBox(height: 4),
          _buildAboutTile(context, isDark),
        ],
      ),
    );
  }

  // =============================================================
  // SECTION HEADERS & GROUPED CARDS
  // =============================================================
  Widget _buildSectionHeader({
    required String title,
    required IconData icon,
    required Color iconColor,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 14, right: 4, left: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: GoogleFonts.changa(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.primary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupedCard({required List<Widget> children, required bool isDark}) {
    final isExam = context.read<SettingsProvider>().examMode;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isExam
              ? AppColors.examBorder
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              for (int i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1)
                  Divider(
                    height: 1,
                    thickness: 0.7,
                    indent: 58,
                    endIndent: 14,
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Widget child, bool isDark) {
    final isExam = context.read<SettingsProvider>().examMode;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isExam
              ? AppColors.examBorder
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: 1.0,
        ),
      ),
      child: child,
    );
  }

  Widget _buildCloudAccountTopRow(
    BuildContext context,
    CloudBackupProvider cloud,
    bool isDark,
  ) {
    final primary = isDark ? AppColors.darkPrimary : AppColors.primary;
    final muted = isDark ? AppColors.darkMuted : AppColors.muted;
    final bg = isDark ? const Color(0xFF143526) : const Color(0xFFDCFCE7);
    final account = cloud.account;

    if (account == null) {
      return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: _buildLeadingIcon(Icons.cloud_sync_rounded, primary, bg),
        title: Text(
          'تسجيل الدخول بحساب Google',
          style: GoogleFonts.alexandria(
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          'ربط Drive لحفظ واستعادة نسخك الاحتياطية المشفّرة',
          style: GoogleFonts.alexandria(fontSize: 12, color: muted),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'ربط',
              style: GoogleFonts.alexandria(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: primary,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_forward_ios_rounded, size: 13),
          ],
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const BackupScreen()),
        ),
      );
    }

    final displayName = account.displayName?.trim().isNotEmpty == true
        ? account.displayName!
        : 'حساب Google متصل';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: _buildLeadingIcon(Icons.cloud_done_rounded, primary, bg),
      title: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.alexandria(
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      subtitle: Text(
        account.email,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.alexandria(fontSize: 12, color: muted),
      ),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 13),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const BackupScreen()),
      ),
    );
  }

  Widget _buildLeadingIcon(IconData icon, Color color, Color bg) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(child: Icon(icon, color: color, size: 19)),
    );
  }

  // =============================================================
  // SECTION 1: المظهر والخط
  // =============================================================
  Widget _buildThemeModeRow(
    BuildContext context,
    SettingsProvider settings,
    bool isDark,
  ) {
    final modeLabel = settings.appThemeMode == 'dark'
        ? 'الوضع الداكن'
        : 'الوضع الفاتح';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(
        isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
        const Color(0xFF6366F1),
        isDark ? const Color(0xFF1E1B4B) : const Color(0xFFEEF2FF),
      ),
      title: Text(
        'مظهر التطبيق (Theme Mode)',
        style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.bold),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        'التبديل الفوري بين الوضع الفاتح والوضع الداكن',
        style: GoogleFonts.alexandria(
          fontSize: 12,
          color: isDark ? AppColors.darkMuted : AppColors.muted,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF133224) : const Color(0xFFFAF6EA),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Text(
              modeLabel,
              style: GoogleFonts.alexandria(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_ios_rounded, size: 13),
        ],
      ),
      onTap: () => _showThemePickerModal(context, settings, isDark),
    );
  }

  Widget _buildFontSettingsRow(
    BuildContext context,
    SettingsProvider settings,
    bool isDark,
  ) {
    final isLarge = settings.isLargeFont;
    final sizeLabel = isLarge ? 'كبير (115%)' : 'عادي (100%)';
    final weightLabel = settings.boldFont ? ' · خط عريض' : '';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(
        Icons.format_size_rounded,
        const Color(0xFF2563EB),
        isDark ? const Color(0xFF172554) : const Color(0xFFDBEAFE),
      ),
      title: Text(
        'حجم وتنسيق الخط',
        style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'الحجم: $sizeLabel$weightLabel',
        style: GoogleFonts.alexandria(
          fontSize: 12,
          color: isDark ? AppColors.darkMuted : AppColors.muted,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2420) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              isLarge ? 'كبير' : 'عادي',
              style: GoogleFonts.alexandria(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_ios_rounded, size: 13),
        ],
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FontSettingsScreen()),
        );
      },
    );
  }

  // =============================================================
  // SECTION 2: قوالب التواصل والمراسلة
  // =============================================================
  Widget _buildWhatsAppTemplatesRow(BuildContext context, bool isDark) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(
        Icons.chat_bubble_outline_rounded,
        const Color(0xFF16A34A),
        isDark ? const Color(0xFF143526) : const Color(0xFFDCFCE7),
      ),
      title: Text(
        'قوالب رسائل الواتساب الجاهزة',
        style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'تخصيص نصوص رسائل الغياب والمالية والدرجات',
        style: GoogleFonts.alexandria(
          fontSize: 12,
          color: isDark ? AppColors.darkMuted : AppColors.muted,
        ),
      ),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 13),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const WhatsAppTemplatesScreen()),
        );
      },
    );
  }

  // =============================================================
  // SECTION 3: الأمان وقفل التطبيق
  // =============================================================
  Widget _buildSecurityCard(
    BuildContext context,
    LockProvider lockP,
    bool isDark,
  ) {
    return _card(
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: lockP.isLockEnabled
                            ? (isDark
                                  ? const Color(0xFF143526)
                                  : const Color(0xFFDCFCE7))
                            : (isDark
                                  ? const Color(0xFF1E2420)
                                  : const Color(0xFFF1F5F9)),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        lockP.isLockEnabled
                            ? Icons.lock_rounded
                            : Icons.lock_open_rounded,
                        color: lockP.isLockEnabled
                            ? (isDark
                                  ? const Color(0xFF4ADE80)
                                  : const Color(0xFF166534))
                            : (isDark ? AppColors.darkMuted : AppColors.muted),
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'قفل التطبيق وحماية البيانات',
                          style: GoogleFonts.changa(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          lockP.isLockEnabled
                              ? 'البيانات محمية برمز PIN / البصمة'
                              : 'التطبيق غير محمي برمز مرور',
                          style: GoogleFonts.alexandria(
                            fontSize: 11.5,
                            color: isDark
                                ? AppColors.darkMuted
                                : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: lockP.isLockEnabled
                        ? (isDark
                              ? const Color(0xFF143526)
                              : const Color(0xFFDCFCE7))
                        : (isDark
                              ? const Color(0xFF263342)
                              : const Color(0xFFF1F5F9)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    lockP.isLockEnabled ? 'مفعّل' : 'معطّل',
                    style: GoogleFonts.alexandria(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: lockP.isLockEnabled
                          ? (isDark
                                ? const Color(0xFF4ADE80)
                                : const Color(0xFF166534))
                          : (isDark ? AppColors.darkMuted : AppColors.muted),
                    ),
                  ),
                ),
              ],
            ),
            if (!lockP.isLockEnabled) ...[
              const SizedBox(height: 12),
              Text(
                'قم بتعيين رمز PIN مكوّن من 4 أرقام لحماية درجات الطلاب وسجلات الحضور والمالية، مع إمكانية الفتح ببصمة الإصبع أو Face ID.',
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  height: 1.4,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
              ),
              const SizedBox(height: 14),
              AppScaleButton(
                onTap: () => _showSetupPinDialog(context, lockP),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF10B981) : AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.shield_rounded,
                        color: isDark ? AppColors.darkOnPrimary : Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'إعداد وتفعيل رمز PIN والبصمة',
                        style: GoogleFonts.changa(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkOnPrimary : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),

              // Biometric switch
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.fingerprint_rounded,
                          size: 20,
                          color: Color(0xFF10B981),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'الفتح ببصمة الإصبع / الوجه',
                            style: GoogleFonts.alexandria(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    value: lockP.useBiometric,
                    activeThumbColor: isDark
                        ? const Color(0xFF4ADE80)
                        : AppColors.primary,
                    onChanged: (v) => _toggleBiometrics(context, lockP, v),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              // Change Pin & Disable Lock buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.password_rounded, size: 16),
                      label: Text(
                        'تغيير PIN',
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: () => _showChangePinDialog(context, lockP),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFDC2626),
                        side: const BorderSide(color: Color(0xFFDC2626)),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.lock_open_rounded, size: 16),
                      label: Text(
                        'تعطيل القفل',
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      onPressed: () => _showDisableLockDialog(context, lockP),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      isDark,
    );
  }

  // =============================================================
  // SECTION 4: البيانات
  // =============================================================
  Widget _buildBackupRow(BuildContext context, bool isDark) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(
        Icons.backup_rounded,
        isDark ? AppColors.darkPrimary : AppColors.primary,
        isDark ? const Color(0xFF143526) : const Color(0xFFDCFCE7),
      ),
      title: Text(
        'النسخ الاحتياطي والاستعادة',
        style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'نسخ محلي مشفّر وحفظ سحابي على Google Drive',
        style: GoogleFonts.alexandria(
          fontSize: 12,
          color: isDark ? AppColors.darkMuted : AppColors.muted,
        ),
      ),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 13),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const BackupScreen()),
      ),
    );
  }

  Widget _buildTrashRow(BuildContext context, bool isDark) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(
        Icons.delete_outline_rounded,
        const Color(0xFFDC2626),
        isDark ? const Color(0xFF3B1212) : const Color(0xFFFEE2E2),
      ),
      title: Text(
        'سلة المهملات والمحذوفات',
        style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'الطلاب والمجموعات المحذوفة مؤخراً وإمكانية استرجاعها',
        style: GoogleFonts.alexandria(
          fontSize: 12,
          color: isDark ? AppColors.darkMuted : AppColors.muted,
        ),
      ),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 13),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const TrashScreen()),
      ),
    );
  }

  // =============================================================
  // SECTION 5: النظام ومعلومات التطبيق
  // =============================================================
  Widget _buildAppSetupPermissionsRow(BuildContext context, bool isDark) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(
        Icons.verified_user_rounded,
        const Color(0xFF16A34A),
        isDark ? const Color(0xFF143526) : const Color(0xFFDCFCE7),
      ),
      title: Text(
        'إعداد التطبيق وصلاحيات النظام',
        style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'فحص وتفعيل أذونات الملفات وتحسين أداء الخلفية',
        style: GoogleFonts.alexandria(
          fontSize: 11.5,
          color: isDark ? AppColors.darkMuted : AppColors.muted,
        ),
      ),
      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 13),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const AppSetupScreen(isReviewMode: true),
        ),
      ),
    );
  }

  Widget _buildBetaVersionAndChangelogRow(BuildContext context, bool isDark) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(
        Icons.rocket_launch_rounded,
        const Color(0xFF2563EB),
        isDark ? const Color(0xFF172554) : const Color(0xFFDBEAFE),
      ),
      title: Text(
        'سجل التحديثات والإصدار',
        style: GoogleFonts.alexandria(fontSize: 14, fontWeight: FontWeight.bold),
      ),
      subtitle: Text(
        'Tutorly — v${AppConstants.appVersion}',
        style: GoogleFonts.alexandria(
          fontSize: 12,
          color: isDark ? AppColors.darkMuted : AppColors.muted,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E2420) : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'v${AppConstants.appVersion}',
              style: GoogleFonts.alexandria(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_ios_rounded, size: 13),
        ],
      ),
      onTap: () => _showChangelogDialog(context, isDark),
    );
  }

  Widget _buildDeveloperOptionsRow(BuildContext context, bool isDark) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: _buildLeadingIcon(
        Icons.terminal_rounded,
        const Color(0xFFF59E0B),
        isDark ? const Color(0xFF2B1D0E) : const Color(0xFFFEF3C7),
      ),
      title: Text(
        'خيارات المطور والتجريب (Developer)',
        style: GoogleFonts.alexandria(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: const Color(0xFFD97706),
        ),
      ),
      subtitle: Text(
        'توليد بيانات وهمية، اختبار الضغط والأسماء، وتصفير الإعدادات',
        style: GoogleFonts.alexandria(
          fontSize: 11.5,
          color: isDark ? AppColors.darkMuted : AppColors.muted,
        ),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2A2216) : const Color(0xFFFBF6EE),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFE8D5B5), width: 1),
        ),
        child: Text(
          'DEV',
          style: GoogleFonts.changa(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            color: isDark ? AppColors.darkOrange : AppColors.lightOrange,
          ),
        ),
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DeveloperOptionsScreen()),
        );
      },
    );
  }

  Widget _buildAboutTile(BuildContext context, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.school_rounded,
                color: AppColors.primary,
                size: 24,
              ),
              const SizedBox(width: 10),
              Text(
                'Tutorly',
                style: GoogleFonts.changa(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: isDark ? const Color(0xFF4ADE80) : AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'نظام إدارة متكامل للمعلمين مصمم لدعم وتيسير تنظيم المجموعات، رصد الحضور، متابعة الدرجات، والماليات بأعلى كفاءة وبشكل أوفلاين 100%.',
            style: GoogleFonts.alexandria(
              fontSize: 12,
              height: 1.45,
              color: isDark ? AppColors.darkMuted : AppColors.muted,
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()),
            ),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.privacy_tip_rounded,
                    size: 18,
                    color: isDark ? const Color(0xFF4ADE80) : AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'سياسة الخصوصية',
                    style: GoogleFonts.alexandria(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFF4ADE80)
                          : AppColors.primary,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 16),
          InkWell(
            onTap: () => ContactHelper.openWhatsApp(
              AppConstants.developerWhatsAppNumber,
              text: 'السلام عليكم، تواصل بخصوص تطبيق Tutorly',
            ),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.chat_rounded,
                    size: 18,
                    color: Color(0xFF25D366),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'تواصل مع الدعم الفني (${AppConstants.developerWhatsAppNumber})',
                    style: GoogleFonts.alexandria(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF25D366),
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 13,
                    color: Color(0xFF25D366),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =============================================================
  // MODALS & DIALOGS
  void _showThemePickerModal(
    BuildContext context,
    SettingsProvider settings,
    bool isDark,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final currentMode = settings.appThemeMode;

        Widget themeCard({
          required String modeKey,
          required String title,
          required String subtitle,
          required IconData icon,
          required Color iconColor,
          required Color iconBg,
          required Color activeBorderColor,
        }) {
          final isSelected = currentMode == modeKey;

          return InkWell(
            onTap: () async {
              await settings.setAppThemeMode(modeKey);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isSelected
                    ? (isDark ? const Color(0xFF133224) : AppColors.lightBg)
                    : (isDark ? AppColors.darkCard : AppColors.lightCard),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? activeBorderColor
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: isSelected ? 2.0 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isSelected ? activeBorderColor : iconBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Icon(
                        icon,
                        color: isSelected ? const Color(0xFFF3EBD6) : iconColor,
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.changa(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isSelected
                                ? activeBorderColor
                                : (isDark
                                      ? AppColors.darkText
                                      : AppColors.lightInk),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: GoogleFonts.alexandria(
                            fontSize: 11.5,
                            color: isDark
                                ? AppColors.darkMuted
                                : AppColors.lightMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: isSelected
                        ? activeBorderColor
                        : (isDark ? AppColors.darkMuted : AppColors.lightMuted),
                    size: 22,
                  ),
                ],
              ),
            ),
          );
        }

        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : AppColors.lightCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF133224)
                              : const Color(0xFFFAF6EA),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.palette_rounded,
                          color: isDark
                              ? AppColors.darkPrimary
                              : AppColors.lightPrimary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'اختر مظهر التطبيق',
                        style: GoogleFonts.changa(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              themeCard(
                modeKey: 'light',
                title: 'الوضع الفاتح',
                subtitle: 'خلفية بيج دافئة مع درجات الأخضر الزيتي',
                icon: Icons.light_mode_rounded,
                iconColor: AppColors.lightPrimary,
                iconBg: const Color(0xFFFAF6EA),
                activeBorderColor: AppColors.lightPrimary,
              ),
              themeCard(
                modeKey: 'dark',
                title: 'الوضع الداكن',
                subtitle: 'خلفية ليلية زيتية مع نصوص فاتحة مريحة للعين',
                icon: Icons.dark_mode_rounded,
                iconColor: const Color(0xFF2F6B4D),
                iconBg: const Color(0xFF1A422F),
                activeBorderColor: const Color(0xFF2F6B4D),
              ),

              const SizedBox(height: 4),

              // MOD-31: إحياء شاشة تخصيص المظهر والأيقونات —
              // نظام الثيم (ThemePreset + AppIconStyle) مُطبَّق في التطبيق فعلًا،
              // لكن واجهة اختياره كانت مفقودة ⇒ لا يستطيع المعلم تخصيص ألوانه.
              InkWell(
                onTap: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ThemeCustomizationScreen()),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF133224) : AppColors.lightBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Icon(
                            Icons.tune_rounded,
                            color: isDark
                                ? AppColors.darkPrimary
                                : AppColors.lightPrimary,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تخصيص المظهر والأيقونات',
                              style: GoogleFonts.changa(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'ألوان التطبيق · نمط الأيقونات · تخصيص أيقونة',
                              style: GoogleFonts.alexandria(
                                fontSize: 11.5,
                                color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_left_rounded,
                        color: isDark ? AppColors.darkMuted : AppColors.lightMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _toggleBiometrics(
    BuildContext context,
    LockProvider lockP,
    bool enable,
  ) async {
    if (enable) {
      final localAuth = LocalAuthentication();
      try {
        final canBio =
            await localAuth.canCheckBiometrics ||
            await localAuth.isDeviceSupported();
        if (!canBio) {
          if (context.mounted) {
            AppToast.showWarning(
              context,
              'جهازك لا يدعم التحقق البيومتري أو لم يتم تسجيل بصمة في إعدادات النظام',
              belowAppBar: true,
            );
          }
          return;
        }

        final authenticated = await localAuth.authenticate(
          localizedReason:
              'التحقق من الهوية لتفعيل الفتح بالبصمة لتطبيق مُساعِد المُعلِّم',
          options: const AuthenticationOptions(
            stickyAuth: true,
            biometricOnly: false,
          ),
        );

        if (authenticated) {
          await lockP.setBiometric(true);
          if (context.mounted) {
            AppToast.showSuccess(
              context,
              'تم تفعيل الفتح بالبصمة بنجاح',
              belowAppBar: true,
            );
          }
        } else {
          if (context.mounted) {
            AppToast.showError(
              context,
              'فشل التحقق من البصمة، لم يتم التفعيل',
              belowAppBar: true,
            );
          }
        }
      } catch (e) {
        if (context.mounted) {
          AppToast.showError(
            context,
            'تعذر تشغيل مستشعر البصمة: $e',
            belowAppBar: true,
          );
        }
      }
    } else {
      await lockP.setBiometric(false);
      if (context.mounted) {
        AppToast.showInfo(
          context,
          'تم إيقاف الفتح بالبصمة',
          belowAppBar: true,
        );
      }
    }
  }

  void _showSetupPinDialog(BuildContext context, LockProvider lockP) async {
    final pinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool enableBiometric = true;
    String? errorText;

    final localAuth = LocalAuthentication();
    bool canBio = false;
    try {
      canBio =
          await localAuth.canCheckBiometrics ||
          await localAuth.isDeviceSupported();
    } catch (_) {}

    if (!context.mounted) return;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.shield_rounded,
                color: AppColors.primary,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                'تعيين رمز PIN الجديد',
                style: GoogleFonts.changa(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'أدخل رمز PIN مكوّن من 4 أرقام لتأمين بياناتك:',
                  style: GoogleFonts.alexandria(
                    fontSize: 13,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: pinCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  obscureText: true,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.changa(
                    fontSize: 22,
                    letterSpacing: 10,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'رمز PIN الجديد (4 أرقام)',
                    hintText: '••••',
                    prefixIcon: Icon(
                      Icons.pin_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: confirmCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  obscureText: true,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.changa(
                    fontSize: 22,
                    letterSpacing: 10,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'تأكيد رمز PIN',
                    hintText: '••••',
                    prefixIcon: Icon(
                      Icons.check_circle_outline_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: Color(0xFFDC2626),
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            errorText!,
                            style: GoogleFonts.alexandria(
                              color: const Color(0xFFDC2626),
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (canBio) ...[
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: enableBiometric,
                    onChanged: (v) => setDialogState(() => enableBiometric = v),
                    title: Text(
                      'تفعيل البصمة أيضاً',
                      style: GoogleFonts.alexandria(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      'فتح سريع ببصمة الإصبع أو Face ID',
                      style: GoogleFonts.alexandria(
                        fontSize: 11,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                      ),
                    ),
                    activeThumbColor: AppColors.primary,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                final p1 = pinCtrl.text.trim();
                final p2 = confirmCtrl.text.trim();
                if (p1.length != 4) {
                  setDialogState(
                    () => errorText = 'يجب أن يتكون الرمز من 4 أرقام بالضبط',
                  );
                  return;
                }
                if (p1 != p2) {
                  setDialogState(
                    () => errorText =
                        'الرمزان غير متطابقين، تأكد من كتابتهما بشكل صحيح',
                  );
                  return;
                }

                await lockP.enableLock(
                  pin: p1,
                  useBiometric: canBio ? enableBiometric : false,
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  AppToast.showSuccess(
                    context,
                    'تم تفعيل قفل التطبيق بنجاح',
                    belowAppBar: true,
                  );
                }
              },
              child: const Text('تفعيل القفل'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePinDialog(BuildContext context, LockProvider lockP) {
    final oldPinCtrl = TextEditingController();
    final newPinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? errorText;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.password_rounded,
                color: AppColors.primary,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                'تغيير رمز PIN',
                style: GoogleFonts.changa(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: oldPinCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  obscureText: true,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.changa(
                    fontSize: 20,
                    letterSpacing: 8,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'رمز PIN الحالي',
                    hintText: '••••',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: newPinCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  obscureText: true,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.changa(
                    fontSize: 20,
                    letterSpacing: 8,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'رمز PIN الجديد (4 أرقام)',
                    hintText: '••••',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: confirmCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  obscureText: true,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.changa(
                    fontSize: 20,
                    letterSpacing: 8,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'تأكيد الرمز الجديد',
                    hintText: '••••',
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorText!,
                    style: GoogleFonts.alexandria(
                      color: const Color(0xFFDC2626),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                final oldP = oldPinCtrl.text.trim();
                final newP = newPinCtrl.text.trim();
                final confP = confirmCtrl.text.trim();

                if (lockP.isPinConfigured && !lockP.verifyOldPin(oldP)) {
                  setDialogState(() => errorText = 'الرمز الحالي غير صحيح');
                  return;
                }
                if (newP.length != 4) {
                  setDialogState(
                    () => errorText = 'الرمز الجديد يجب أن يتكون من 4 أرقام',
                  );
                  return;
                }
                if (newP != confP) {
                  setDialogState(
                    () => errorText = 'الرمز الجديد وتأكيده غير متطابقين',
                  );
                  return;
                }

                await lockP.updatePin(newP);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  AppToast.showSuccess(
                    context,
                    'تم تحديث رمز القفل بنجاح',
                    belowAppBar: true,
                  );
                }
              },
              child: const Text('حفظ الرمز'),
            ),
          ],
        ),
      ),
    );
  }

  void _showDisableLockDialog(BuildContext context, LockProvider lockP) {
    final pinCtrl = TextEditingController();
    String? errorText;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.no_encryption_gmailerrorred_rounded,
                color: Color(0xFFDC2626),
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                'إلغاء قفل التطبيق',
                style: GoogleFonts.changa(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'أدخل رمز PIN الحالي للتأكيد وإلغاء حماية التطبيق:',
                style: GoogleFonts.alexandria(
                  fontSize: 13,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                obscureText: true,
                textAlign: TextAlign.center,
                style: GoogleFonts.changa(
                  fontSize: 22,
                  letterSpacing: 10,
                  fontWeight: FontWeight.bold,
                ),
                decoration: const InputDecoration(
                  labelText: 'رمز PIN الحالي',
                  hintText: '••••',
                  prefixIcon: Icon(Icons.pin_rounded, color: AppColors.primary),
                ),
              ),
              if (errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  errorText!,
                  style: GoogleFonts.alexandria(
                    color: const Color(0xFFDC2626),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                final pin = pinCtrl.text.trim();
                if (lockP.isPinConfigured && !lockP.verifyOldPin(pin)) {
                  setDialogState(() => errorText = 'رمز PIN غير صحيح');
                  return;
                }
                await lockP.disableLock();
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  AppToast.showInfo(
                    context,
                    'تم إلغاء حماية التطبيق',
                    belowAppBar: true,
                  );
                }
              },
              child: const Text('تعطيل القفل'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangelogDialog(BuildContext context, bool isDark) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            const Icon(
              Icons.rocket_launch_rounded,
              color: AppColors.primary,
              size: 22,
            ),
            const SizedBox(width: 8),
            Text(
              'سجل التحديثات v${AppConstants.appVersion}',
              style: GoogleFonts.changa(
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildChangelogItem(
                'إعادة تنظيم الإعدادات في أقسام أوضح وأقل ازدحاماً.',
              ),
              _buildChangelogItem(
                'إزالة الخيارات غير المستخدمة من شاشة الإعدادات.',
              ),
              _buildChangelogItem('تحسين تجربة المظهر والخط.'),
              _buildChangelogItem('دعم الوضع الفاتح والداكن مع تبديل فوري.'),
              _buildChangelogItem('إدارة سلة المهملات واسترجاع المحذوفات.'),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(ctx).primaryColor,
              foregroundColor: Colors.white,
            ),
            child: const Text('رائع، حسناً'),
          ),
        ],
      ),
    );
  }

  Widget _buildChangelogItem(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '• ',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.alexandria(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
