// اختبار انحدار للكود الميت — MOD-30 و MOD-31
//
// الهدف: منع عودة الواجهات التي كانت ميتة إلى حالة «لا يُستورد منها شيء».
//
//   MOD-30: أوضاع عرض الحضور الأربعة (شبكة · مصفوفة · سحب · جماعي)
//           كانت ميتة (صفر import) — صارت الآن مربوطة بشاشة الحضور.
//   MOD-31: شاشة تخصيص المظهر والأيقونات كانت ميتة — صارت مربوطة بالإعدادات.
//
// الاختبار يقرأ المصدر نصيًا (نمط موجود في `ui_ux_audit_and_consistency_test.dart`)،
// لأن الربط نفسه هو ما نريد حمايته لا السلوك.
//
// التشغيل: C:/flutter/bin/flutter test test/dead_code_regression_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// يقرأ ملف مصدر داخل المشروع (اختبارات flutter تعمل من جذر المشروع).
String readSource(String relativePath) {
  final file = File(relativePath);
  expect(
    file.existsSync(),
    isTrue,
    reason: 'الملف غير موجود: $relativePath',
  );
  return file.readAsStringSync();
}

/// كل ملفات `lib/` Dart (للبحث عن أي استيراد/استدعاء).
List<File> allLibDartFiles() {
  final dir = Directory('lib');
  if (!dir.existsSync()) return const [];
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
}

/// الملفات التي تستورد الرمز (token) داخل `lib/`.
List<String> referencingFiles(String token, {String? exceptFile}) {
  final hits = <String>[];
  for (final f in allLibDartFiles()) {
    final normalized = f.path.replaceAll('\\', '/');
    if (exceptFile != null && normalized.endsWith(exceptFile)) continue;
    if (f.readAsStringSync().contains(token)) hits.add(normalized);
  }
  return hits;
}

