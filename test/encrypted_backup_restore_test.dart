import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/services/backup_manager.dart';
import 'package:helper/core/theme/app_theme.dart';
import 'package:helper/core/utils/backup_crypto.dart';
import 'package:helper/core/widgets/app_button.dart';
import 'package:helper/data/database/database_helper.dart';
import 'package:helper/data/repositories/activity_log_repository.dart';
import 'package:helper/data/repositories/attendance_repository.dart';
import 'package:helper/data/repositories/backup_repository.dart';
import 'package:helper/data/repositories/exam_repository.dart';
import 'package:helper/data/repositories/expense_repository.dart';
import 'package:helper/data/repositories/group_repository.dart';
import 'package:helper/data/repositories/note_repository.dart';
import 'package:helper/data/repositories/payment_repository.dart';
import 'package:helper/data/repositories/pdf_exam_repository.dart';
import 'package:helper/data/repositories/student_repository.dart';
import 'package:helper/data/repositories/trash_repository.dart';
import 'package:helper/features/attendance/attendance_provider.dart';
import 'package:helper/features/auth/lock_provider.dart';
import 'package:helper/features/exams/exams_provider.dart';
import 'package:helper/features/finance/finance_provider.dart';
import 'package:helper/features/groups/groups_provider.dart';
import 'package:helper/features/home/home_provider.dart';
import 'package:helper/features/notes/notes_provider.dart';
import 'package:helper/features/pdf_exam/pdf_exams_provider.dart';
import 'package:helper/features/reports/activity_log_provider.dart';
import 'package:helper/features/reports/reports_provider.dart';
import 'package:helper/features/settings/backup_screen.dart';
import 'package:helper/features/settings/settings_provider.dart';
import 'package:helper/features/settings/settings_screen.dart';
import 'package:helper/features/students/students_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> _openFreshInMemoryDb() async {
  final db = await databaseFactoryFfi.openDatabase(
    inMemoryDatabasePath,
    options: OpenDatabaseOptions(
      version: AppConstants.dbVersion,
      singleInstance: false,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await DatabaseHelper().createSchemaForTest(db);
      },
    ),
  );
  DatabaseHelper.setMockDatabase(db);
  return db;
}

