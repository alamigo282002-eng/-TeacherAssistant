class AppConstants {
  // DB
  static const String dbName = 'teacher_assistant.db';
  static const int dbVersion = 5;

  // Tables
  static const String tableGroups = 'groups';
  static const String tableStudents = 'students';
  static const String tableAttendance = 'attendance';
  static const String tableExams = 'exams';
  static const String tableExamResults = 'exam_results';
  static const String tablePayments = 'payments';
  static const String tablePaymentTransactions = 'payment_transactions';
  static const String tableNotes = 'notes';
  static const String tableAppLock = 'app_lock';
  static const String tableActivityLogs = 'activity_logs';
  static const String tableExpenses = 'expenses';
  static const String tableExpenseCategories = 'expense_categories';
  static const String tablePdfExams = 'pdf_exams';
  static const String tableTrash = 'trash';

  // Record Statuses
  static const String statusActive = 'نشط';
  static const String statusArchived = 'مؤرشف';
  static const String statusDeleted = 'محذوف';
  static const String statusSuspended = 'موقوف';

  // SharedPreferences keys
  static const String prefTeacherName = 'teacher_name';
  static const String prefTeacherPhone = 'teacher_phone';
  static const String prefMySubjects = 'my_subjects';
  static const String prefTeacherSpecialties = 'teacher_specialties'; // legacy alias
  static const String prefDarkMode = 'dark_mode';
  static const String prefOnboardingDone = 'onboarding_done';

  // Templates
  static const String prefTemplateAbsence = 'template_absence';
  static const String prefTemplatePayment = 'template_payment';
  static const String prefTemplateExam = 'template_exam';
  static const String prefTemplateCancelSession = 'template_cancel_session';
  static const String prefTemplateWelcome = 'template_welcome';
  static const String prefTemplateGeneralNote = 'template_general_note';
  static const String prefTemplatePaymentReceipt = 'template_payment_receipt';
  static const String prefTemplateDailyFollowup = 'template_daily_followup';
  static const String prefTemplateOnlineQuiz = 'template_online_quiz';

  // WhatsApp Community link
  static const String whatsappCommunityUrl = 'https://chat.whatsapp.com/ITAv0iCqzFhL7uPKBPznrh';

  // Gemini AI Exam Generation Key (injected via --dart-define or user/proxy)
  static const String prefGeminiApiKey = 'gemini_api_key';
  static const String defaultGeminiApiKey =
      String.fromEnvironment('GEMINI_API_KEY');
  static const String _extraGeminiApiKeys =
      String.fromEnvironment('GEMINI_API_KEYS');
  static List<String> get defaultGeminiApiKeys {
    final keys = <String>[
      if (defaultGeminiApiKey.isNotEmpty) defaultGeminiApiKey,
      for (final item in _extraGeminiApiKeys.split(','))
        if (item.trim().isNotEmpty && item.trim() != defaultGeminiApiKey)
          item.trim(),
    ];
    return List<String>.unmodifiable(keys);
  }

  // Exam Service Contact WhatsApp
  static const String examServiceWhatsAppNumber = '01068970415';

  // Developer & Support WhatsApp
  static const String developerWhatsAppNumber = '01068970415';

  // Privacy Policy URL (GitHub Pages hosted)
  static const String privacyPolicyUrl =
      'https://alamigo282002-eng.github.io/-TeacherAssistant/privacy-policy.html';

  // Google Sign-In & Drive AppData Cloud Backup (OAuth Client ID — public app identifier)
  static const String googleWebClientId =
      '110670671702-6tjlv4t1hl3j2vh2eakftff7c7606ift.apps.googleusercontent.com';
  static const String googleDriveAppDataScope =
      'https://www.googleapis.com/auth/drive.appdata';
  static const String prefCloudAccountEmail = 'cloud_account_email';
  static const String prefCloudLastBackupAt = 'cloud_last_backup_at';
  static const String prefCloudPromptDismissed = 'cloud_prompt_dismissed';

  // App Version & Release Info
  static const String appName = 'Tutorly';
  static const String appVersion = '1.0.0';
  static const String appBuildNumber = '1';
  static const String appVersionFull = 'v1.0.0 (Build 1)';

  // Default Teacher Subjects per §3
  static const List<String> defaultSubjects = [
    'اللغة العربية',
    'الرياضيات',
    'العلوم',
    'اللغة الإنجليزية',
    'الفيزياء',
    'الكيمياء',
    'الأحياء',
    'الدراسات الاجتماعية',
    'اللغة الفرنسية',
  ];
  static const List<String> defaultSpecialties = defaultSubjects;

  // Points
  static const int pointsForAttendance = 1;
  static const int pointsForHomework = 1;
  static const int pointsForExamPerfect = 5;
  static const int pointsForExamGood = 3;
  static const int pointsForExamPass = 1;

  // Level thresholds (for group stats from exams)
  static const double topThreshold = 0.75;    // >= 75% = متفوق
  static const double midThreshold = 0.50;    // >= 50% = متوسط
                                               // <  50% = ضعيف

  // WhatsApp URL prefix
  static const String whatsappUrl = 'https://wa.me/';
  static const String whatsappTextPrefix = '?text=';


  // Exam pass threshold
  static const double passThreshold = 0.50;

  // Animation durations
  static const Duration animFast = Duration(milliseconds: 200);
  static const Duration animNormal = Duration(milliseconds: 350);
  static const Duration animSlow = Duration(milliseconds: 500);
}

