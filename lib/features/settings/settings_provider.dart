import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_icon_style.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_preset.dart';
import '../../data/database/database_helper.dart';
import '../../data/models/group_model.dart';
import '../../data/models/student_model.dart';

class SettingsProvider extends ChangeNotifier {
  late SharedPreferences _prefs;
  bool _initialized = false;

  String _teacherName = 'المعلم';
  String _teacherPhone = '';
  List<String> _mySubjects = [];
  String _appThemeMode = 'light'; // 'light', 'dark'
  String _themePreset = 'default';
  int? _customPrimaryValue;
  int? _customSecondaryValue;
  int? _customAccentValue;
  String _iconStyle = 'outlined';
  Map<String, String> _customIconOverrides = {};
  bool _darkMode = false;
  bool _onboardingDone = false;
  bool _developerMode = false;
  String _defaultContactMethod = 'ask'; // ask, student, parent
  String _defaultPaymentMode = 'monthly'; // monthly, per_session

  String _templateAbsence =
      'السلام عليكم، نود إبلاغكم بأن الطالب {student} غاب النهاردة عن حصة {group} بتاريخ {date}.';
  String _templatePayment =
      'السلام عليكم، نود تذكيركم بتسديد اشتراك شهر {month} للطالب {student}.';
  String _templateExam =
      'السلام عليكم، جاب {student} {mark} من {total} في اختبار {exam}.';
  String _templateCancelSession =
      'السلام عليكم ورحمة الله، نود إبلاغكم بإلغاء حصة {group} بتاريخ {date}. {compensation}';
  String _templateWelcome =
      'أهلاً بك يا {student} في مجموعة {group} مع الأستاذ {teacher}. نتمنى لك تفوقاً دائماً';
  String _templateGeneralNote =
      'السلام عليكم، رسالة هامة بخصوص الطالب {student}: {note}';
  String _templatePaymentReceipt =
      'السلام عليكم ورحمة الله وبركاته،\nتم استلام دفعة مالية قدرها {paid} ج.م لاشتراك شهر {month} للطالب: {student} (مجموعة: {group}).\nالمتبقي: {remaining} ج.م.\nشاكرين حسن تعاونكم معنا.';
  String _templateDailyFollowup =
      'السلام عليكم ورحمة الله وبركاته\nتقرير المتابعة اليومية للطالب: {student}\nالمجموعة: {group} ({date})\n\n• الحضور: {status}\n• الواجب: {homework}\n• التسميع: {recitation}\n• التفاعل: {participation}{exam}{note}\n\nمع تحيات الأستاذ {teacher}';
  String _templateOnlineQuiz =
      'اختبار إلكتروني: {quiz}\nالمجموعة: {group}\nالمدة: {duration} دقيقة\n\nرابط الاختبار:\n{link}\n\nيرجى الدخول وكتابة الاسم كما هو مسجل لدى المعلم.';
  bool _examMode = false;
  double _fontScale = 1.0; // 0.85, 1.0, 1.15, 1.25
  // خط التطبيق الرسمي مقفل على Alexandria (دليل الهوية البصرية 2026 — ص 05).
  // القيم الأخرى متاحة في الثيم للتوافق فقط ولا تُستخدم.
  String _fontFamily = 'alexandria';

  String get teacherName => _teacherName;
  String get teacherPhone => _teacherPhone;
  List<String> get mySubjects => _mySubjects;
  List<String> get teacherSpecialties =>
      _mySubjects; // alias for backwards compatibility
  bool get darkMode => effectiveDarkMode;
  double get fontScale => _fontScale;
  String get fontFamily => _fontFamily;
  bool get onboardingDone => _onboardingDone;
  bool get initialized => _initialized;
  bool get developerMode => _developerMode;
  String get defaultContactMethod => _defaultContactMethod;
  String get defaultPaymentMode => _defaultPaymentMode;
  bool get defaultContactMethodAsk => _defaultContactMethod == 'ask';