void main() {
  group('🧹 MOD-30 — اعتماد واجهة بطاقات المتابعة كواجهة وحيدة وحذف بقية الواجهات', () {
    const attendanceScreen = 'lib/features/attendance/attendance_screen.dart';
    const deletedAttendanceWidgets = <String>[
      'lib/features/attendance/widgets/attendance_matrix_table_view.dart',
      'lib/features/attendance/widgets/attendance_bulk_view.dart',
      'lib/features/attendance/widgets/attendance_quick_grid_view.dart',
      'lib/features/attendance/widgets/attendance_card_swipe_view.dart',
    ];

    test('شاشة الحضور تستخدم واجهة بطاقات المتابعة اليومية مباشرة كواجهة وحيدة', () {
      final source = readSource(attendanceScreen);
      expect(
        source.contains('DailyStudentFollowupCard'),
        isTrue,
        reason: 'واجهة بطاقات المتابعة غير مستخدمة في شاشة الحضور',
      );
      expect(
        source.contains('_buildViewContent'),
        isTrue,
        reason: 'محتوى بطاقات المتابعة غير مستدعى في شاشة الحضور',
      );
    });

    test('ملفات الواجهات الأخرى محذوفة فعلاً من المشروع (~1700 سطر)', () {
      for (final path in deletedAttendanceWidgets) {
        expect(
          File(path).existsSync(),
          isFalse,
          reason: 'الملف $path ما زال موجوداً في المشروع ولم يُحذف',
        );
      }
    });

    test('لا يُستورد أي ملف من واجهات الحضور المحذوفة في أي مكان داخل lib/', () {
      for (final path in deletedAttendanceWidgets) {
        final fileName = path.split('/').last;
        final hits = referencingFiles(fileName);
        expect(
          hits,
          isEmpty,
          reason: 'الملف المحذوف $fileName مستورد في: $hits',
        );
      }
    });

    test('شاشة الحضور لا تحتوي مبدّل أوضاع عرض متفرعة', () {
      final source = readSource(attendanceScreen);
      expect(
        source.contains('_AttendanceViewMode'),
        isFalse,
        reason: 'مبدّل أوضاع العرض ما زال موجوداً في شاشة الحضور',
      );
    });
  });

  group('🎨 MOD-31 — شاشة تخصيص المظهر مربوطة بالإعدادات', () {
    test('شاشة الإعدادات تستورد وتفتح ThemeCustomizationScreen', () {
      final source = readSource('lib/features/settings/settings_screen.dart');
      expect(
        source.contains("import 'theme_customization_screen.dart'"),
        isTrue,
        reason: 'شاشة تخصيص المظهر غير مستوردة في الإعدادات',
      );
      expect(
        source.contains('ThemeCustomizationScreen('),
        isTrue,
        reason: 'شاشة تخصيص المظهر غير مفتوحة من الإعدادات',
      );
    });

    test('نظام الثيم حيّ ومطبَّق فعلًا (الواجهة كانت مفقودة فقط)', () {
      final appSource = readSource('lib/app.dart');
      expect(
        appSource.contains('themePreset'),
        isTrue,
        reason: 'التطبيق لا يطبّق preset المختار ⇒ خاصية بلا فائدة',
      );
      final shellSource = readSource('lib/features/shell/main_shell.dart');
      expect(
        shellSource.contains('iconStyleEnum'),
        isTrue,
        reason: 'التطبيق لا يطبّق نمط الأيقونات المختار',
      );
    });
  });

  group('🗑️ MOD-31 — الملفات الميتة حُذفت ولا يُعاد استيرادها', () {
    const deletedFiles = <String>[
      'lib/features/reports/services/exam_service_order_screen.dart',
      'lib/features/reports/screens/exam_preview_screen.dart',
      'lib/features/reports/services/ai_exam_service.dart',
      'lib/features/auth/login_screen.dart',
      'lib/features/auth/auth_sync_screen.dart',
      'lib/features/auth/auth_provider.dart',
      'lib/features/auth/auth_repository.dart',
      'lib/features/settings/teacher_subjects_screen.dart',
      'lib/features/teacher_card/teacher_card_screen.dart',
      'lib/features/home/widgets/sync_indicator_widget.dart',
      'lib/firebase_options.dart',
      'lib/core/services/cloud_sync_service.dart',
      'lib/core/services/full_sync_service.dart',
      'lib/core/services/backup_service.dart',
      'lib/core/services/payment_audit_service.dart',
      'lib/core/utils/backup_encryption_helper.dart',
      'lib/core/theme/previous_themes_backup.dart',
      'lib/features/reports/services/ai_exam_prompt_builder.dart',
      'lib/features/reports/services/exam_pdf_renderer.dart',
      'lib/features/reports/models/generated_exam_model.dart',
      'lib/core/widgets/educational_pattern_background.dart',
      'lib/features/onboarding/widgets/specialties_bottom_sheet.dart',
    ];

    test('الملفات الميتة محذوفة فعلاً من المشروع', () {
      for (final path in deletedFiles) {
        expect(
          File(path).existsSync(),
          isFalse,
          reason: 'الملف $path ما زال موجوداً ولم يُحذف',
        );
      }
    });

    test('لا يُستورد أي ملف من قائمة الملفات المحذوفة في أي مكان داخل lib/', () {
      for (final path in deletedFiles) {
        final fileName = path.split('/').last;
        final hits = referencingFiles(fileName);
        expect(
          hits,
          isEmpty,
          reason: 'الملف المحذوف $fileName مستورد في: $hits',
        );
      }
    });

    test('ترويسة الصفحة الرئيسية لا تحتوي على علامة السحابة SyncIndicatorWidget', () {
      final headerSource = readSource('lib/features/home/widgets/home_header_section.dart');
      expect(
        headerSource.contains('SyncIndicatorWidget'),
        isFalse,
        reason: 'علامة السحابة SyncIndicatorWidget ما زالت مستخدمة في ترويسة الصفحة الرئيسية',
      );
    });

    test('لا يحتوي أي ملف في lib/ على مفاتيح Gemini API مكتوبة صراحةً (SEC-01)', () {
      final hits = referencingFiles('AQ.Ab8RN6');
      expect(
        hits,
        isEmpty,
        reason: 'تم العثور على مفتاح Gemini API مكتوب في المصدر: $hits',
      );
    });
  });
}
