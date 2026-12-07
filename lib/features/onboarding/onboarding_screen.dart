import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/widgets/app_scale_button.dart';
import '../../core/widgets/app_toast.dart';
import '../auth/lock_provider.dart';
import '../settings/backup_screen.dart';
import '../settings/cloud_backup_provider.dart';
import '../settings/settings_provider.dart';
import '../shell/main_shell.dart';
import 'widgets/onboarding_pattern_background.dart';

class _OnboardingPermissionItem {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color iconColor;
  bool isGranted = false;
  bool isChecking = false;

  _OnboardingPermissionItem({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.iconColor,
  });
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with WidgetsBindingObserver {
  int _currentStep = 1; 
  // Steps:
  // 1: Profile & Name
  // 2: Subjects Selection
  // 3: Setup Mode (Quick Default vs Custom Detailed)
  // 4: Theme, Font Scale & Bold (2 Themes only)
  // 5: Security & Optional Security Question
  // 6: WhatsApp Community (جروب معلمي مصر)
  // 7: Permissions Setup (صلاحيات التطبيق)
  final int _totalSteps = 7;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _confirmPinController = TextEditingController();
  final TextEditingController _customSubjectController = TextEditingController();
  final TextEditingController _securityAnswerController = TextEditingController();
  final TextEditingController _customSecurityQuestionController = TextEditingController();

  final _step1FormKey = GlobalKey<FormState>();

  // Step 2: Subjects
  List<String> _selectedSubjects = [];
  final Set<String> _customSubjects = {};

  // Step 3: Setup Mode & Core System Preferences
  String _setupMode = 'default'; // 'default' or 'custom'
  String _defaultPaymentMode = 'monthly'; // 'monthly', 'per_session'
  String _defaultContactMethod = 'ask'; // 'ask', 'parent', 'student'

  // Step 4: Theme Mode & Font (2 themes only: Light & Dark)
  bool _isDarkSelected = true;
  bool _isBoldSelected = false;
  bool _isExamModeSelected = false;
  double _selectedFontScale = 1.0;

  // Step 5: Security & Lock
  bool _enableLock = false;
  bool _enableBiometric = true;
  bool _enableSecurityQuestion = false;
  String _selectedSecurityQuestion = 'ما هو اسم أول مدرسة عملت بها؟';
  final List<String> _presetSecurityQuestions = [
    'ما هو اسم أول مدرسة عملت بها؟',
    'ما هي مادتك المفضلة أثناء دراستك؟',
    'ما هو اسم مدينتك المفضلة أو مسقط رأسك؟',
    'ما هو اسم المعلم أو الأستاذ المفضل لديك في صغرك؟',
    'سؤال مخصص...',
  ];

  // Step 7: Permissions
  late List<_OnboardingPermissionItem> _permissionItems;
  bool _requestingAllPermissions = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initPermissionItems();
    _checkPermissions(silent: true);

    final settings = context.read<SettingsProvider>();
    if (settings.teacherName != 'المعلم' && settings.teacherName.isNotEmpty) {
      _nameController.text = settings.teacherName;
    }
    if (settings.teacherPhone.isNotEmpty) {
      _phoneController.text = settings.teacherPhone;
    }
    if (settings.onboardingDone && settings.mySubjects.isNotEmpty) {
      _selectedSubjects = List.from(settings.mySubjects);
      for (final s in _selectedSubjects) {
        if (!AppConstants.defaultSubjects.contains(s)) {
          _customSubjects.add(s);
        }
      }
    } else {
      _selectedSubjects = [];
    }

    _isDarkSelected = settings.darkMode;
    _isBoldSelected = settings.boldFont;
    _isExamModeSelected = false;
    _selectedFontScale = settings.fontScale;
    _defaultPaymentMode = settings.defaultPaymentMode;
    _defaultContactMethod = settings.defaultContactMethod;
  }