  String get templateAbsence => _templateAbsence;
  String get templatePayment => _templatePayment;
  String get templateExam => _templateExam;
  String get templateCancelSession => _templateCancelSession;
  String get templateWelcome => _templateWelcome;
  String get templateGeneralNote => _templateGeneralNote;
  String get templatePaymentReceipt => _templatePaymentReceipt;
  String get templateDailyFollowup => _templateDailyFollowup;
  String get templateOnlineQuiz => _templateOnlineQuiz;
  bool get examMode => _examMode;
  bool get isExamModeActive => _examMode;
  String get appThemeMode => _appThemeMode;
  AppThemeMode get appThemeModeEnum =>
      _appThemeMode == 'dark' ? AppThemeMode.dark : AppThemeMode.light;
  bool get isExtraMode => false;
  bool get isTealDarkMode => false;
  bool get effectiveDarkMode => _appThemeMode == 'dark';

  String get themePreset => _themePreset;
  ThemePresetModel get currentPresetModel =>
      ThemePresetModel.getById(_themePreset);
  Color? get customPrimaryColor =>
      _customPrimaryValue != null ? Color(_customPrimaryValue!) : null;
  Color? get customSecondaryColor =>
      _customSecondaryValue != null ? Color(_customSecondaryValue!) : null;
  Color? get customAccentColor =>
      _customAccentValue != null ? Color(_customAccentValue!) : null;
  String get iconStyle => _iconStyle;
  AppIconStyle get iconStyleEnum => AppIcons.parseStyle(_iconStyle);
  Map<String, String> get customIconOverrides => _customIconOverrides;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _teacherName = _prefs.getString(AppConstants.prefTeacherName) ?? 'المعلم';
    _teacherPhone = _prefs.getString(AppConstants.prefTeacherPhone) ?? '';

    // Load mySubjects from prefMySubjects or legacy prefTeacherSpecialties
    final storedSubjects =
        _prefs.getStringList(AppConstants.prefMySubjects) ??
        _prefs.getStringList(AppConstants.prefTeacherSpecialties);
    if (storedSubjects != null && storedSubjects.isNotEmpty) {
      _mySubjects = List.from(storedSubjects);
    } else {
      _mySubjects = List.from(AppConstants.defaultSubjects);
    }

    final savedThemeMode = _prefs.getString('app_theme_mode');
    if (savedThemeMode != null) {
      _appThemeMode = savedThemeMode == 'dark' ? 'dark' : 'light';
    } else {
      final legacyDark = _prefs.getBool(AppConstants.prefDarkMode) ?? false;
      _appThemeMode = legacyDark ? 'dark' : 'light';
    }
    _darkMode = effectiveDarkMode;
    _themePreset = _prefs.getString('theme_preset') ?? 'default';
    _customPrimaryValue = _prefs.getInt('custom_primary_color');
    _customSecondaryValue = _prefs.getInt('custom_secondary_color');
    _customAccentValue = _prefs.getInt('custom_accent_color');
    final savedIconStyle = _prefs.getString('icon_style');
    _iconStyle = savedIconStyle == 'filled' ? 'filled' : 'outlined';
    final overridesJson = _prefs.getString('custom_icon_overrides');
    if (overridesJson != null) {
      try {
        _customIconOverrides = Map<String, String>.from(
          jsonDecode(overridesJson) as Map,
        );
      } catch (_) {}
    }
    _onboardingDone = _prefs.getBool(AppConstants.prefOnboardingDone) ?? false;
    _developerMode = _prefs.getBool('developer_mode') ?? false;
    _defaultContactMethod = _prefs.getString('default_contact_method') ?? 'ask';
    _defaultPaymentMode = _prefs.getString('default_payment_mode') ?? 'monthly';
    _boldFont = _prefs.getBool('pref_bold_font') ?? false;
    final savedHomeStyle = _prefs.getString('home_design_style');
    const validStyles = ['modern', 'classic'];
    _homeDesignStyle = validStyles.contains(savedHomeStyle)
        ? savedHomeStyle!
        : 'modern';
    _examMode = _prefs.getBool('exam_mode') ?? false;
    final savedScale = _prefs.getDouble('font_scale') ?? 1.0;
    _fontScale = savedScale >= 1.1 ? 1.15 : (savedScale <= 0.96 ? 0.95 : 1.0);
    _fontFamily = 'alexandria';