Future<void> _seedAll13TablesAndLock(Database db) async {
  await db.insert(AppConstants.tableGroups, {
    'id': 'grp-1',
    'name': 'مجموعة النخبة',
    'type': 'سنتر',
    'subject': 'الرياضيات',
    'days': jsonEncode([
      {'day': 'السبت', 'time': '16:00'}
    ]),
    'monthly_price': 300.0,
    'session_price': 80.0,
    'payment_mode': 'monthly',
    'whatsapp_link': 'https://chat.whatsapp.com/test1',
    'status': 'نشطة',
    'notes': 'ملاحظة مجموعة',
    'created_at': '2026-12-01T10:00:00.000',
  });

  await db.insert(AppConstants.tableStudents, {
    'id': 'std-1',
    'name': 'يوسف أحمد علي',
    'phone': '01012345678',
    'parent_phone': '01112345678',
    'level': 8,
    'group_id': 'grp-1',
    'notes': '',
    'points': 25,
    'status': 'نشط',
    'discount_amount': 50.0,
    'discount_type': 'fixed',
    'discount_reason': 'تفوق',
    'payment_mode': 'monthly',
    'created_at': '2026-12-01T10:05:00.000',
  });

  await db.insert(AppConstants.tableAttendance, {
    'id': 'att-1',
    'student_id': 'std-1',
    'group_id': 'grp-1',
    'date': '2026-12-05',
    'status': 'حاضر',
    'homework_done': 1,
    'homework_status': 'done',
    'recitation_rating': 'ممتاز',
    'recitation_points': 2.0,
    'participation': 'active',
    'exam_score': 18.0,
    'note': 'أداء رائع',
  });

  await db.insert(AppConstants.tableExams, {
    'id': 'exm-1',
    'group_id': 'grp-1',
    'name': 'اختبار الوحدة الأولى',
    'total_marks': 20.0,
    'date': '2026-12-04T12:00:00.000',
  });

  await db.insert(AppConstants.tableExamResults, {
    'id': 'res-1',
    'exam_id': 'exm-1',
    'student_id': 'std-1',
    'marks': 19.0,
  });

  await db.insert(AppConstants.tablePayments, {
    'id': 'pay-1',
    'student_id': 'std-1',
    'group_id': 'grp-1',
    'month': 12,
    'year': 2026,
    'amount': 250.0,
    'total_due': 250.0,
    'type': 'مدفوع',
    'date': '2026-12-02T14:00:00.000',
  });

  await db.insert(AppConstants.tablePaymentTransactions, {
    'id': 'txn-1',
    'payment_id': 'pay-1',
    'student_id': 'std-1',
    'amount': 250.0,
    'date': '2026-12-02T14:00:00.000',
    'session_date': '2026-12-02',
    'payment_method': 'cash',
    'note': 'سداد ديسمبر',
    'created_at': '2026-12-02T14:00:00.000',
  });

  await db.insert(AppConstants.tableNotes, {
    'id': 'note-1',
    'type': 'student',
    'target_id': 'std-1',
    'content': 'محتاج متابعة واجب الجبر',
    'color': '#FEF3C7',
    'is_pinned': 1,
    'category': 'followup',
    'reminder_enabled': 0,
    'created_at': '2026-12-03T09:00:00.000',
  });

  await db.insert(AppConstants.tableActivityLogs, {
    'id': 'log-1',
    'action_type': 'payment_add',
    'title': 'سداد اشتراك',
    'description': 'سداد شهر ديسمبر للطالب يوسف',
    'entity_id': 'pay-1',
    'entity_type': 'payment',
    'created_at': '2026-12-02T14:00:00.000',
  });

  await db.insert(AppConstants.tableExpenses, {
    'id': 'exp-1',
    'title': 'مطبوعات المذكرات',
    'amount': 120.0,
    'category': 'أوراق ومطبوعات',
    'group_id': 'grp-1',
    'group_name': 'مجموعة النخبة',
    'date': '2026-12-01T11:00:00.000',
    'notes': 'تصوير ٣٠ نسخة',
    'created_at': '2026-12-01T11:00:00.000',
  });

  await db.insert(AppConstants.tableExpenseCategories, {
    'id': 1,
    'name': 'أوراق ومطبوعات',
    'created_at': '2026-12-01T10:50:00.000',
  });

  await db.insert(AppConstants.tablePdfExams, {
    'id': 'pdf-1',
    'title': 'مراجعة نهائية',
    'subject': 'الرياضيات',
    'grade': 'الثالث الإعدادي',
    'exam_date': '2026-12-10',
    'question_count': 15,
    'data': '{"id":"pdf-1","title":"مراجعة نهائية"}',
    'created_at': 1765000000,
    'updated_at': 1765000100,
  });

  await db.insert(AppConstants.tableTrash, {
    'id': 'tr-1',
    'entity_type': 'note',
    'entity_id': 'note-old',
    'title': 'ملاحظة قديمة',
    'subtitle': 'محذوفة',
    'data_json': '{"id":"note-old"}',
    'deleted_at': '2026-12-05T10:00:00.000',
  });

  await db.insert(AppConstants.tableAppLock, {
    'id': 1,
    'is_locked': 1,
    'lock_type': 'pin',
    'pin_hash': 'SECRET_LOCAL_HASH',
    'salt': 'SECRET_LOCAL_SALT',
    'use_biometric': 1,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('🔐 BackupCrypto (PBKDF2-HMAC-SHA256 + AES-256-GCM)', () {
    test('round-trips JSON payload with default 100k PBKDF2 iterations and Arabic text', () {
      final payload = {
        'teacher': 'أ/ محمود عبد الله',
        'count': 42,
        'nested': {'group': 'النخبة ٢٠٢٦'},
      };

      final encrypted = BackupCrypto.encryptJsonPayload(payload, 'Pass@2026');
      expect(
        encrypted.sublist(0, BackupCrypto.magicBytes.length),
        equals(BackupCrypto.magicBytes),
      );
      expect(encrypted[8], equals(BackupCrypto.formatVersion));

      final decrypted = BackupCrypto.decryptJsonPayload(encrypted, 'Pass@2026');
      expect(decrypted['teacher'], equals('أ/ محمود عبد الله'));
      expect(decrypted['count'], equals(42));
      expect((decrypted['nested'] as Map)['group'], equals('النخبة ٢٠٢٦'));
    });

    test('produces distinct ciphertext for identical input via unique random salt/nonce', () {
      final raw = Uint8List.fromList(utf8.encode('{"same":"payload"}'));
      final c1 = BackupCrypto.encryptBytes(raw, 'secret123', iterations: 1000);
      final c2 = BackupCrypto.encryptBytes(raw, 'secret123', iterations: 1000);
      expect(c1, isNot(equals(c2)));
    });

    test('rejects wrong password, tampered header AAD, tampered ciphertext, and invalid magic', () {
      final encrypted = BackupCrypto.encryptJsonPayload(
        {'ok': true},
        'CorrectPass1',
        iterations: 1000,
      );

      // 1. Wrong password
      expect(
        () => BackupCrypto.decryptJsonPayload(encrypted, 'WrongPass1'),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.corruptedOrWrongPassword,
          ),
        ),
      );

      // 2. Tamper header byte inside AAD (iteration count byte)
      final tamperedHeader = Uint8List.fromList(encrypted);
      tamperedHeader[12] ^= 0x01;
      expect(
        () => BackupCrypto.decryptBytes(tamperedHeader, 'CorrectPass1'),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.corruptedOrWrongPassword,
          ),
        ),
      );

      // 3. Tamper ciphertext byte
      final tamperedCipher = Uint8List.fromList(encrypted);
      tamperedCipher[BackupCrypto.headerLength] ^= 0xFF;
      expect(
        () => BackupCrypto.decryptBytes(tamperedCipher, 'CorrectPass1'),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.corruptedOrWrongPassword,
          ),
        ),
      );

      // 4. Invalid magic header
      final badMagic = Uint8List.fromList(encrypted);
      badMagic[0] = 0x00;
      expect(
        () => BackupCrypto.decryptBytes(badMagic, 'CorrectPass1'),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.invalidHeader,
          ),
        ),
      );

      // 5. Unsupported version
      final badVersion = Uint8List.fromList(encrypted);
      badVersion[8] = 99;
      expect(
        () => BackupCrypto.decryptBytes(badVersion, 'CorrectPass1'),
        throwsA(
          isA<BackupCryptoException>().having(
            (e) => e.error,
            'error',
            BackupCryptoError.unsupportedVersion,
          ),
        ),
      );
    });
  });

  group('🗄️ BackupRepository & DatabaseHelper atomic export/import', () {
    late Database db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await _openFreshInMemoryDb();
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    test('exports and restores all 13 user tables and whitelisted prefs while isolating app_lock and secrets', () async {
      await _seedAll13TablesAndLock(db);
      SharedPreferences.setMockInitialValues({
        AppConstants.prefTeacherName: 'أ/ سارة حسن',
        AppConstants.prefMySubjects: ['الرياضيات', 'الفيزياء'],
        'template_absence': 'قالب غياب مخصص',
        'online_quiz_drafts_v1': '[{"id":"qz-99","title":"كويز جبر"}]',
        'today_note_2026-12-07': 'ملاحظة اليوم المحفوظة',
        // Excluded secrets / device-local keys:
        'app_lock_pin_hash': 'SOURCE_PIN_SHOULD_NOT_EXPORT',
        AppConstants.prefGeminiApiKey: 'SOURCE_KEY_SHOULD_NOT_EXPORT',
        'developer_mode': true,
        'widget_teacher_name': 'WIDGET_CACHE',
      });

      final repo = BackupRepository();
      final snapshot = await repo.createSnapshot();

      // Verify summary & security exclusions inside exported snapshot
      expect(snapshot.summary.groups, equals(1));
      expect(snapshot.summary.students, equals(1));
      expect(snapshot.summary.attendance, equals(1));
      expect(snapshot.summary.exams, equals(1));
      expect(snapshot.summary.examResults, equals(1));
      expect(snapshot.summary.payments, equals(1));
      expect(snapshot.summary.paymentTransactions, equals(1));
      expect(snapshot.summary.notes, equals(1));
      expect(snapshot.summary.expenses, equals(1));
      expect(snapshot.summary.expenseCategories, equals(1));
      expect(snapshot.summary.pdfExams, equals(1));
      expect(snapshot.summary.trash, equals(1));
      expect(snapshot.summary.activityLogs, equals(1));
      expect(snapshot.summary.onlineQuizDrafts, equals(1));

      expect(snapshot.tables.containsKey(AppConstants.tableAppLock), isFalse);
      expect(snapshot.preferences.containsKey('app_lock_pin_hash'), isFalse);
      expect(snapshot.preferences.containsKey(AppConstants.prefGeminiApiKey), isFalse);
      expect(snapshot.preferences.containsKey('developer_mode'), isFalse);
      expect(snapshot.preferences.containsKey('widget_teacher_name'), isFalse);
      expect(snapshot.preferences['online_quiz_drafts_v1'], isNotNull);

      // Simulate restoring onto a DIFFERENT device with different data & different lock PIN & API key
      await db.close();
      db = await _openFreshInMemoryDb();
      await db.insert(AppConstants.tableGroups, {
        'id': 'target-old-grp',
        'name': 'مجموعة سابقة',
        'type': 'سنتر',
        'subject': 'كيمياء',
        'days': '[]',
        'monthly_price': 100.0,
        'session_price': 0.0,
        'payment_mode': 'monthly',
        'whatsapp_link': '',
        'status': 'نشطة',
        'notes': '',
        'created_at': '2026-10-01T00:00:00.000',
      });
      await db.insert(AppConstants.tableAppLock, {
        'id': 1,
        'is_locked': 1,
        'lock_type': 'pin',
        'pin_hash': 'TARGET_DEVICE_PIN_HASH',
        'salt': 'TARGET_SALT',
        'use_biometric': 0,
      });
      SharedPreferences.setMockInitialValues({
        AppConstants.prefTeacherName: 'مستخدم قديم',
        'today_note_2026-11-01': 'ملاحظة قديمة يفترض حذفها',
        'app_lock_pin_hash': 'TARGET_DEVICE_PIN_HASH',
        AppConstants.prefGeminiApiKey: 'TARGET_USER_KEY',
      });

      final validated = repo.parseAndValidateSnapshot(
        jsonDecode(jsonEncode(snapshot.toJsonMap())) as Map<String, dynamic>,
      );
      await repo.restoreSnapshot(validated);

      // Old group replaced; all 13 tables restored
      final restoredGroups = await db.query(AppConstants.tableGroups);
      expect(restoredGroups.length, equals(1));
      expect(restoredGroups.first['id'], equals('grp-1'));
      expect((await db.query(AppConstants.tableStudents)).length, equals(1));
      expect((await db.query(AppConstants.tableAttendance)).length, equals(1));
      expect((await db.query(AppConstants.tableExams)).length, equals(1));
      expect((await db.query(AppConstants.tableExamResults)).length, equals(1));
      expect((await db.query(AppConstants.tablePayments)).length, equals(1));
      expect((await db.query(AppConstants.tablePaymentTransactions)).length, equals(1));
      expect((await db.query(AppConstants.tableNotes)).length, equals(1));
      expect((await db.query(AppConstants.tableExpenses)).length, equals(1));
      expect((await db.query(AppConstants.tableExpenseCategories)).length, equals(1));
      expect((await db.query(AppConstants.tablePdfExams)).length, equals(1));
      expect((await db.query(AppConstants.tableTrash)).length, equals(1));
      expect((await db.query(AppConstants.tableActivityLogs)).length, equals(1));

      // Device app_lock & API key untouched!
      final targetLock = await db.query(AppConstants.tableAppLock);
      expect(targetLock.length, equals(1));
      expect(targetLock.first['pin_hash'], equals('TARGET_DEVICE_PIN_HASH'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppConstants.prefTeacherName), equals('أ/ سارة حسن'));
      expect(prefs.getString('template_absence'), equals('قالب غياب مخصص'));
      expect(prefs.getString('online_quiz_drafts_v1'), contains('qz-99'));
      expect(prefs.getString('today_note_2026-12-07'), equals('ملاحظة اليوم المحفوظة'));
      expect(prefs.getString('today_note_2026-11-01'), isNull);
      expect(prefs.getString('app_lock_pin_hash'), equals('TARGET_DEVICE_PIN_HASH'));
      expect(prefs.getString(AppConstants.prefGeminiApiKey), equals('TARGET_USER_KEY'));
      expect(prefs.getBool('custom_expense_categories_migrated_v1'), isTrue);
    });

    test('rolls back SQLite transaction completely if imported data violates FK constraint', () async {
      await db.insert(AppConstants.tableGroups, {
        'id': 'keep-grp',
        'name': 'مجموعة محفوظة',
        'type': 'سنتر',
        'subject': 'فيزياء',
        'days': '[]',
        'monthly_price': 200.0,
        'session_price': 0.0,
        'payment_mode': 'monthly',
        'whatsapp_link': '',
        'status': 'نشطة',
        'notes': '',
        'created_at': '2026-12-01T10:00:00.000',
      });

      final brokenTables = <String, dynamic>{
        AppConstants.tableGroups: <Map<String, dynamic>>[],
        AppConstants.tableStudents: <Map<String, dynamic>>[
          {
            'id': 'orphan-std',
            'name': 'طالب يتيم',
            'phone': '',
            'parent_phone': '',
            'level': 5,
            'group_id': 'NON_EXISTENT_GROUP_ID',
            'notes': '',
            'points': 0,
            'status': 'نشط',
            'discount_amount': 0.0,
            'discount_type': 'none',
            'discount_reason': '',
            'payment_mode': 'monthly',
            'created_at': '2026-12-01T10:00:00.000',
          },
        ],
      };

      await expectLater(
        () => DatabaseHelper().importAll(brokenTables),
        throwsA(anything),
      );

      // Existing data must be 100% preserved!
      final groupsAfter = await db.query(AppConstants.tableGroups);
      expect(groupsAfter.length, equals(1));
      expect(groupsAfter.first['id'], equals('keep-grp'));
    });

    test('rejects unsupported future dbVersion cleanly', () {
      final repo = BackupRepository();
      expect(
        () => repo.parseAndValidateSnapshot({
          'format': BackupRepository.currentFormat,
          'dbVersion': AppConstants.dbVersion + 5,
          'tables': <String, dynamic>{},
        }),
        throwsFormatException,
      );
    });

    test('LocalBackupService encrypts, previews, and restores via Isolate end-to-end', () async {
      await _seedAll13TablesAndLock(db);
      SharedPreferences.setMockInitialValues({
        AppConstants.prefTeacherName: 'أ/ مروان',
        'online_quiz_drafts_v1': '[{"id":"qz-isolate"}]',
      });

      final service = LocalBackupService(); // runCryptoInIsolate: true
      final created = await service.createEncryptedBackupBytes(
        password: 'IsolatePass!1',
        kdfIterations: 2000,
      );

      // Wipe & verify clean restore from bytes
      await db.close();
      db = await _openFreshInMemoryDb();
      SharedPreferences.setMockInitialValues({});

      final preview = await service.previewEncryptedBackup(
        encryptedBytes: created.bytes,
        password: 'IsolatePass!1',
      );
      expect(preview.summary.groups, equals(1));
      expect(preview.summary.onlineQuizDrafts, equals(1));

      final restoredSummary = await service.restoreFromEncryptedBytes(
        encryptedBytes: created.bytes,
        password: 'IsolatePass!1',
      );
      expect(restoredSummary.students, equals(1));
      expect((await db.query(AppConstants.tableStudents)).length, equals(1));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppConstants.prefTeacherName), equals('أ/ مروان'));
    });
  });

  group('📱 SettingsScreen & BackupScreen UI integration & provider reload', () {
    late Database db;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      db = await _openFreshInMemoryDb();
    });

    tearDown(() async {
      await db.close();
      DatabaseHelper.setMockDatabase(null);
    });

    Widget _wrapWithProviders(Widget child, {ThemeMode mode = ThemeMode.light}) {
      return MultiProvider(
        providers: [
          Provider(create: (_) => TrashRepository()),
          Provider(create: (_) => StudentRepository()),
          Provider(create: (_) => GroupRepository()),
          Provider(create: (_) => NoteRepository()),
          Provider(create: (_) => ExamRepository()),
          Provider(create: (_) => AttendanceRepository()),
          Provider(create: (_) => PaymentRepository()),
          Provider(create: (_) => ExpenseRepository()),
          Provider(create: (_) => ActivityLogRepository()),
          Provider(create: (_) => PdfExamRepository()),
          Provider(create: (_) => BackupRepository()),
          ChangeNotifierProvider(create: (_) => SettingsProvider()..init()),
          ChangeNotifierProvider(create: (_) => LockProvider()..loadSettings()),
          ChangeNotifierProvider(create: (c) => ActivityLogProvider(repo: c.read())),
          ChangeNotifierProvider(
            create: (c) => GroupsProvider(repo: c.read(), studentRepo: c.read()),
          ),
          ChangeNotifierProvider(
            create: (c) => StudentsProvider(
              repo: c.read(),
              attendanceRepo: c.read(),
              examRepo: c.read(),
              noteRepo: c.read(),
            ),
          ),
          ChangeNotifierProvider(
            create: (c) => AttendanceProvider(repo: c.read(), studentRepo: c.read()),
          ),
          ChangeNotifierProvider(
            create: (c) => HomeProvider(
              groupRepo: c.read(),
              studentRepo: c.read(),
              attendanceRepo: c.read(),
              noteRepo: c.read(),
            ),
          ),
          ChangeNotifierProvider(
            create: (c) => ExamsProvider(examRepo: c.read(), studentRepo: c.read()),
          ),
          ChangeNotifierProvider(
            create: (c) => FinanceProvider(
              paymentRepo: c.read(),
              groupRepo: c.read(),
              studentRepo: c.read(),
              expenseRepo: c.read(),
            ),
          ),
          ChangeNotifierProvider(create: (c) => NotesProvider(noteRepo: c.read())),
          ChangeNotifierProvider(
            create: (c) => ReportsProvider(
              groupRepo: c.read(),
              studentRepo: c.read(),
              examRepo: c.read(),
            ),
          ),
          ChangeNotifierProvider(create: (c) => PdfExamsProvider(repo: c.read())),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          darkTheme: AppTheme.darkTheme(),
          themeMode: mode,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: child,
          ),
        ),
      );
    }

    testWidgets('SettingsScreen displays Backup row and navigates to BackupScreen', (tester) async {
      await tester.runAsync(() async {
        await tester.pumpWidget(_wrapWithProviders(const SettingsScreen()));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      final backupFinder = find.text('النسخ الاحتياطي والاستعادة');
      await tester.scrollUntilVisible(backupFinder, 200);
      expect(backupFinder, findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(backupFinder);
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      expect(find.text('حماية البيانات محلياً بالكامل'), findsOneWidget);
      expect(find.text('حفظ النسخة على الجهاز'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('BackupScreen renders cleanly in dark mode on narrow screen and completes full encrypted restore with provider reload', (tester) async {
      late Uint8List encryptedBytes;
      final service = LocalBackupService(runCryptoInIsolate: false);

      await tester.runAsync(() async {
        // 1. Seed source DB & create encrypted bytes in memory
        await _seedAll13TablesAndLock(db);
        SharedPreferences.setMockInitialValues({
          AppConstants.prefTeacherName: 'أ/ أحمد المستعاد',
        });
        final created = await service.createEncryptedBackupBytes(
          password: 'RestoreUser99',
          kdfIterations: 1000,
        );
        encryptedBytes = created.bytes;

        // 2. Switch to clean/different DB & clear initial data
        await db.close();
        db = await _openFreshInMemoryDb();
        SharedPreferences.setMockInitialValues({
          AppConstants.prefTeacherName: 'مستخدم قبل الاستعادة',
        });
      });

      // Set narrow screen size (320x640) in dark mode to guard overflow + dark/RTL support
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.runAsync(() async {
        await tester.pumpWidget(
          _wrapWithProviders(
            BackupScreen(
              backupService: service,
              kdfIterations: 1000,
              onPickBackupFile: () async => PickedBackupFile(
                fileName: 'test_backup.tutorlybak',
                bytes: encryptedBytes,
              ),
            ),
            mode: ThemeMode.dark,
          ),
        );
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      // Set pre-existing stale cache in AttendanceProvider & ExamsProvider + verify wrong password fails safely
      final preElement = tester.element(find.byType(BackupScreen));
      final attendanceP = preElement.read<AttendanceProvider>();
      final examsP = preElement.read<ExamsProvider>();
      // Seed a quick group in target DB so AttendanceProvider holds stale entries before restore
      await tester.runAsync(() async {
        await db.insert(AppConstants.tableGroups, {
          'id': 'stale-grp',
          'name': 'مجموعة قديمة',
          'type': 'سنتر',
          'subject': 'كيمياء',
          'days': '[]',
          'monthly_price': 100.0,
          'session_price': 0.0,
          'payment_mode': 'monthly',
          'whatsapp_link': '',
          'status': 'نشطة',
          'notes': '',
          'created_at': '2026-10-01T00:00:00.000',
        });
        await db.insert(AppConstants.tableStudents, {
          'id': 'stale-std',
          'name': 'طالب قديم',
          'phone': '',
          'parent_phone': '',
          'level': 5,
          'group_id': 'stale-grp',
          'notes': '',
          'points': 0,
          'status': 'نشط',
          'discount_amount': 0.0,
          'discount_type': 'none',
          'discount_reason': '',
          'payment_mode': 'monthly',
          'created_at': '2026-10-01T00:00:00.000',
        });
        await attendanceP.loadForGroup('stale-grp');
      });
      await tester.pumpAndSettle();
      expect(attendanceP.entries.length, equals(1));

      // Verify validation catches short password cleanly
      final listScrollable = find.byType(Scrollable).first;
      final saveBtn = find.widgetWithText(AppButton, 'حفظ النسخة على الجهاز');
      await tester.scrollUntilVisible(saveBtn, 150, scrollable: listScrollable);
      await tester.enterText(find.byType(TextFormField).first, '123');
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      expect(find.text('يجب أن تكون كلمة المرور ٦ أحرف على الأقل'), findsOneWidget);

      // Trigger Restore flow with WRONG password first -> must reject without wiping stale-grp
      final restoreBtn = find.widgetWithText(AppButton, 'اختيار ملف للاستعادة');
      await tester.scrollUntilVisible(restoreBtn, 150, scrollable: listScrollable);
      await tester.runAsync(() async {
        await tester.tap(restoreBtn);
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      expect(find.text('فك تشفير النسخة الاحتياطية'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'WrongPass!',
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('فحص الملف'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 150));
        await tester.pump();
      });
      await tester.pumpAndSettle();
      expect(find.text('معاينة قبل الاستعادة'), findsNothing);
      await tester.pump(const Duration(seconds: 2));

      // Trigger Restore flow with CORRECT password
      await tester.runAsync(() async {
        await tester.tap(restoreBtn);
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      expect(find.text('فك تشفير النسخة الاحتياطية'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'RestoreUser99',
      );
      await tester.runAsync(() async {
        await tester.tap(find.text('فحص الملف'));
        await tester.pump();
        final deadline = DateTime.now().add(const Duration(seconds: 15));
        while (find.text('معاينة قبل الاستعادة').evaluate().isEmpty &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
        }
        await tester.pump();
      });
      await tester.pumpAndSettle();

      // Preview dialog must appear with real restored counts
      expect(find.text('معاينة قبل الاستعادة'), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.text('استعادة واستبدال البيانات'));
        await tester.pump();
        final deadline = DateTime.now().add(const Duration(seconds: 15));
        while (find.textContaining('تمت استعادة النسخة الاحتياطية').evaluate().isEmpty &&
            DateTime.now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump();
        }
        await tester.pump();
      });
      await tester.pumpAndSettle();

      // Confirm providers reloaded from restored DB + Prefs AND stale caches reset
      final element = tester.element(find.byType(BackupScreen));
      final groupsP = element.read<GroupsProvider>();
      final studentsP = element.read<StudentsProvider>();
      final settingsP = element.read<SettingsProvider>();

      expect(groupsP.groups.length, equals(1));
      expect(groupsP.groups.first.name, equals('مجموعة النخبة'));
      expect(studentsP.students.length, equals(1));
      expect(studentsP.students.first.name, equals('يوسف أحمد علي'));
      expect(settingsP.teacherName, equals('أ/ أحمد المستعاد'));
      expect(attendanceP.entries, isEmpty);
      expect(attendanceP.groupId, isNull);
      expect(examsP.examsByGroup, isEmpty);

      // Allow toast auto-dismiss timer to settle cleanly
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpWidget(const SizedBox());
    });
  });
}
