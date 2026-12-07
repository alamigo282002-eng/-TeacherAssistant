import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../database/database_helper.dart';

/// ملخص عددي لمحتويات النسخة الاحتياطية أو قاعدة البيانات الحالية.
class BackupSummary {
  final int groups;
  final int students;
  final int attendance;
  final int exams;
  final int examResults;
  final int payments;
  final int paymentTransactions;
  final int notes;
  final int expenses;
  final int expenseCategories;
  final int pdfExams;
  final int trash;
  final int activityLogs;
  final int onlineQuizDrafts;

  const BackupSummary({
    required this.groups,
    required this.students,
    required this.attendance,
    required this.exams,
    required this.examResults,
    required this.payments,
    required this.paymentTransactions,
    required this.notes,
    required this.expenses,
    required this.expenseCategories,
    required this.pdfExams,
    required this.trash,
    required this.activityLogs,
    required this.onlineQuizDrafts,
  });

  int get totalRecords =>
      groups +
      students +
      attendance +
      exams +
      examResults +
      payments +
      paymentTransactions +
      notes +
      expenses +
      expenseCategories +
      pdfExams +
      trash +
      activityLogs;

  factory BackupSummary.fromCounts({
    required Map<String, int> counts,
    required int onlineQuizDrafts,
  }) {
    int countOf(String table) => counts[table] ?? 0;

    return BackupSummary(
      groups: countOf(AppConstants.tableGroups),
      students: countOf(AppConstants.tableStudents),
      attendance: countOf(AppConstants.tableAttendance),
      exams: countOf(AppConstants.tableExams),
      examResults: countOf(AppConstants.tableExamResults),
      payments: countOf(AppConstants.tablePayments),
      paymentTransactions: countOf(AppConstants.tablePaymentTransactions),
      notes: countOf(AppConstants.tableNotes),
      expenses: countOf(AppConstants.tableExpenses),
      expenseCategories: countOf(AppConstants.tableExpenseCategories),
      pdfExams: countOf(AppConstants.tablePdfExams),
      trash: countOf(AppConstants.tableTrash),
      activityLogs: countOf(AppConstants.tableActivityLogs),
      onlineQuizDrafts: onlineQuizDrafts,
    );
  }

  factory BackupSummary.fromTablesAndPrefs({
    required Map<String, List<Map<String, dynamic>>> tables,
    required Map<String, dynamic> preferences,
  }) {
    final counts = <String, int>{
      for (final entry in tables.entries) entry.key: entry.value.length,
    };

    int draftsCount = 0;
    final rawDrafts = preferences[BackupRepository.onlineQuizDraftsPrefsKey];
    if (rawDrafts is String && rawDrafts.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawDrafts);
        if (decoded is List) {
          draftsCount = decoded.length;
        }
      } catch (_) {}
    }

    return BackupSummary.fromCounts(
      counts: counts,
      onlineQuizDrafts: draftsCount,
    );
  }

  Map<String, dynamic> toMap() => {
        'groups': groups,
        'students': students,
        'attendance': attendance,
        'exams': exams,
        'examResults': examResults,
        'payments': payments,
        'paymentTransactions': paymentTransactions,
        'notes': notes,
        'expenses': expenses,
        'expenseCategories': expenseCategories,
        'pdfExams': pdfExams,
        'trash': trash,
        'activityLogs': activityLogs,
        'onlineQuizDrafts': onlineQuizDrafts,
      };
}

/// لقطة نسخة احتياطية كاملة قبل التشفير أو بعد فك التشفير والتحقق.
class BackupSnapshot {
  final String format;
  final String appVersion;
  final int dbVersion;
  final DateTime createdAt;
  final BackupSummary summary;
  final Map<String, List<Map<String, dynamic>>> tables;
  final Map<String, dynamic> preferences;

  const BackupSnapshot({
    required this.format,
    required this.appVersion,
    required this.dbVersion,
    required this.createdAt,
    required this.summary,
    required this.tables,
    required this.preferences,
  });

  Map<String, dynamic> toJsonMap() => {
        'format': format,
        'appVersion': appVersion,
        'dbVersion': dbVersion,
        'createdAt': createdAt.toIso8601String(),
        'summary': summary.toMap(),
        'tables': tables,
        'preferences': preferences,
      };
}