    _templateAbsence =
        _prefs.getString(AppConstants.prefTemplateAbsence) ??
        'السلام عليكم، نود إبلاغكم بأن الطالب {student} غاب النهاردة عن حصة {group} بتاريخ {date}.';
    _templatePayment =
        _prefs.getString(AppConstants.prefTemplatePayment) ??
        'السلام عليكم، نود تذكيركم بتسديد اشتراك شهر {month} للطالب {student}.';
    _templateExam =
        _prefs.getString(AppConstants.prefTemplateExam) ??
        'السلام عليكم، جاب {student} {mark} من {total} في اختبار {exam}.';
    _templateCancelSession =
        _prefs.getString('template_cancel_session') ??
        'السلام عليكم ورحمة الله، نود إبلاغكم بإلغاء حصة {group} بتاريخ {date}. {compensation}';
    _templateWelcome =
        _prefs.getString('template_welcome') ??
        'أهلاً بك يا {student} في مجموعة {group} مع الأستاذ {teacher}. نتمنى لك تفوقاً دائماً';
    _templateGeneralNote =
        _prefs.getString('template_general_note') ??
        'السلام عليكم، رسالة هامة بخصوص الطالب {student}: {note}';
    _templatePaymentReceipt =
        _prefs.getString(AppConstants.prefTemplatePaymentReceipt) ??
        'السلام عليكم ورحمة الله وبركاته،\nتم استلام دفعة مالية قدرها {paid} ج.م لاشتراك شهر {month} للطالب: {student} (مجموعة: {group}).\nالمتبقي: {remaining} ج.م.\nشاكرين حسن تعاونكم معنا.';
    _templateDailyFollowup =
        _prefs.getString(AppConstants.prefTemplateDailyFollowup) ??
        'السلام عليكم ورحمة الله وبركاته\nتقرير المتابعة اليومية للطالب: {student}\nالمجموعة: {group} ({date})\n\n• الحضور: {status}\n• الواجب: {homework}\n• التسميع: {recitation}\n• التفاعل: {participation}{exam}{note}\n\nمع تحيات الأستاذ {teacher}';
    _templateOnlineQuiz =
        _prefs.getString(AppConstants.prefTemplateOnlineQuiz) ??
        'اختبار إلكتروني: {quiz}\nالمجموعة: {group}\nالمدة: {duration} دقيقة\n\nرابط الاختبار:\n{link}\n\nيرجى الدخول وكتابة الاسم كما هو مسجل لدى المعلم.';
    _showSessionQuotaBadge = _prefs.getBool('show_session_quota_badge') ?? true;
    _groupFormStyle = _prefs.getString('group_form_style') ?? 'compact';
    _studentFormStyle = _prefs.getString('student_form_style') ?? 'compact';
    _homeHeaderTheme = _prefs.getString('home_header_theme') ?? 'emerald';
    _homeHeaderPattern = _prefs.getString('home_header_pattern') ?? 'dots';
    _geminiApiKey =
        _prefs.getString(AppConstants.prefGeminiApiKey) ??
        AppConstants.defaultGeminiApiKey;
    _pdfExamIncludeExplanation =
        _prefs.getBool('pdf_exam_include_explanation') ?? false;