// Enums
enum LockType { pin, biometric, both }
enum ScheduleViewType { timeline, tabs }
enum ThemeModeApp { light, dark, system }
enum Gender { male, female }

enum GroupType { center, online, other }
extension GroupTypeExt on GroupType {
  String get label {
    switch (this) {
      case GroupType.center: return 'سنتر';
      case GroupType.online: return 'أونلاين';
      case GroupType.other: return 'أخرى';
    }
  }
  static GroupType fromLabel(String label) {
    switch (label) {
      case 'سنتر': return GroupType.center;
      case 'أونلاين': return GroupType.online;
      default: return GroupType.other;
    }
  }
}

enum GroupStatus { active, paused, ended }
extension GroupStatusExt on GroupStatus {
  String get label {
    switch (this) {
      case GroupStatus.active: return 'نشطة';
      case GroupStatus.paused: return 'متوقفة';
      case GroupStatus.ended: return 'منتهية';
    }
  }
  static GroupStatus fromLabel(String label) {
    switch (label) {
      case 'نشطة': return GroupStatus.active;
      case 'متوقفة': return GroupStatus.paused;
      case 'منتهية': return GroupStatus.ended;
      default: return GroupStatus.paused;
    }
  }
}

enum StudentStatus { active, archived, deleted }
extension StudentStatusExt on StudentStatus {
  String get label {
    switch (this) {
      case StudentStatus.active:
        return 'نشط';
      case StudentStatus.archived:
        return 'مؤرشف';
      case StudentStatus.deleted:
        return 'محذوف';
    }
  }

  static StudentStatus fromLabel(String label) {
    switch (label) {
      case 'نشط':
        return StudentStatus.active;
      case 'مؤرشف':
        return StudentStatus.archived;
      default:
        return StudentStatus.deleted;
    }
  }
}

enum AttendanceStatus {
  present('حاضر'),
  absent('غائب'),
  excused('تخطي'),
  cancelled('ملغاة');

  final String label;
  const AttendanceStatus(this.label);

  static AttendanceStatus fromLabel(String label) {
    switch (label) {
      case 'حاضر': return AttendanceStatus.present;
      case 'تخطي':
      case 'معذور': return AttendanceStatus.excused;
      case 'ملغاة': return AttendanceStatus.cancelled;
      default: return AttendanceStatus.absent;
    }
  }
}

extension AttendanceStatusExt on AttendanceStatus {
  static AttendanceStatus fromLabel(String label) => AttendanceStatus.fromLabel(label);
}

enum PaymentType {
  full('كامل'),
  partial('جزئي'),
  unpaid('لم يدفع');

  final String label;
  const PaymentType(this.label);

  static PaymentType fromLabel(String label) {
    switch (label) {
      case 'كامل': return PaymentType.full;
      case 'جزئي': return PaymentType.partial;
      default: return PaymentType.unpaid;
    }
  }
}

extension PaymentTypeExt on PaymentType {
  static PaymentType fromLabel(String label) => PaymentType.fromLabel(label);
}
