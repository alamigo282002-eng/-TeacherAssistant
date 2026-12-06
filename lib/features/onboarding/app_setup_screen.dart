import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../../core/services/background_optimization_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/widgets/app_scale_button.dart';
import '../settings/settings_provider.dart';
import '../shell/main_shell.dart';

enum SetupItemStatus { granted, denied, permanentlyDenied, checking }

class AppSetupItem {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color iconColor;
  final bool isEssential;
  SetupItemStatus status;

  AppSetupItem({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.iconColor,
    required this.isEssential,
    this.status = SetupItemStatus.checking,
  });
}

class AppSetupScreen extends StatefulWidget {
  final bool isReviewMode;

  const AppSetupScreen({super.key, this.isReviewMode = false});

  @override
  State<AppSetupScreen> createState() => _AppSetupScreenState();
}

class _AppSetupScreenState extends State<AppSetupScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  bool _requestingAll = false;

  late List<AppSetupItem> _items;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initItems();
    _checkAllPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAllPermissions(silent: true);
    }
  }

  void _initItems() {
    _items = [
      AppSetupItem(
        id: 'storage',
        title: 'إدارة الملفات والتصدير',
        description:
            'حفظ وتصدير كشوف الدرجات والتقارير بصيغة PDF، وحفظ الصور والشهادات على الجهاز.',
        icon: Icons.folder_shared_rounded,
        iconColor: const Color(0xFF16A34A),
        isEssential: true,
      ),
      AppSetupItem(
        id: 'battery',
        title: 'استثناء قيود توفير البطارية',
        description:
            'منع نظام أندرويد من إيقاف مؤقت الحصة والمهام الخلفية لضمان عمل التطبيق باستمرار.',
        icon: Icons.battery_charging_full_rounded,
        iconColor: const Color(0xFF7C3AED),
        isEssential: false,
      ),
    ];
  }

  Future<void> _checkAllPermissions({bool silent = false}) async {
    if (!silent) {
      setState(() => _loading = true);
    }

    for (final item in _items) {
      item.status = await _checkSinglePermission(item.id);
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<SetupItemStatus> _checkSinglePermission(String id) async {
    if (kIsWeb) return SetupItemStatus.granted;

    switch (id) {
      case 'storage':
        if (Platform.isAndroid) {
          final s1 = await Permission.storage.status;
          if (s1.isGranted) return SetupItemStatus.granted;
          final s2 = await Permission.photos.status;
          if (s2.isGranted) return SetupItemStatus.granted;
          if (s1.isPermanentlyDenied || s2.isPermanentlyDenied) {
            return SetupItemStatus.permanentlyDenied;
          }
          return SetupItemStatus.denied;
        }
        return SetupItemStatus.granted;

      case 'battery':
        if (Platform.isAndroid) {
          final isIgnoring =
              await BackgroundOptimizationService.isIgnoringBatteryOptimizations();
          return isIgnoring ? SetupItemStatus.granted : SetupItemStatus.denied;
        }
        return SetupItemStatus.granted;

      default:
        return SetupItemStatus.granted;
    }
  }

  Future<void> _requestSinglePermission(AppSetupItem item) async {
    if (kIsWeb) {
      setState(() => item.status = SetupItemStatus.granted);
      return;
    }

    switch (item.id) {
      case 'storage':
        var status = await Permission.storage.request();
        if (!status.isGranted) {
          status = await Permission.photos.request();
        }
        if (status.isGranted) {
          item.status = SetupItemStatus.granted;
        } else if (status.isPermanentlyDenied) {
          item.status = SetupItemStatus.permanentlyDenied;
        } else {
          item.status = SetupItemStatus.denied;
        }
        break;

      case 'battery':
        await BackgroundOptimizationService.requestIgnoreBatteryOptimizations();
        break;
    }

    if (mounted) {
      setState(() {});
      await _checkAllPermissions(silent: true);
    }
  }

  Future<void> _requestAllPermissionsSequentially() async {
    setState(() => _requestingAll = true);

    for (final item in _items) {
      if (item.status != SetupItemStatus.granted) {
        await _requestSinglePermission(item);
        await Future.delayed(const Duration(milliseconds: 300));
      }
    }

    if (mounted) {
      setState(() => _requestingAll = false);
    }
  }

  Future<void> _completeSetupAndProceed() async {
    final settings = context.read<SettingsProvider>();
    await settings.setOnboardingDone(true);

    if (mounted) {
      if (widget.isReviewMode) {
        Navigator.pop(context);
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) =>
                const MainShell(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
            transitionDuration: const Duration(milliseconds: 400),
          ),
          (route) => false,
        );
      }
    }
  }

  int get _grantedCount =>
      _items.where((i) => i.status == SetupItemStatus.granted).length;
  double get _progress =>
      _items.isEmpty ? 0.0 : (_grantedCount / _items.length);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bottomNavHeight = MediaQuery.of(context).padding.bottom;
    final safeBottom = bottomNavHeight > 0 ? (bottomNavHeight + 16.0) : 24.0;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'إعداد التطبيق',
          style: GoogleFonts.changa(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        automaticallyImplyLeading: widget.isReviewMode,
        actions: [
          if (!widget.isReviewMode)
            TextButton(
              onPressed: _completeSetupAndProceed,
              child: Text(
                'تخطي الآن',
                style: GoogleFonts.alexandria(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      // 1. Header Banner Card
                      _buildHeaderCard(isDark),
                      const SizedBox(height: 14),

                      // 2. Progress & One-Click Grant Bar
                      _buildProgressCard(isDark),
                      const SizedBox(height: 18),

                      // 3. Section Title
                      Row(
                        children: [
                          const Icon(
                            Icons.checklist_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'الأذونات والصلاحيات (واحدة تلو الأخرى):',
                            style: GoogleFonts.changa(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? AppColors.darkText
                                  : AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // 4. Permissions List Cards
                      ..._items.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _buildPermissionCard(item, isDark),
                        ),
                      ),
                    ],
                  ),
                ),

                // 5. Bottom Sticky Action Area
                Container(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, safeBottom),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : Colors.white,
                    border: Border(
                      top: BorderSide(
                        color: isDark
                            ? AppColors.darkBorder
                            : const Color(0xFFE2E8F0),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton(
                        onPressed: _completeSetupAndProceed,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.isReviewMode
                                  ? 'حفظ والعودة للإعدادات'
                                  : (_grantedCount >= 3
                                        ? 'إكمال الإعداد وبدء استخدام التطبيق'
                                        : 'متابعة الدخول للتطبيق ←'),
                              style: GoogleFonts.changa(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  // Header Banner Card
  Widget _buildHeaderCard(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF132E20) : const Color(0xFFDCFCE7),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              size: 26,
              color: Color(0xFF16A34A),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'تهيئة صلاحيات التطبيق',
                  style: GoogleFonts.changa(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkText : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'لضمان إرسال التنبيهات في موعدها وحفظ ملفاتك بنجاح، يحتاج مساعد المعلم إلى الأذونات التالية. يمكنك منحها واحدة بواحدة بالأسفل.',
                  style: GoogleFonts.alexandria(
                    fontSize: 12.5,
                    height: 1.5,
                    color: isDark ? AppColors.darkMuted : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Progress & Quick Grant All Card
  Widget _buildProgressCard(bool isDark) {
    final percentInt = (_progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'حالة التجهيز: تم منح $_grantedCount من ${_items.length} أذونات',
                style: GoogleFonts.alexandria(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : AppColors.ink,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _progress >= 0.7
                      ? (isDark
                            ? const Color(0xFF132E20)
                            : const Color(0xFFDCFCE7))
                      : (isDark
                            ? const Color(0xFF281F10)
                            : const Color(0xFFFEF3C7)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${ArabicNumbers.convert(percentInt)}%',
                  style: GoogleFonts.changa(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: _progress >= 0.7
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFD97706),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Linear Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 8,
              backgroundColor: isDark
                  ? const Color(0xFF334155)
                  : const Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation<Color>(
                _progress >= 0.7 ? const Color(0xFF16A34A) : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Shortcut button: Grant All Sequentially
          if (_grantedCount < _items.length)
            AppScaleButton(
              onTap: _requestingAll
                  ? () {}
                  : _requestAllPermissionsSequentially,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF1E3A5F)
                      : const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF2563EB)
                        : const Color(0xFFBFDBFE),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_requestingAll)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF2563EB),
                        ),
                      )
                    else
                      const Icon(
                        Icons.flash_on_rounded,
                        size: 18,
                        color: Color(0xFF2563EB),
                      ),
                    const SizedBox(width: 8),
                    Text(
                      _requestingAll
                          ? 'جارٍ طلب الصلاحيات بالترتيب...'
                          : 'منح جميع الصلاحيات دفعة واحدة',
                      style: GoogleFonts.alexandria(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF2563EB),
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

  // Single Permission Item Card
  Widget _buildPermissionCard(AppSetupItem item, bool isDark) {
    final isGranted = item.status == SetupItemStatus.granted;
    final isDeniedForever = item.status == SetupItemStatus.permanentlyDenied;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isGranted
              ? (isDark ? const Color(0xFF1A5836) : const Color(0xFF86EFAC))
              : (isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
          width: isGranted ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon Box
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isGranted
                      ? (isDark
                            ? const Color(0xFF132E20)
                            : const Color(0xFFDCFCE7))
                      : (isDark
                            ? const Color(0xFF334155)
                            : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isGranted ? Icons.check_circle_rounded : item.icon,
                  size: 22,
                  color: isGranted ? const Color(0xFF16A34A) : item.iconColor,
                ),
              ),
              const SizedBox(width: 12),

              // Title & Badges
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: GoogleFonts.alexandria(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: isDark
                                  ? AppColors.darkText
                                  : AppColors.ink,
                            ),
                          ),
                        ),
                        // Requirement tag
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: item.isEssential
                                ? (isDark
                                      ? const Color(0xFF3B1D1D)
                                      : const Color(0xFFFEE2E2))
                                : (isDark
                                      ? const Color(0xFF1A2A3A)
                                      : const Color(0xFFE0F2FE)),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            item.isEssential ? 'أساسية' : 'اختيارية',
                            style: GoogleFonts.alexandria(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: item.isEssential
                                  ? const Color(0xFFDC2626)
                                  : const Color(0xFF0284C7),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.description,
                      style: GoogleFonts.alexandria(
                        fontSize: 12,
                        height: 1.45,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Action Button / Granted Status Indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (isGranted)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF132E20)
                        : const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFF16A34A),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: Color(0xFF16A34A),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'تم التفعيل بنجاح',
                        style: GoogleFonts.alexandria(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF16A34A),
                        ),
                      ),
                    ],
                  ),
                )
              else if (isDeniedForever)
                ElevatedButton.icon(
                  onPressed: openAppSettings,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEA580C),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.settings_rounded, size: 14),
                  label: Text(
                    'فتح إعدادات الهاتف',
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: () => _requestSinglePermission(item),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.check_rounded, size: 14),
                  label: Text(
                    'منح الصلاحية الآن ←',
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