    _initialized = true;
    notifyListeners();
  }

  bool _showSessionQuotaBadge = true;
  bool get showSessionQuotaBadge => _showSessionQuotaBadge;

  Future<void> setShowSessionQuotaBadge(bool value) async {
    _showSessionQuotaBadge = value;
    await _prefs.setBool('show_session_quota_badge', value);
    notifyListeners();
  }

  String _groupFormStyle = 'compact'; // 'compact' | 'classic'
  String get groupFormStyle => _groupFormStyle;

  Future<void> setGroupFormStyle(String style) async {
    _groupFormStyle = style;
    await _prefs.setString('group_form_style', style);
    notifyListeners();
  }

  String _studentFormStyle = 'compact'; // 'compact' | 'classic'
  String get studentFormStyle => _studentFormStyle;

  Future<void> setStudentFormStyle(String style) async {
    _studentFormStyle = style;
    await _prefs.setString('student_form_style', style);
    notifyListeners();
  }

  String _homeDesignStyle = 'modern';
  String get homeDesignStyle => _homeDesignStyle;

  Future<void> setHomeDesignStyle(String style) async {
    _homeDesignStyle = style;
    await _prefs.setString('home_design_style', style);
    notifyListeners();
  }

  String _homeHeaderTheme = 'emerald';
  String get homeHeaderTheme => _homeHeaderTheme;

  String _homeHeaderPattern = 'dots';
  String get homeHeaderPattern => _homeHeaderPattern;

  Future<void> setHomeHeaderTheme(String theme) async {
    _homeHeaderTheme = theme;
    await _prefs.setString('home_header_theme', theme);
    notifyListeners();
  }

  Future<void> setHomeHeaderPattern(String pattern) async {
    _homeHeaderPattern = pattern;
    await _prefs.setString('home_header_pattern', pattern);
    notifyListeners();
  }

  String _geminiApiKey = AppConstants.defaultGeminiApiKey;
  String get geminiApiKey => _geminiApiKey;

  int get pdfPrimaryColor => 0xFF1F3A5F;

  Future<void> setGeminiApiKey(String key) async {
    _geminiApiKey = key.trim();
    await _prefs.setString(AppConstants.prefGeminiApiKey, _geminiApiKey);
    notifyListeners();
  }

  bool _pdfExamIncludeExplanation = false;
  bool get pdfExamIncludeExplanation => _pdfExamIncludeExplanation;

  Future<void> setPdfExamIncludeExplanation(bool value) async {
    _pdfExamIncludeExplanation = value;
    await _prefs.setBool('pdf_exam_include_explanation', value);
    notifyListeners();
  }

  Future<void> setFontScale(double val) async {
    _fontScale = val >= 1.1 ? 1.15 : (val <= 0.96 ? 0.95 : 1.0);
    await _prefs.setDouble('font_scale', _fontScale);
    notifyListeners();
  }

  Future<void> setAppThemeMode(String mode) async {
    _appThemeMode = mode == 'dark' ? 'dark' : 'light';
    _darkMode = effectiveDarkMode;
    await _prefs.setString('app_theme_mode', _appThemeMode);
    await _prefs.setBool(AppConstants.prefDarkMode, _darkMode);
    notifyListeners();
  }

  Future<void> setDarkMode(bool val) async {
    await setAppThemeMode(val ? 'dark' : 'light');
  }

  Future<void> toggleDarkMode() async {
    await setDarkMode(!darkMode);
  }

  Future<void> setPrimaryColor(Color color) async {
    _customPrimaryValue = color.toARGB32();
    await _prefs.setInt('custom_primary_color', _customPrimaryValue!);
    notifyListeners();
  }

  Future<void> setThemePreset(String preset) async {
    _themePreset = preset;
    await _prefs.setString('theme_preset', preset);
    notifyListeners();
  }

  Future<void> setCustomColors({
    Color? primary,
    Color? secondary,
    Color? accent,
  }) async {
    if (primary != null) {
      _customPrimaryValue = primary.toARGB32();
      await _prefs.setInt('custom_primary_color', _customPrimaryValue!);
    }
    if (secondary != null) {
      _customSecondaryValue = secondary.toARGB32();
      await _prefs.setInt('custom_secondary_color', _customSecondaryValue!);
    }
    if (accent != null) {
      _customAccentValue = accent.toARGB32();
      await _prefs.setInt('custom_accent_color', _customAccentValue!);
    }
    notifyListeners();
  }

  Future<void> setIconStyle(String style) async {
    _iconStyle = style == 'filled' ? 'filled' : 'outlined';
    await _prefs.setString('icon_style', _iconStyle);
    notifyListeners();
  }

  Future<void> setIconOverride(String iconKey, String iconId) async {
    _customIconOverrides[iconKey] = iconId;
    await _prefs.setString(
      'custom_icon_overrides',
      jsonEncode(_customIconOverrides),
    );
    notifyListeners();
  }

  Future<void> resetIcons() async {
    _iconStyle = 'outlined';
    _customIconOverrides.clear();
    await _prefs.setString('icon_style', 'outlined');
    await _prefs.remove('custom_icon_overrides');
    notifyListeners();
  }

  Future<void> resetTheme() async {
    _themePreset = 'default';
    _customPrimaryValue = null;
    _customSecondaryValue = null;
    _customAccentValue = null;
    _appThemeMode = 'light';
    _darkMode = false;
    await _prefs.remove('theme_preset');
    await _prefs.remove('custom_primary_color');
    await _prefs.remove('custom_secondary_color');
    await _prefs.remove('custom_accent_color');
    await _prefs.setString('app_theme_mode', 'light');
    await _prefs.setBool(AppConstants.prefDarkMode, false);
    notifyListeners();
  }

  bool get isLargeFont => _fontScale >= 1.1;
  String get fontScaleLabel => isLargeFont ? 'كبير' : 'عادي';

  Future<void> resetFontSettings() async {
    _fontScale = 1.0;
    _boldFont = false;
    _fontFamily = 'alexandria';
    await _prefs.setDouble('font_scale', 1.0);
    await _prefs.setBool('pref_bold_font', false);
    await _prefs.setString('pref_font_family', 'alexandria');
    notifyListeners();
  }

  Future<void> setFontFamily([String? family]) async {
    _fontFamily = 'alexandria';
    await _prefs.setString('pref_font_family', 'alexandria');
    notifyListeners();
  }

  static String getFontFamilyDisplayName([String? family]) {
    return 'الإسكندرية (الافتراضي)';
  }

  Future<void> resetAllPreferences() async {
    await _prefs.clear();
    await init();
  }

  bool _boldFont = false;
  bool get boldFont => _boldFont;

  Future<void> setBoldFont(bool val) async {
    _boldFont = val;
    await _prefs.setBool('pref_bold_font', val);
    notifyListeners();
  }

  Future<void> setTeacherName(String name) async {
    _teacherName = name;
    await _prefs.setString(AppConstants.prefTeacherName, name);
    notifyListeners();
  }

  Future<void> setTeacherPhone(String phone) async {
    _teacherPhone = phone;
    await _prefs.setString(AppConstants.prefTeacherPhone, phone);
    notifyListeners();
  }

  Future<void> setMySubjects(List<String> subjects) async {
    _mySubjects = List.from(subjects);
    await _prefs.setStringList(AppConstants.prefMySubjects, subjects);
    await _prefs.setStringList(AppConstants.prefTeacherSpecialties, subjects);
    notifyListeners();
  }

  Future<void> setTeacherSpecialties(List<String> specialties) async {
    await setMySubjects(specialties);
  }

  Future<void> addSubject(String subject) async {
    final trimmed = subject.trim();
    if (trimmed.isEmpty || _mySubjects.contains(trimmed)) return;
    _mySubjects.add(trimmed);
    await _prefs.setStringList(AppConstants.prefMySubjects, _mySubjects);
    await _prefs.setStringList(
      AppConstants.prefTeacherSpecialties,
      _mySubjects,
    );
    notifyListeners();
  }

  Future<void> removeSubject(String subject) async {
    _mySubjects.remove(subject);
    await _prefs.setStringList(AppConstants.prefMySubjects, _mySubjects);
    await _prefs.setStringList(
      AppConstants.prefTeacherSpecialties,
      _mySubjects,
    );
    notifyListeners();
  }

  Future<void> toggleSubject(String subject) async {
    final trimmed = subject.trim();
    if (trimmed.isEmpty) return;
    if (_mySubjects.contains(trimmed)) {
      _mySubjects.remove(trimmed);
    } else {
      _mySubjects.add(trimmed);
    }
    await _prefs.setStringList(AppConstants.prefMySubjects, _mySubjects);
    await _prefs.setStringList(
      AppConstants.prefTeacherSpecialties,
      _mySubjects,
    );
    notifyListeners();
  }

  void toggleDeveloperMode() {
    _developerMode = !_developerMode;
    _prefs.setBool('developer_mode', _developerMode);
    notifyListeners();
  }

  Future<void> setDefaultContactMethod(String method) async {
    _defaultContactMethod = method;
    await _prefs.setString('default_contact_method', method);
    notifyListeners();
  }

  Future<void> setDefaultPaymentMode(String mode) async {
    _defaultPaymentMode = mode;
    await _prefs.setString('default_payment_mode', mode);
    notifyListeners();
  }

  Future<void> setTemplateAbsence(String value) async {
    _templateAbsence = value;
    await _prefs.setString(AppConstants.prefTemplateAbsence, value);
    notifyListeners();
  }

  Future<void> setTemplatePayment(String value) async {
    _templatePayment = value;
    await _prefs.setString(AppConstants.prefTemplatePayment, value);
    notifyListeners();
  }

  Future<void> setTemplateExam(String value) async {
    _templateExam = value;
    await _prefs.setString(AppConstants.prefTemplateExam, value);
    notifyListeners();
  }

  Future<void> setTemplateCancelSession(String value) async {
    _templateCancelSession = value;
    await _prefs.setString('template_cancel_session', value);
    notifyListeners();
  }

  Future<void> setTemplateWelcome(String value) async {
    _templateWelcome = value;
    await _prefs.setString('template_welcome', value);
    notifyListeners();
  }

  Future<void> setTemplateGeneralNote(String value) async {
    _templateGeneralNote = value;
    await _prefs.setString('template_general_note', value);
    notifyListeners();
  }

  Future<void> setTemplatePaymentReceipt(String value) async {
    _templatePaymentReceipt = value;
    await _prefs.setString(AppConstants.prefTemplatePaymentReceipt, value);
    notifyListeners();
  }

  Future<void> setTemplateDailyFollowup(String value) async {
    _templateDailyFollowup = value;
    await _prefs.setString(AppConstants.prefTemplateDailyFollowup, value);
    notifyListeners();
  }

  Future<void> setTemplateOnlineQuiz(String value) async {
    _templateOnlineQuiz = value;
    await _prefs.setString(AppConstants.prefTemplateOnlineQuiz, value);
    notifyListeners();
  }

  Future<void> seedDemoData() async {
    final db = DatabaseHelper();
    // Add 2 demo groups
    final g1 = GroupModel(
      id: 'demo-g1',
      name: 'مجموعة العباقرة (فيزياء)',
      type: GroupType.center,
      subject: 'الفيزياء',
      days: const [
        GroupDay(day: 'السبت', time: '17:00'),
        GroupDay(day: 'الثلاثاء', time: '17:00'),
      ],
      monthlyPrice: 200,
      whatsappLink: 'https://chat.whatsapp.com/demo1',
      status: GroupStatus.active,
      createdAt: DateTime.now(),
    );
    final g2 = GroupModel(
      id: 'demo-g2',
      name: 'أوائل الثانوية (رياضيات)',
      type: GroupType.online,
      subject: 'الرياضيات',
      days: const [
        GroupDay(day: 'الأحد', time: '19:00'),
        GroupDay(day: 'الأربعاء', time: '19:00'),
      ],
      monthlyPrice: 180,
      whatsappLink: 'https://chat.whatsapp.com/demo2',
      status: GroupStatus.active,
      createdAt: DateTime.now(),
    );
    await db.insert(AppConstants.tableGroups, g1.toMap());
    await db.insert(AppConstants.tableGroups, g2.toMap());

    // Add 6 demo students
    final names = [
      'أحمد محمد إبراهيم',
      'سارة محمود علي',
      'يوسف كريم طارق',
      'مريم خالد حسن',
      'عمر عبد الرحمن',
      'نور الدين مصطفى',
    ];
    for (int i = 0; i < names.length; i++) {
      final s = StudentModel(
        id: 'demo-s$i',
        name: names[i],
        phone: '010${12345670 + i}',
        parentPhone: '011${98765430 + i}',
        level: 7 + (i % 3),
        groupId: i < 3 ? 'demo-g1' : 'demo-g2',
        points: 40 + (i * 15),
        discountType: i == 1 ? 'exempt' : (i == 2 ? 'fixed' : 'none'),
        discountAmount: i == 2 ? 50 : 0,
        discountReason: i == 1
            ? 'إعفاء كامل (حالة خاصة)'
            : (i == 2 ? 'خصم أخوة' : ''),
        createdAt: DateTime.now(),
      );
      await db.insert(AppConstants.tableStudents, s.toMap());
    }
  }

  Future<void> saveProfile({
    required String name,
    String phone = '',
    required List<String> subjects,
  }) async {
    _teacherName = name;
    _teacherPhone = phone;
    _mySubjects = List.from(subjects);
    await _prefs.setString(AppConstants.prefTeacherName, name);
    await _prefs.setString(AppConstants.prefTeacherPhone, phone);
    await _prefs.setStringList(AppConstants.prefMySubjects, subjects);
    await _prefs.setStringList(AppConstants.prefTeacherSpecialties, subjects);
    notifyListeners();
  }

  Future<void> setOnboardingDone(bool val) async {
    _onboardingDone = val;
    await _prefs.setBool(AppConstants.prefOnboardingDone, val);
    notifyListeners();
  }

  Future<void> completeOnboarding({
    required String name,
    String phone = '',
    required List<String> subjects,
  }) async {
    await saveProfile(name: name, phone: phone, subjects: subjects);
    await setOnboardingDone(true);
  }
}