/// مستودع إنشاء لقطات النسخ الاحتياطي واستعادتها من SQLite + SharedPreferences.
///
/// يلتزم بقواعد المعمارية والأمان:
/// - يصدّر جميع جداول المستخدم الـ 13 (باستثناء `app_lock`).
/// - يصدّر ويستعيد فقط مفاتيح `SharedPreferences` المسموح بها (بما فيها مسودات الكويز
///   الأونلاين وقوالب الواتساب وتخصيص المظهر وملف المعلم).
/// - لا يلمس مفاتيح القفل `app_lock_*` أو مفتاح `gemini_api_key` أو وضع المطور.
class BackupRepository {
  static const String currentFormat = 'tutorly_backup_v1';
  static const String onlineQuizDraftsPrefsKey = 'online_quiz_drafts_v1';
  static const String lastBackupAtPrefsKey = 'last_backup_at';
  static const String lastRestoredAtPrefsKey = 'last_backup_restored_at';
  static const String todayNotePrefix = 'today_note_';

  static const Set<String> includedPreferenceKeys = <String>{
    // ملف المعلم والإعداد الأولي
    AppConstants.prefTeacherName,
    AppConstants.prefTeacherPhone,
    AppConstants.prefMySubjects,
    AppConstants.prefTeacherSpecialties,
    AppConstants.prefOnboardingDone,
    // المظهر والخط والأيقونات
    'app_theme_mode',
    AppConstants.prefDarkMode,
    'theme_preset',
    'custom_primary_color',
    'custom_secondary_color',
    'custom_accent_color',
    'icon_style',
    'custom_icon_overrides',
    'pref_bold_font',
    'font_scale',
    'pref_font_family',
    'home_design_style',
    'home_header_theme',
    'home_header_pattern',
    'group_form_style',
    'student_form_style',
    // تفضيلات العمل وقوالب واتساب
    'default_contact_method',
    'default_payment_mode',
    'show_session_quota_badge',
    'exam_mode',
    'pdf_exam_include_explanation',
    AppConstants.prefTemplateAbsence,
    AppConstants.prefTemplatePayment,
    AppConstants.prefTemplateExam,
    AppConstants.prefTemplateCancelSession,
    AppConstants.prefTemplateWelcome,
    AppConstants.prefTemplateGeneralNote,
    AppConstants.prefTemplatePaymentReceipt,
    AppConstants.prefTemplateDailyFollowup,
    AppConstants.prefTemplateOnlineQuiz,
    // مسودات وروابط الاختبارات الأونلاين + آخر اختيارات معالج PDF
    onlineQuizDraftsPrefsKey,
    'pref_pdf_exam_last_subject',
    'pref_pdf_exam_custom_subject',
    'pref_pdf_exam_last_grade',
    'pref_pdf_exam_custom_grade',
  };

  final DatabaseHelper _dbHelper;

  BackupRepository({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper();

  /// جمع ملخص البيانات الحالية بكفاءة (COUNT) لعرضه في شاشة النسخ الاحتياطي.
  Future<BackupSummary> getCurrentSummary() async {
    final counts = await _dbHelper.getBackupTableCounts();
    final prefs = await SharedPreferences.getInstance();
    int draftsCount = 0;
    final rawDrafts = prefs.getString(onlineQuizDraftsPrefsKey);
    if (rawDrafts != null && rawDrafts.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawDrafts);
        if (decoded is List) {
          draftsCount = decoded.length;
        }
      } catch (_) {}
    }
    return BackupSummary.fromCounts(
      counts: counts,
      onlineQuizDrafts: draftsCount,
    );
  }

  /// إنشاء لقطة كاملة متسقة من SQLite وSharedPreferences.
  Future<BackupSnapshot> createSnapshot({DateTime? now}) async {
    final tables = await _dbHelper.exportAll();
    final prefs = await SharedPreferences.getInstance();
    final exportedPrefs = _collectExportedPreferences(prefs);

    final summary = BackupSummary.fromTablesAndPrefs(
      tables: tables,
      preferences: exportedPrefs,
    );

    return BackupSnapshot(
      format: currentFormat,
      appVersion: AppConstants.appVersion,
      dbVersion: AppConstants.dbVersion,
      createdAt: now ?? DateTime.now().toUtc(),
      summary: summary,
      tables: tables,
      preferences: exportedPrefs,
    );
  }