  void _initPermissionItems() {
    _permissionItems = [
      _OnboardingPermissionItem(
        id: 'storage',
        title: 'الملفات والنسخ الاحتياطي',
        description: 'حفظ واسترجاع النسخ الاحتياطية وتصدير كشوف الدرجات PDF',
        icon: Icons.folder_shared_rounded,
        iconColor: const Color(0xFF16A34A),
      ),
    ];
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _currentStep == 7) {
      _checkPermissions(silent: true);
    }
  }

  Future<void> _checkPermissions({bool silent = false}) async {
    for (final item in _permissionItems) {
      if (!silent) item.isChecking = true;
      try {
        switch (item.id) {
          case 'storage':
            final s1 = await Permission.storage.status;
            final s2 = await Permission.photos.status;
            item.isGranted = s1.isGranted || s2.isGranted;
            break;
        }
      } catch (_) {
        item.isGranted = false;
      }
      item.isChecking = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> _requestSinglePermission(_OnboardingPermissionItem item) async {
    setState(() => item.isChecking = true);
    try {
      switch (item.id) {
        case 'storage':
          var status = await Permission.storage.request();
          if (!status.isGranted) {
            status = await Permission.photos.request();
          }
          item.isGranted = status.isGranted;
          break;
      }
    } catch (_) {}
    item.isChecking = false;
    if (mounted) setState(() {});
  }

  Future<void> _requestAllPermissions() async {
    if (_requestingAllPermissions) return;
    setState(() => _requestingAllPermissions = true);
    for (final item in _permissionItems) {
      if (!item.isGranted) {
        await _requestSinglePermission(item);
        await Future.delayed(const Duration(milliseconds: 200));
      }
    }
    if (mounted) {
      setState(() => _requestingAllPermissions = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _nameController.dispose();
    _phoneController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    _customSubjectController.dispose();
    _securityAnswerController.dispose();
    _customSecurityQuestionController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == 1) {
      if (_step1FormKey.currentState?.validate() ?? false) {
        setState(() => _currentStep = 2);
      }
    } else if (_currentStep == 2) {
      if (_selectedSubjects.isEmpty) {
        AppToast.showWarning(
          context,
          'يرجى اختيار مادة دراسية واحدة على الأقل للمتابعة',
        );
        return;
      }
      setState(() => _currentStep = 3);
    } else if (_currentStep == 3) {
      if (_setupMode == 'default') {
        // Fast start: skip to WhatsApp Community (Step 6)
        setState(() => _currentStep = 6);
      } else {
        setState(() => _currentStep = 4);
      }
    } else if (_currentStep == 4) {
      setState(() => _currentStep = 5);
    } else if (_currentStep == 5) {
      if (_enableLock) {
        final pin = _pinController.text.trim();
        final confirmPin = _confirmPinController.text.trim();
        if (pin.length < 4) {
          AppToast.showWarning(
            context,
            'يرجى إدخال رمز القفل مكوناً من ${ArabicNumbers.convert(4)} أرقام على الأقل لتفعيل القفل',
          );
          return;
        }
        if (pin != confirmPin) {
          AppToast.showError(
            context,
            'رمز القفل وتأكيد الرمز غير متطابقين، يرجى إعادة التأكد',
          );
          return;
        }
      }
      setState(() => _currentStep = 6);
    } else if (_currentStep == 6) {
      setState(() => _currentStep = 7);
      _checkPermissions(silent: true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _requestAllPermissions();
      });
    } else {
      _finishOnboarding();
    }
  }

  void _previousStep() {
    if (_currentStep == 6 && _setupMode == 'default') {
      setState(() => _currentStep = 3);
    } else if (_currentStep > 1) {
      setState(() => _currentStep--);
    }
  }

  Future<void> _openWhatsAppCommunity() async {
    final uri = Uri.parse(AppConstants.whatsappCommunityUrl);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri);
      }
    } catch (_) {
      if (mounted) {
        AppToast.showWarning(
          context,
          'تعذر فتح رابط الجروب، يرجى المحاولة لاحقاً',
        );
      }
    }
  }

  Future<void> _finishOnboarding() async {
    final rawName = _nameController.text.trim();
    final name = rawName.isNotEmpty ? rawName : 'المعلم';
    final phone = _phoneController.text.trim();

    // Secret phone: auto-enable exam mode
    final isSecretPhone = phone == '123321123';
    if (isSecretPhone) _isExamModeSelected = true;

    final settings = context.read<SettingsProvider>();
    final lockP = context.read<LockProvider>();

    // 1. Save theme, font scale & font preference
    if (_isDarkSelected) {
      await settings.setAppThemeMode('dark');
    } else {
      await settings.setAppThemeMode('light');
    }
    await settings.setBoldFont(_isBoldSelected);
    await settings.setFontScale(_selectedFontScale);

    // 2. Save Security Lock & PIN & Security Question if chosen
    if (_enableLock && _pinController.text.trim().length >= 4) {
      String? secQuestion;
      String? secAnswer;
      if (_enableSecurityQuestion) {
        secQuestion = _selectedSecurityQuestion == 'سؤال مخصص...'
            ? _customSecurityQuestionController.text.trim()
            : _selectedSecurityQuestion;
        secAnswer = _securityAnswerController.text.trim();
      }

      await lockP.enableLock(
        pin: _pinController.text.trim(),
        useBiometric: _enableBiometric,
        securityQuestion: (secQuestion != null && secQuestion.isNotEmpty) ? secQuestion : null,
        securityAnswer: (secAnswer != null && secAnswer.isNotEmpty) ? secAnswer : null,
      );
    }

    // 4. Save Profile, payment mode, contact method and mark onboarding done
    await settings.setDefaultPaymentMode(_defaultPaymentMode);
    await settings.setDefaultContactMethod(_defaultContactMethod);
    await settings.saveProfile(
      name: name,
      phone: phone,
      subjects: _selectedSubjects,
    );
    await settings.setOnboardingDone(true);

    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const MainShell(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 350),
        ),
        (route) => false,
      );
    }
  }

  T? _maybeWatch<T>(BuildContext context) {
    try {
      return Provider.of<T>(context, listen: true);
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _openCloudRestoreFromOnboarding() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BackupScreen()),
    );
    if (!mounted) return;
    if (context.read<SettingsProvider>().onboardingDone) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MainShell()),
        (_) => false,
      );
    }
  }

  Future<void> _handleOnboardingCloudSignIn(CloudBackupProvider cloud) async {
    if (cloud.isBusy) return;
    final signedIn = await cloud.signIn();
    if (!mounted) return;
    if (signedIn && cloud.account != null) {
      AppToast.showSuccess(
        context,
        'تم ربط حساب Google (${cloud.account!.email}) بنجاح',
      );
    } else if (cloud.errorMessage != null) {
      AppToast.showError(context, cloud.errorMessage!);
    }
  }

  OnboardingStepType _getStepType(int step) {
    switch (step) {
      case 1:
        return OnboardingStepType.profile;
      case 2:
        return OnboardingStepType.subjects;
      case 3:
        return OnboardingStepType.setupMode;
      case 4:
        return OnboardingStepType.themeFont;
      case 5:
        return OnboardingStepType.security;
      case 6:
        return OnboardingStepType.community;
      case 7:
      default:
        return OnboardingStepType.permissions;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _isDarkSelected;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.lightBg,
      body: OnboardingPatternBackground(
        stepType: _getStepType(_currentStep),
        isDark: isDark,
        child: SafeArea(
          child: Column(
            children: [
              // Top Navigation Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Step Indicator Pills
                    Row(
                      children: List.generate(_totalSteps, (index) {
                        final stepNum = index + 1;
                        final isActive = stepNum == _currentStep;
                        final isPast = stepNum < _currentStep;
                        final color = isDark ? AppColors.darkPrimary : AppColors.primary;

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 2.5),
                          width: isActive ? 22 : 6,
                          height: 7,
                          decoration: BoxDecoration(
                            color: (isActive || isPast)
                                ? color
                                : (isDark ? const Color(0xFF1A422F) : const Color(0xFFE2D9C0)),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),

                    // Back button
                    if (_currentStep > 1)
                      IconButton(
                        icon: Icon(
                          Icons.arrow_forward_rounded, // Points right in RTL
                          color: isDark ? AppColors.darkText : AppColors.ink,
                        ),
                        tooltip: 'الخطوة السابقة',
                        onPressed: _previousStep,
                      )
                    else
                      const SizedBox(width: 48, height: 48),
                  ],
                ),
              ),

              // Scrollable Active Step
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 460),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        transitionBuilder: (child, animation) {
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0.04, 0),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        child: KeyedSubtree(
                          key: ValueKey<int>(_currentStep),
                          child: _buildCurrentStep(isDark),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Unified Fixed Bottom Bar
              _buildUnifiedBottomBar(isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCurrentStep(bool isDark) {
    switch (_currentStep) {
      case 1:
        return _buildStep1Profile(isDark);
      case 2:
        return _buildStep2Subjects(isDark);
      case 3:
        return _buildStep3SetupMode(isDark);
      case 4:
        return _buildStep4ThemeAndFont(isDark);
      case 5:
        return _buildStep5Security(isDark);
      case 6:
        return _buildStep6EgyptCommunity(isDark);
      case 7:
      default:
        return _buildStep7Permissions(isDark);
    }
  }

  // =============================================================
  // STEP 1: Profile & User Agreement
  // =============================================================
  Widget _buildStep1Profile(bool isDark) {
    final cloud = _maybeWatch<CloudBackupProvider>(context);
    final primaryCol = isDark ? AppColors.darkPrimary : AppColors.primary;
    return Form(
      key: _step1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 6),
          // Heading with line height and padding to ensure no clipping on 'المُعلِّم'
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 2),
            child: Text(
              'أهلاً بك في Tutorly',
              textAlign: TextAlign.right,
              style: GoogleFonts.changa(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                height: 1.35,
                color: isDark ? AppColors.darkText : AppColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'رفيق المعلم الذكي',
            textAlign: TextAlign.right,
            style: GoogleFonts.alexandria(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: isDark ? AppColors.darkMuted : AppColors.muted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),

          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : AppColors.lightCard,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: CircleAvatar(
                    radius: 34,
                    backgroundColor: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.18),
                    child: Icon(Icons.school_rounded, size: 36, color: isDark ? AppColors.darkAccent : AppColors.primary),
                  ),
                ),
                const SizedBox(height: 18),

                // Name Input - High contrast & Royal Beige
                Text(
                  'اسم المعلم',
                  style: GoogleFonts.alexandria(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkText : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  style: GoogleFonts.alexandria(
                    color: isDark ? AppColors.darkText : AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    hintText: 'مثال: أحمد مصطفى',
                    hintStyle: GoogleFonts.alexandria(color: isDark ? AppColors.darkMuted : AppColors.muted, fontSize: 13),
                    prefixIcon: Icon(Icons.badge_outlined, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 22),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF133224) : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: isDark ? AppColors.darkPrimary : AppColors.primary, width: 1.8),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'يرجى كتابة اسم المعلم' : null,
                ),
                const SizedBox(height: 16),

                // WhatsApp Phone Input
                Text(
                  'رقم هاتف الواتساب',
                  style: GoogleFonts.alexandria(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: isDark ? AppColors.darkText : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  style: GoogleFonts.changa(
                    color: isDark ? AppColors.darkText : AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  decoration: InputDecoration(
                    hintText: '01xxxxxxxxx',
                    hintStyle: GoogleFonts.changa(color: isDark ? AppColors.darkMuted : AppColors.muted, fontSize: 13),
                    prefixIcon: Icon(Icons.phone_outlined, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 22),
                    filled: true,
                    fillColor: isDark ? const Color(0xFF133224) : Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: isDark ? AppColors.darkPrimary : AppColors.primary, width: 1.8),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // User Agreement & Terms Notice - Refined & Minimalist
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF133224) : AppColors.lightCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
              ),
            ),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(Icons.verified_user_rounded, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'بمتابعتك فأنت توافق على شروط اتفاقية الاستخدام وسياسة الخصوصية المحلية (بياناتك محفوظة محلياً مع خيار النسخ السحابي المشفّر عبر Google Drive).',
                        style: GoogleFonts.alexandria(
                          fontSize: 12,
                          color: isDark ? AppColors.darkText : AppColors.ink,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _showUserAgreementDialog(isDark),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: Icon(Icons.info_outline_rounded, size: 15, color: isDark ? AppColors.darkAccent : AppColors.primary),
                    label: Text(
                      'عرض بنود الاتفاقية',
                      style: GoogleFonts.alexandria(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkAccent : AppColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (cloud != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: primaryCol.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          cloud.isSignedIn
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_sync_rounded,
                          color: primaryCol,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cloud.isSignedIn
                                  ? 'تم ربط حساب Google للنسخ السحابي'
                                  : 'تسجيل الدخول بحساب Google (اختياري)',
                              style: GoogleFonts.changa(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: isDark
                                    ? AppColors.darkText
                                    : AppColors.ink,
                              ),
                            ),
                            Text(
                              cloud.isSignedIn && cloud.account != null
                                  ? cloud.account!.email
                                  : 'لحفظ نسخك المشفّرة على Drive أو استعادة نسخة سابقة فوراً.',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.alexandria(
                                fontSize: 11.5,
                                color: isDark
                                    ? AppColors.darkMuted
                                    : AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (!cloud.isSignedIn)
                        TextButton.icon(
                          onPressed: cloud.isBusy
                              ? null
                              : () => _handleOnboardingCloudSignIn(cloud),
                          style: TextButton.styleFrom(
                            foregroundColor: primaryCol,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: cloud.loadingAccount
                              ? SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: primaryCol,
                                  ),
                                )
                              : const Icon(Icons.login_rounded, size: 16),
                          label: Text(
                            'تسجيل الدخول',
                            style: GoogleFonts.alexandria(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      TextButton.icon(
                        onPressed: _openCloudRestoreFromOnboarding,
                        style: TextButton.styleFrom(
                          foregroundColor: isDark
                              ? AppColors.darkMuted
                              : AppColors.muted,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          minimumSize: const Size(0, 34),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.cloud_download_rounded, size: 16),
                        label: Text(
                          'استعادة نسخة سابقة',
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  void _showUserAgreementDialog(bool isDark) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: isDark ? AppColors.darkCard : Colors.white,
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: (isDark ? AppColors.darkPrimary : AppColors.primary).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.shield_rounded, color: isDark ? AppColors.darkPrimary : AppColors.primary, size: 22),
            ),
            const SizedBox(width: 10),
            Text(
              'اتفاقية الاستخدام والخصوصية',
              style: GoogleFonts.changa(fontWeight: FontWeight.bold, fontSize: 16),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildAgreementItem(
                icon: Icons.storage_rounded,
                title: 'بياناتك ملكك ومحفوظة محلياً 100%',
                desc: 'تُخزن جميع سجلات الطلاب، الحضور، الدرجات، والماليات على هاتفك دون مشاركة أو رفع تلقائي.',
                isDark: isDark,
              ),
              const SizedBox(height: 14),
              _buildAgreementItem(
                icon: Icons.privacy_tip_rounded,
                title: 'خصوصية كاملة دون تتبع',
                desc: 'لا يتتبع التطبيق محادثاتك أو جهات اتصالك، ويعمل بكفاءة دون الحاجة لإنترنت.',
                isDark: isDark,
              ),
              const SizedBox(height: 14),
              _buildAgreementItem(
                icon: Icons.backup_rounded,
                title: 'النسخ الاحتياطي بأمان',
                desc: 'يمكنك إنشاء نسخك الاحتياطية وتصدير ملفات PDF بضغطة زر وتأمينها بكلمة مرور.',
                isDark: isDark,
              ),
            ],
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark ? AppColors.darkPrimary : AppColors.primary,
                foregroundColor: isDark ? AppColors.darkOnPrimary : Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                'فهمت وموافق',
                style: GoogleFonts.alexandria(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgreementItem({
    required IconData icon,
    required String title,
    required String desc,
    required bool isDark,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primary, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.alexandria(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                desc,
                style: GoogleFonts.alexandria(
                  fontSize: 11.5,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =============================================================
  // STEP 2: Subjects Selection (Dual Shelf: Available Top / Selected Bottom)
  // =============================================================
  void _addCustomSubject() {
    final val = _customSubjectController.text.trim();
    if (val.isEmpty) return;
    if (_selectedSubjects.contains(val)) {
      AppToast.showInfo(
        context,
        'المادة "$val" مضافة بالفعل في قائمتك المختارة',
        duration: const Duration(seconds: 2),
      );
      return;
    }
    setState(() {
      _selectedSubjects.add(val);
      _customSubjects.add(val);
      _customSubjectController.clear();
    });
  }

  Widget _buildStep2Subjects(bool isDark) {
    final primaryCol = isDark ? AppColors.darkPrimary : AppColors.primary;

    // Available subjects = default subjects + custom subjects NOT currently in _selectedSubjects
    final availableSubjects = <String>[
      ...AppConstants.defaultSubjects.where((s) => !_selectedSubjects.contains(s)),
      ..._customSubjects.where((s) => !_selectedSubjects.contains(s)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        // Title & Description (Right-Aligned)
        Text(
          'ما هي المواد التي تُدرّسها؟',
          textAlign: TextAlign.right,
          style: GoogleFonts.cairo(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: isDark ? const Color(0xFFF8FAFC) : AppColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'اختر مادتك الأساسية أو عدة مواد لتخصيص مجموعاتك وجدولك وتقاريرك.',
          textAlign: TextAlign.right,
          style: GoogleFonts.cairo(
            fontSize: 13,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 18),

        // UNIFIED CONNECTED CARD (Selected at Top, Available below)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _selectedSubjects.isNotEmpty
                  ? primaryCol.withValues(alpha: 0.35)
                  : (isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
              width: _selectedSubjects.isNotEmpty ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Top Section: Selected Subjects
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: primaryCol.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(Icons.check_circle_rounded, size: 18, color: primaryCol),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'المواد المختارة',
                        style: GoogleFonts.cairo(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkText : AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                  if (_selectedSubjects.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: primaryCol.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${ArabicNumbers.convert(_selectedSubjects.length)} مختارة',
                        style: GoogleFonts.cairo(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: primaryCol,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _selectedSubjects.isNotEmpty
                    ? 'اضغط على أي مادة لإزالتها من قائمتك'
                    : 'لم تختر أي مادة بعد. اضغط على أي مادة أدناه لإضافتها لقائمتك',
                textAlign: TextAlign.right,
                style: GoogleFonts.cairo(
                  fontSize: 12,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
              ),
              const SizedBox(height: 12),

              // Selected Subjects Chips or Empty Placeholder
              if (_selectedSubjects.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.start,
                  children: _selectedSubjects.map((subject) {
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _selectedSubjects.remove(subject);
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: primaryCol,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: primaryCol.withValues(alpha: 0.25),
                                blurRadius: 5,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                subject,
                                style: GoogleFonts.cairo(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? AppColors.darkBg : Colors.white,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: isDark ? AppColors.darkBg : Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.touch_app_outlined, size: 18, color: primaryCol),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'اختر مادة واحدة على الأقل لتفعيل زر المتابعة',
                          style: GoogleFonts.cairo(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkMuted : AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Connecting Divider
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    Expanded(child: Divider(color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0), height: 1)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        'المواد المتاحة للإضافة',
                        style: GoogleFonts.cairo(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkMuted : AppColors.muted,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0), height: 1)),
                  ],
                ),
              ),

              // 2. Bottom Section: Available Subjects Chips
              if (availableSubjects.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.start,
                  children: availableSubjects.map((subject) {
                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          setState(() {
                            _selectedSubjects.add(subject);
                          });
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                subject,
                                style: GoogleFonts.cairo(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? AppColors.darkText : AppColors.ink,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.add_circle_outline_rounded,
                                size: 15,
                                color: primaryCol,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                  decoration: BoxDecoration(
                    color: primaryCol.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_outline_rounded, size: 16, color: primaryCol),
                      const SizedBox(width: 8),
                      Text(
                        'تمت إضافة جميع المواد المقترحة ✨',
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: primaryCol,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Custom Subject Addition Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.edit_note_rounded, size: 20, color: primaryCol),
                  const SizedBox(width: 8),
                  Text(
                    'هل تدرّس مادة أخرى غير موجودة؟',
                    style: GoogleFonts.cairo(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: isDark ? AppColors.darkText : AppColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customSubjectController,
                      textAlign: TextAlign.right,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addCustomSubject(),
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                      decoration: InputDecoration(
                        hintText: 'اكتب اسم المادة (مثال: فلسفة، دراسات...)...',
                        hintStyle: GoogleFonts.cairo(
                          fontSize: 12,
                          color: isDark ? AppColors.darkMuted : Colors.black38,
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFA),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: primaryCol,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppScaleButton(
                    onTap: _addCustomSubject,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: primaryCol,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 18,
                            color: isDark ? AppColors.darkBg : Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'إضافة',
                            style: GoogleFonts.cairo(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkBg : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =============================================================
  // STEP 3: Setup Mode (Dedicated Page - Quick Default vs Custom)
  // =============================================================
  Widget _buildStep3SetupMode(bool isDark) {
    final primaryCol = isDark ? AppColors.darkPrimary : AppColors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Text(
          'كيف تود بدء الاستخدام؟',
          textAlign: TextAlign.right,
          style: GoogleFonts.changa(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: isDark ? const Color(0xFFF8FAFC) : AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'اختر الطريقة التي تفضلها لبدء استخدام المنظومة، ثم اضغط «التالي» للمتابعة.',
          textAlign: TextAlign.right,
          style: GoogleFonts.alexandria(
            fontSize: 13.5,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 18),

        // Option 1: Quick Default Setup
        GestureDetector(
          onTap: () => setState(() => _setupMode = 'default'),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark
                  ? (_setupMode == 'default' ? const Color(0xFF1E3327) : AppColors.darkCard)
                  : (_setupMode == 'default' ? const Color(0xFFECFDF5) : Colors.white),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _setupMode == 'default' ? primaryCol : (isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
                width: _setupMode == 'default' ? 2.0 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: _setupMode == 'default'
                      ? primaryCol.withValues(alpha: isDark ? 0.25 : 0.15)
                      : Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primaryCol.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.bolt_rounded, color: primaryCol, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'الاستمرار بالإعدادات الافتراضية',
                            style: GoogleFonts.changa(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'بدء سريع ومباشر بأفضل الخيارات الموصى بها',
                            style: GoogleFonts.alexandria(
                              fontSize: 11.5,
                              color: isDark ? AppColors.darkMuted : AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _setupMode == 'default' ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      color: _setupMode == 'default' ? primaryCol : (isDark ? AppColors.darkMuted : Colors.grey),
                      size: 22,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'تطبيق الإعدادات القياسية والانتقال مباشرة للبدء في إدارة المجموعات والطلاب. يمكنك تعديل أي إعداد لاحقاً.',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    _buildFeaturePill('تشغيل مباشر', primaryCol, isDark),
                    _buildFeaturePill('إعدادات قياسية', primaryCol, isDark),
                  ],
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // Option 2: Detailed Customization
        GestureDetector(
          onTap: () => setState(() => _setupMode = 'custom'),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark
                  ? (_setupMode == 'custom' ? const Color(0xFF1E3327) : AppColors.darkCard)
                  : (_setupMode == 'custom' ? const Color(0xFFECFDF5) : Colors.white),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _setupMode == 'custom' ? primaryCol : (isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
                width: _setupMode == 'custom' ? 2.0 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: _setupMode == 'custom'
                      ? primaryCol.withValues(alpha: isDark ? 0.25 : 0.15)
                      : Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D7377).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.tune_rounded, color: Color(0xFF0D7377), size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'تخصيص الإعدادات بالتفصيل',
                            style: GoogleFonts.changa(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'ضبط المظهر وحجم الخط، الأمان، والصلاحيات',
                            style: GoogleFonts.alexandria(
                              fontSize: 11.5,
                              color: isDark ? AppColors.darkMuted : AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _setupMode == 'custom' ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      color: _setupMode == 'custom' ? primaryCol : (isDark ? AppColors.darkMuted : Colors.grey),
                      size: 22,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'المرور على خطوات التخصيص: اختيار المظهر (داكن/فاتح)، حجم الخط المناسب، وقفل PIN للأمان.',
                  style: GoogleFonts.alexandria(
                    fontSize: 12,
                    color: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    _buildFeaturePill('المظهر والخط', const Color(0xFF0D7377), isDark),
                    _buildFeaturePill('أمان PIN', const Color(0xFF0D7377), isDark),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFeaturePill(String text, Color color, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: GoogleFonts.alexandria(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white : color,
        ),
      ),
    );
  }

  // =============================================================
  // STEP 4: Theme Selection & Font Scale
  // =============================================================
  Widget _buildStep4ThemeAndFont(bool isDark) {
    final primaryCol = isDark ? AppColors.darkPrimary : AppColors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Text(
          'المظهر وحجم الخط',
          textAlign: TextAlign.right,
          style: GoogleFonts.changa(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: isDark ? const Color(0xFFF8FAFC) : AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'خصص مظهر التطبيق وحجم الخط المناسب لعينيك لتجربة استخدام مريحة.',
          textAlign: TextAlign.right,
          style: GoogleFonts.alexandria(
            fontSize: 13.5,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),

        // Theme Mode: Side-by-side Square Cards
        Row(
          children: [
            // Dark Mode Square Card
            Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _isDarkSelected = true;
                    _isExamModeSelected = false;
                  });
                  context.read<SettingsProvider>().setAppThemeMode('dark');
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF101915),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: (_isDarkSelected && !_isExamModeSelected) ? AppColors.darkPrimary : const Color(0xFF26362D),
                      width: (_isDarkSelected && !_isExamModeSelected) ? 2.2 : 1.0,
                    ),
                    boxShadow: [
                      if (_isDarkSelected && !_isExamModeSelected)
                        BoxShadow(
                          color: AppColors.darkPrimary.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF143526),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.dark_mode_rounded, color: AppColors.darkPrimary, size: 26),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'الوضع الداكن',
                        style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Icon(
                        (_isDarkSelected && !_isExamModeSelected) ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                        size: 20,
                        color: (_isDarkSelected && !_isExamModeSelected) ? AppColors.darkPrimary : Colors.white38,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Light Mode Square Card
            Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _isDarkSelected = false;
                    _isExamModeSelected = false;
                  });
                  context.read<SettingsProvider>().setAppThemeMode('light');
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: (!_isDarkSelected && !_isExamModeSelected) ? AppColors.primary : const Color(0xFFCBD5E1),
                      width: (!_isDarkSelected && !_isExamModeSelected) ? 2.2 : 1.0,
                    ),
                    boxShadow: [
                      if (!_isDarkSelected && !_isExamModeSelected)
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.light_mode_rounded, color: AppColors.primary, size: 26),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'الوضع الفاتح',
                        style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.ink),
                      ),
                      const SizedBox(height: 6),
                      Icon(
                        (!_isDarkSelected && !_isExamModeSelected) ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
                        size: 20,
                        color: (!_isDarkSelected && !_isExamModeSelected) ? AppColors.primary : Colors.grey,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Font Scale Selection Card with Slider
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: primaryCol.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.format_size_rounded, color: primaryCol, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'حجم الخط المفضل',
                          style: GoogleFonts.changa(fontSize: 14, fontWeight: FontWeight.bold, color: isDark ? Colors.white : AppColors.ink),
                        ),
                        Text(
                          'حرك المؤشر لاختيار حجم الخط المناسب',
                          style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: primaryCol.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _selectedFontScale <= 0.9
                          ? 'صغير'
                          : (_selectedFontScale <= 1.05
                              ? 'متوسط'
                              : (_selectedFontScale <= 1.18 ? 'كبير' : 'كبير جداً')),
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: primaryCol,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: primaryCol,
                  inactiveTrackColor: primaryCol.withValues(alpha: 0.2),
                  thumbColor: primaryCol,
                  overlayColor: primaryCol.withValues(alpha: 0.15),
                  trackHeight: 4,
                ),
                child: Slider(
                  value: _selectedFontScale,
                  min: 0.85,
                  max: 1.25,
                  divisions: 4,
                  onChanged: (val) {
                    setState(() => _selectedFontScale = val);
                    context.read<SettingsProvider>().setFontScale(val);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('أ-', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkMuted : AppColors.muted)),
                    Text('افتراضي', style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.muted)),
                    Text('أ+', style: GoogleFonts.alexandria(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkMuted : AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Bold Font Option Card
        GestureDetector(
          onTap: () {
            setState(() => _isBoldSelected = !_isBoldSelected);
            context.read<SettingsProvider>().setBoldFont(_isBoldSelected);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _isBoldSelected ? primaryCol : (isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
                width: _isBoldSelected ? 2.0 : 1.0,
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: primaryCol.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.format_bold_rounded, color: primaryCol, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'خط عريض مميز (Bold Font)',
                            style: GoogleFonts.changa(
                              fontSize: 14,
                              fontWeight: _isBoldSelected ? FontWeight.w900 : FontWeight.bold,
                              color: isDark ? Colors.white : AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'يجعل جميع نصوص التطبيق بارزة وعريضة وواضحة جداً',
                            style: GoogleFonts.alexandria(fontSize: 11, color: isDark ? AppColors.darkMuted : AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _isBoldSelected,
                      activeThumbColor: primaryCol,
                      onChanged: (val) {
                        setState(() => _isBoldSelected = val);
                        context.read<SettingsProvider>().setBoldFont(val);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Live Dynamic Preview Box
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: primaryCol.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: primaryCol.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.visibility_rounded, size: 16, color: primaryCol),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _isBoldSelected
                              ? 'معاينة: مرحباً بك يا أستاذنا في مساعد المعلم'
                              : 'معاينة: مرحباً بك يا أستاذنا في مساعد المعلم',
                          style: GoogleFonts.alexandria(
                            fontSize: 12.5 * _selectedFontScale,
                            fontWeight: _isBoldSelected ? FontWeight.w900 : FontWeight.w600,
                            color: isDark ? Colors.white : AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // =============================================================
  // STEP 5: App Security (PIN & Optional Security Question)
  // =============================================================
  Widget _buildStep5Security(bool isDark) {
    final primaryCol = isDark ? AppColors.darkPrimary : AppColors.primary;
    final cloud = _maybeWatch<CloudBackupProvider>(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Text(
          'أمان التطبيق وقفل الشاشة',
          textAlign: TextAlign.right,
          style: GoogleFonts.changa(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: isDark ? const Color(0xFFF8FAFC) : AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'احمِ بيانات الطلاب وسجلاتك برمز PIN سريع وبصمة الإصبع عند فتح التطبيق.',
          textAlign: TextAlign.right,
          style: GoogleFonts.alexandria(
            fontSize: 13.5,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Lock Switch
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: Icon(
                  _enableLock ? Icons.lock_rounded : Icons.lock_open_rounded,
                  color: primaryCol,
                  size: 26,
                ),
                title: Text(
                  'تفعيل قفل التطبيق',
                  style: GoogleFonts.changa(fontSize: 14.5, fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  _enableLock ? 'التطبيق محمي برمز PIN' : 'غير مفعل (دخول مباشر بدون قفل)',
                  style: GoogleFonts.alexandria(fontSize: 11.5, color: isDark ? AppColors.darkMuted : AppColors.muted),
                ),
                value: _enableLock,
                activeThumbColor: primaryCol,
                onChanged: (val) => setState(() => _enableLock = val),
              ),

              if (_enableLock) ...[
                const Divider(height: 20),
                const SizedBox(height: 4),

                // PIN input
                Text(
                  'أدخل رمز PIN (من 4 إلى 6 أرقام) *',
                  style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _pinController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  onChanged: (_) => setState(() {}),
                  style: GoogleFonts.changa(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 8,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    hintText: '••••',
                    hintStyle: GoogleFonts.changa(letterSpacing: 8, color: isDark ? AppColors.darkMuted : AppColors.muted),
                    counterText: '',
                    filled: true,
                    fillColor: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F2),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 12),

                // Confirm PIN input
                Text(
                  'تأكيد رمز PIN *',
                  style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _confirmPinController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 6,
                  onChanged: (_) => setState(() {}),
                  style: GoogleFonts.changa(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 8,
                    color: isDark ? Colors.white : Colors.black,
                  ),
                  textAlign: TextAlign.center,
                  decoration: InputDecoration(
                    hintText: '••••',
                    hintStyle: GoogleFonts.changa(letterSpacing: 8, color: isDark ? AppColors.darkMuted : AppColors.muted),
                    counterText: '',
                    filled: true,
                    fillColor: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F2),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                if (_enableLock && _pinController.text.trim().length >= 4 && _confirmPinController.text.isNotEmpty && _confirmPinController.text.trim() != _pinController.text.trim()) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.error_outline_rounded, size: 16, color: AppColors.red),
                      const SizedBox(width: 6),
                      Text(
                        'الرمزان غير متطابقين، يرجى إعادة التأكد',
                        style: GoogleFonts.alexandria(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.red),
                      ),
                    ],
                  ),
                ] else if (_enableLock && _pinController.text.trim().length >= 4 && _confirmPinController.text.trim() == _pinController.text.trim()) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.check_circle_outline_rounded, size: 16, color: Color(0xFF16A34A)),
                      const SizedBox(width: 6),
                      Text(
                        'تم تطابق رمز PIN بنجاح',
                        style: GoogleFonts.alexandria(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF16A34A)),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),

                // Biometrics toggle
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    Icons.fingerprint_rounded,
                    color: primaryCol,
                    size: 24,
                  ),
                  title: Text(
                    'فتح القفل ببصمة الإصبع أو الوجه',
                    style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  value: _enableBiometric,
                  activeThumbColor: primaryCol,
                  onChanged: (v) => setState(() => _enableBiometric = v),
                ),

                const Divider(height: 20),

                // Optional Security Question Toggle
                Row(
                  children: [
                    Icon(Icons.shield_outlined, color: primaryCol, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'إضافة سؤال أمان اختياري لاستعادة الرمز',
                        style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Checkbox(
                      value: _enableSecurityQuestion,
                      activeColor: primaryCol,
                      onChanged: (v) => setState(() => _enableSecurityQuestion = v ?? false),
                    ),
                  ],
                ),

                if (_enableSecurityQuestion) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkSurface : const Color(0xFFF8FAFA),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: primaryCol.withValues(alpha: 0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'سؤال الأمان:',
                          style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkMuted : AppColors.muted),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedSecurityQuestion,
                          isExpanded: true,
                          style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black),
                          dropdownColor: isDark ? AppColors.darkCard : Colors.white,
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1))),
                          ),
                          items: _presetSecurityQuestions.map((q) {
                            return DropdownMenuItem<String>(
                              value: q,
                              child: Text(q, overflow: TextOverflow.ellipsis),
                            );
                          }).toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _selectedSecurityQuestion = v);
                            }
                          },
                        ),
                        if (_selectedSecurityQuestion == 'سؤال مخصص...') ...[
                          const SizedBox(height: 8),
                          TextField(
                            controller: _customSecurityQuestionController,
                            style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black),
                            decoration: InputDecoration(
                              hintText: 'اكتب سؤال الأمان المخصص...',
                              hintStyle: GoogleFonts.alexandria(fontSize: 12, color: isDark ? AppColors.darkMuted : AppColors.muted),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Text(
                          'إجابة السؤال *:',
                          style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? AppColors.darkMuted : AppColors.muted),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _securityAnswerController,
                          style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black),
                          decoration: InputDecoration(
                            hintText: 'أدخل إجابة الأمان...',
                            hintStyle: GoogleFonts.alexandria(fontSize: 12, color: isDark ? AppColors.darkMuted : AppColors.muted),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        if (cloud != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkCard : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      cloud.isSignedIn
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_sync_rounded,
                      color: primaryCol,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'النسخ السحابي بحساب Google (اختياري)',
                        style: GoogleFonts.changa(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDark ? AppColors.darkText : AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (cloud.isSignedIn && cloud.account != null) ...[
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: primaryCol,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'حساب متصل: ${cloud.account!.email}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? AppColors.darkText : AppColors.ink,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed:
                            cloud.isBusy ? null : () => cloud.signOut(),
                        child: Text(
                          'تغيير',
                          style: GoogleFonts.alexandria(
                            fontSize: 12,
                            color: isDark
                                ? AppColors.darkMuted
                                : AppColors.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Text(
                    'اربط حساب Google لحفظ نسخة احتياطية مشفّرة من بياناتك على Drive مجاناً، أو اربطه لاحقاً من الإعدادات.',
                    style: GoogleFonts.alexandria(
                      fontSize: 12,
                      height: 1.5,
                      color: isDark ? AppColors.darkMuted : AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: cloud.isBusy
                          ? null
                          : () => _handleOnboardingCloudSignIn(cloud),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: primaryCol,
                        side: BorderSide(color: primaryCol),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: cloud.loadingAccount
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: primaryCol,
                              ),
                            )
                          : const Icon(Icons.login_rounded, size: 18),
                      label: Text(
                        'تسجيل الدخول بحساب Google',
                        style: GoogleFonts.alexandria(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  // =============================================================
  // STEP 6: Egypt Teachers WhatsApp Community (جروب معلمي مصر 🇪🇬)
  // =============================================================
  Widget _buildStep6EgyptCommunity(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(
          'جروب معلمي مصر على واتساب',
          textAlign: TextAlign.right,
          style: GoogleFonts.changa(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: isDark ? const Color(0xFFF8FAFC) : AppColors.ink,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'انضم لمجتمع المعلمين لتبادل الخبرات والمذكرات والدعم الفني المباشر.',
          textAlign: TextAlign.right,
          style: GoogleFonts.alexandria(
            fontSize: 13.5,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 32),

        // Airy layout without heavy card wrapping or neon glow
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF25D366).withValues(alpha: isDark ? 0.15 : 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.forum_rounded, size: 44, color: Color(0xFF25D366)),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'جروب معلمي مصر الرسمي',
            style: GoogleFonts.changa(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : AppColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            'ملتقى المعلمين للتطوير والمتابعة المستمرة',
            style: GoogleFonts.alexandria(
              fontSize: 12.5,
              color: isDark ? AppColors.darkMuted : AppColors.muted,
            ),
          ),
        ),
        const SizedBox(height: 28),

        _buildCommunityBenefitRow(Icons.bolt_rounded, 'تحديثات وميزات حصرية للتطبيق أولاً بأول', isDark),
        const SizedBox(height: 14),
        _buildCommunityBenefitRow(Icons.support_agent_rounded, 'دعم فني واستفسارات مباشرة ومجانية للمدرسين', isDark),
        const SizedBox(height: 14),
        _buildCommunityBenefitRow(Icons.auto_stories_rounded, 'تبادل أفكار ونماذج امتحانات مفيدة', isDark),
        const SizedBox(height: 32),

        // Join WhatsApp Button - Clean, professional & solid
        AppScaleButton(
          onTap: _openWhatsAppCommunity,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF25D366),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.chat_bubble_rounded, color: Color(0xFF02120B), size: 20),
                const SizedBox(width: 10),
                Text(
                  'انضمام للجروب عبر واتساب',
                  style: GoogleFonts.changa(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF02120B),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCommunityBenefitRow(IconData icon, String label, bool isDark) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xFF25D366)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.alexandria(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isDark ? AppColors.darkText : AppColors.ink,
            ),
          ),
        ),
      ],
    );
  }

  // =============================================================
  // STEP 7: App Permissions (صلاحيات التطبيق 🛡️)
  // =============================================================
  Widget _buildStep7Permissions(bool isDark) {
    final primaryCol = isDark ? AppColors.darkPrimary : AppColors.primary;
    final grantedCount = _permissionItems.where((i) => i.isGranted).length;
    final totalCount = _permissionItems.length;
    final allGranted = grantedCount == totalCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Text(
          'صلاحيات التطبيق',
          textAlign: TextAlign.right,
          style: GoogleFonts.changa(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: isDark ? const Color(0xFFF8FAFC) : AppColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'امنح التطبيق الصلاحيات الأساسية لضمان عمل التنبيهات الدقيقة، حفظ البيانات، وسهولة التواصل مع أولياء الأمور.',
          textAlign: TextAlign.right,
          style: GoogleFonts.alexandria(
            fontSize: 13.5,
            color: isDark ? AppColors.darkMuted : AppColors.muted,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 18),

        // Quick Grant All / Status Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: allGranted
                  ? const Color(0xFF16A34A).withValues(alpha: 0.4)
                  : (isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1)),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: (allGranted ? const Color(0xFF16A34A) : primaryCol).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  allGranted ? Icons.verified_rounded : Icons.security_rounded,
                  size: 22,
                  color: allGranted ? const Color(0xFF16A34A) : primaryCol,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      allGranted ? 'جميع الصلاحيات مفعلة بنجاح ✨' : 'تفعيل الصلاحيات المقترحة',
                      style: GoogleFonts.changa(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : AppColors.ink,
                      ),
                    ),
                    Text(
                      '${ArabicNumbers.convert(grantedCount)} من أصل ${ArabicNumbers.convert(totalCount)} صلاحيات مفعلة',
                      style: GoogleFonts.alexandria(
                        fontSize: 11.5,
                        color: isDark ? AppColors.darkMuted : AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (!allGranted)
                AppScaleButton(
                  onTap: _requestingAllPermissions ? null : _requestAllPermissions,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: primaryCol,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: _requestingAllPermissions
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            'تفعيل الكل',
                            style: GoogleFonts.changa(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isDark ? AppColors.darkBg : Colors.white,
                            ),
                          ),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // List of Individual Permissions (Simple, clean, non-intrusive)
        ..._permissionItems.map((item) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: item.isGranted
                      ? const Color(0xFF16A34A).withValues(alpha: 0.3)
                      : (isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: item.iconColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(item.icon, size: 20, color: item.iconColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: GoogleFonts.changa(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.description,
                          style: GoogleFonts.alexandria(
                            fontSize: 11,
                            color: isDark ? AppColors.darkMuted : AppColors.muted,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (item.isChecking)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (item.isGranted)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_rounded, size: 14, color: Color(0xFF16A34A)),
                          const SizedBox(width: 4),
                          Text(
                            'مفعلة',
                            style: GoogleFonts.alexandria(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF16A34A),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    AppScaleButton(
                      onTap: () => _requestSinglePermission(item),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isDark ? AppColors.darkBorder : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Text(
                          'تفعيل',
                          style: GoogleFonts.alexandria(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: primaryCol,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // =============================================================
  // UNIFIED BOTTOM NAVIGATION BAR
  // =============================================================
  Widget _buildUnifiedBottomBar(bool isDark) {
    final activeColor = isDark ? AppColors.darkPrimary : AppColors.primary;
    final isLastStep = _currentStep == _totalSteps;
    final isStep2Empty = _currentStep == 2 && _selectedSubjects.isEmpty;
    final isStep5PinInvalid = _currentStep == 5 &&
        _enableLock &&
        (_pinController.text.trim().length < 4 ||
            _confirmPinController.text.trim() != _pinController.text.trim());
    final isNextDisabled = isStep2Empty || isStep5PinInvalid;

    final buttonColor = isNextDisabled
        ? (isDark ? AppColors.darkSecondaryContainer : const Color(0xFFE2D9C0))
        : activeColor;
    final buttonTextColor = isNextDisabled
        ? (isDark ? AppColors.darkMuted : const Color(0x6002110C))
        : (isDark ? AppColors.darkOnPrimary : Colors.white);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Step Counter Text
          Text(
            'الخطوة ${ArabicNumbers.convert(_currentStep)} من ${ArabicNumbers.convert(_totalSteps)}',
            style: GoogleFonts.alexandria(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: isDark ? AppColors.darkMuted : AppColors.muted,
            ),
          ),

          // Action Button: "التالي" or "بدء استخدام التطبيق" (بدون سهم)
          AppScaleButton(
            onTap: isNextDisabled ? null : _nextStep,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
              decoration: BoxDecoration(
                color: buttonColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: isNextDisabled
                    ? null
                    : [
                        BoxShadow(
                          color: activeColor.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
              ),
              child: Text(
                isLastStep ? 'بدء استخدام التطبيق' : 'التالي',
                style: GoogleFonts.changa(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: buttonTextColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