  /// تحليل والتحقق الصارم من بنية بيانات النسخة الاحتياطية بعد فك التشفير.
  BackupSnapshot parseAndValidateSnapshot(Map<String, dynamic> raw) {
    final format = raw['format'];
    if (format != currentFormat) {
      throw const FormatException('صيغة النسخة الاحتياطية غير معروفة أو غير مدعومة');
    }

    final dbVersion = raw['dbVersion'];
    if (dbVersion is! int || dbVersion < 1 || dbVersion > AppConstants.dbVersion) {
      throw const FormatException(
        'إصدار قاعدة البيانات في النسخة الاحتياطية أحدث من هذا التطبيق؛ يرجى تحديث التطبيق أولاً',
      );
    }

    final rawTables = raw['tables'];
    if (rawTables is! Map) {
      throw const FormatException('بيانات الجداول مفقودة أو تالفة في النسخة الاحتياطية');
    }

    final parsedTables = <String, List<Map<String, dynamic>>>{};
    for (final tableName in DatabaseHelper.backupTableInsertOrder) {
      final tableEntries = rawTables[tableName];
      if (tableEntries == null) {
        parsedTables[tableName] = const <Map<String, dynamic>>[];
        continue;
      }
      if (tableEntries is! List) {
        throw FormatException('بيانات جدول $tableName غير صالحة');
      }
      final rows = <Map<String, dynamic>>[];
      for (final entry in tableEntries) {
        if (entry is! Map) {
          throw FormatException('أحد صفوف جدول $tableName غير صالح');
        }
        rows.add(Map<String, dynamic>.from(entry));
      }
      parsedTables[tableName] = rows;
    }

    final rawPrefs = raw['preferences'];
    final parsedPrefs = <String, dynamic>{};
    if (rawPrefs is Map) {
      for (final entry in rawPrefs.entries) {
        final key = entry.key.toString();
        if (_isManagedPreferenceKey(key)) {
          parsedPrefs[key] = entry.value;
        }
      }
    }

    DateTime createdAt;
    try {
      createdAt = DateTime.parse(raw['createdAt'] as String);
    } catch (_) {
      createdAt = DateTime.now().toUtc();
    }

    final summary = BackupSummary.fromTablesAndPrefs(
      tables: parsedTables,
      preferences: parsedPrefs,
    );

    return BackupSnapshot(
      format: currentFormat,
      appVersion: (raw['appVersion'] as String?) ?? AppConstants.appVersion,
      dbVersion: dbVersion,
      createdAt: createdAt,
      summary: summary,
      tables: parsedTables,
      preferences: parsedPrefs,
    );
  }

  /// استعادة ذرية كاملة: تُكتب قاعدة البيانات أولًا داخل Transaction، ولا تُطبَّق
  /// الإعدادات إلا بعد نجاح حفظ قاعدة البيانات بالكامل.
  Future<BackupSummary> restoreSnapshot(BackupSnapshot snapshot) async {
    await _dbHelper.importAll(snapshot.tables);

    final prefs = await SharedPreferences.getInstance();
    await _applyRestoredPreferences(prefs, snapshot.preferences);
    await prefs.setString(
      lastRestoredAtPrefsKey,
      DateTime.now().toUtc().toIso8601String(),
    );

    return snapshot.summary;
  }

  Future<DateTime?> getLastBackupAt() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(lastBackupAtPrefsKey);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> markLastBackupAt([DateTime? timestamp]) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      lastBackupAtPrefsKey,
      (timestamp ?? DateTime.now().toUtc()).toIso8601String(),
    );
  }

  static bool _isManagedPreferenceKey(String key) {
    return includedPreferenceKeys.contains(key) ||
        key.startsWith(todayNotePrefix);
  }

  Map<String, dynamic> _collectExportedPreferences(SharedPreferences prefs) {
    final exported = <String, dynamic>{};
    for (final key in prefs.getKeys()) {
      if (!_isManagedPreferenceKey(key)) continue;
      final value = prefs.get(key);
      if (value is String ||
          value is bool ||
          value is int ||
          value is double ||
          value is List<String>) {
        exported[key] = value;
      } else if (value is List) {
        exported[key] = value.map((e) => e.toString()).toList();
      }
    }
    return exported;
  }

  Future<void> _applyRestoredPreferences(
    SharedPreferences prefs,
    Map<String, dynamic> restoredPrefs,
  ) async {
    // 1. مسح المفاتيح المدارة غير الموجودة في النسخة المستعادة مع حماية app_lock وgemini_api_key
    for (final existingKey in prefs.getKeys().toList()) {
      if (_isManagedPreferenceKey(existingKey) &&
          !restoredPrefs.containsKey(existingKey)) {
        await prefs.remove(existingKey);
      }
    }

    // 2. كتابة قيم الإعدادات المستعادة بأنواعها الدقيقة
    for (final entry in restoredPrefs.entries) {
      final key = entry.key;
      final val = entry.value;
      if (!_isManagedPreferenceKey(key)) continue;

      if (val is bool) {
        await prefs.setBool(key, val);
      } else if (val is int) {
        await prefs.setInt(key, val);
      } else if (val is double) {
        await prefs.setDouble(key, val);
      } else if (val is num) {
        await prefs.setDouble(key, val.toDouble());
      } else if (val is String) {
        await prefs.setString(key, val);
      } else if (val is List) {
        await prefs.setStringList(
          key,
          val.map((e) => e.toString()).toList(growable: false),
        );
      }
    }

    // ضمان عدم إعادة ترحيل تصنيفات المصروفات القديمة من الجهاز الحالي فوق المستعاد
    await prefs.setBool('custom_expense_categories_migrated_v1', true);
  }
}
