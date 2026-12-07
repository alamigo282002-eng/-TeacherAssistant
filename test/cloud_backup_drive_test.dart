import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:helper/core/constants/app_constants.dart';
import 'package:helper/core/services/backup_manager.dart';
import 'package:helper/core/services/google_auth_service.dart';
import 'package:helper/core/services/google_drive_cloud_service.dart';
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
import 'package:helper/features/home/home_screen.dart';
import 'package:helper/features/notes/notes_provider.dart';
import 'package:helper/features/onboarding/onboarding_screen.dart';
import 'package:helper/features/pdf_exam/pdf_exams_provider.dart';
import 'package:helper/features/reports/activity_log_provider.dart';
import 'package:helper/features/reports/reports_provider.dart';
import 'package:helper/features/reports/reports_screen.dart';
import 'package:helper/features/settings/backup_screen.dart';
import 'package:helper/features/settings/cloud_backup_provider.dart';
import 'package:helper/features/settings/settings_provider.dart';
import 'package:helper/features/settings/settings_screen.dart';
import 'package:helper/features/students/students_provider.dart';

class _FakeCloudAuthGateway implements CloudAuthGateway {
  GoogleAccountSession? restoredSession;
  GoogleAccountSession? interactiveSession;
  Object? signInError;
  Object? restoreError;
  List<String> accessTokens = <String>['token-1'];
  int _tokenCursor = 0;
  final List<String> clearedTokens = <String>[];
  final List<bool> promptHistory = <bool>[];
  int signOutCalls = 0;
  int disconnectCalls = 0;

  @override
  Future<void> ensureInitialized() async {}

  @override
  Future<GoogleAccountSession?> restoreSession() async {
    if (restoreError != null) throw restoreError!;
    return restoredSession;
  }

  @override
  Future<GoogleAccountSession?> signInInteractive() async {
    if (signInError != null) throw signInError!;
    restoredSession = interactiveSession;
    return interactiveSession;
  }

  @override
  Future<Map<String, String>?> getDriveAuthorizationHeaders({
    required bool promptIfNecessary,
  }) async {
    promptHistory.add(promptIfNecessary);
    if (accessTokens.isEmpty) return null;
    final idx =
        _tokenCursor < accessTokens.length ? _tokenCursor : accessTokens.length - 1;
    final token = accessTokens[idx];
    return <String, String>{'Authorization': 'Bearer $token'};
  }

  @override
  Future<void> clearCachedAccessToken(String token) async {
    clearedTokens.add(token);
    if (_tokenCursor + 1 < accessTokens.length) {
      _tokenCursor++;
    }
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    restoredSession = null;
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    restoredSession = null;
  }
}

Future<Database> _openFreshDb() async {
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

Future<void> _seedSampleTeacherData(Database db) async {
  await db.insert(AppConstants.tableGroups, {
    'id': 'grp-cloud-1',
    'name': 'مجموعة السحابة المتقدمة',
    'type': 'سنتر',
    'subject': 'الفيزياء',
    'days': jsonEncode([
      {'day': 'الأحد', 'time': '18:00'}
    ]),
    'monthly_price': 350.0,
    'session_price': 90.0,
    'payment_mode': 'monthly',
    'whatsapp_link': '',
    'status': 'نشطة',
    'notes': '',
    'created_at': '2026-12-01T10:00:00.000',
  });

  await db.insert(AppConstants.tableStudents, {
    'id': 'std-cloud-1',
    'name': 'مريم خالد محمود',
    'phone': '01099887766',
    'parent_phone': '01199887766',
    'level': 9,
    'group_id': 'grp-cloud-1',
    'notes': '',
    'points': 40,
    'status': 'نشط',
    'discount_amount': 0.0,
    'discount_type': 'none',
    'discount_reason': '',
    'payment_mode': 'monthly',
    'created_at': '2026-12-01T10:05:00.000',
  });
}

Uint8List? _extractBinaryPartFromMultipart({
  required List<int> bodyBytes,
  required String boundary,
}) {
  final boundaryBytes = utf8.encode('--$boundary');
  final headerEnd = utf8.encode('\r\n\r\n');

  int indexOfSublist(List<int> haystack, List<int> needle, [int start = 0]) {
    for (int i = start; i <= haystack.length - needle.length; i++) {
      bool match = true;
      for (int j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          match = false;
          break;
        }
      }
      if (match) return i;
    }
    return -1;
  }

  final firstBoundary = indexOfSublist(bodyBytes, boundaryBytes, 0);
  if (firstBoundary == -1) return null;
  final secondBoundary =
      indexOfSublist(bodyBytes, boundaryBytes, firstBoundary + boundaryBytes.length);
  if (secondBoundary == -1) return null;
  final thirdBoundary =
      indexOfSublist(bodyBytes, boundaryBytes, secondBoundary + boundaryBytes.length);
  if (thirdBoundary == -1) return null;

  final part2HeadersEnd =
      indexOfSublist(bodyBytes, headerEnd, secondBoundary + boundaryBytes.length);
  if (part2HeadersEnd == -1) return null;

  final binaryStart = part2HeadersEnd + headerEnd.length;
  final binaryEnd = thirdBoundary - 2; // strip preceding \r\n
  if (binaryEnd <= binaryStart) return null;
  return Uint8List.fromList(bodyBytes.sublist(binaryStart, binaryEnd));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('GoogleDriveBackupService (MockClient)', () {
    late Database db;
    late _FakeCloudAuthGateway auth;
    late LocalBackupService localService;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      db = await _openFreshDb();
      await _seedSampleTeacherData(db);
      auth = _FakeCloudAuthGateway();
      localService = LocalBackupService(runCryptoInIsolate: false);
    });

    tearDown(() async {
      DatabaseHelper.setMockDatabase(null);
      await db.close();
    });

    test('lists backups from appDataFolder with expected query parameters', () async {
      late Uri capturedUri;
      late Map<String, String> capturedHeaders;

      final mockHttp = MockClient((request) async {
        capturedUri = request.url;
        capturedHeaders = request.headers;
        return http.Response(
          jsonEncode({
            'files': [
              {
                'id': 'drv-1',
                'name': 'tutorly_2026-12-07.tutorlybak',
                'size': '14500',
                'createdTime': '2026-12-07T08:00:00Z',
              },
            ],
          }),
          200,
        );
      });

      final service = GoogleDriveBackupService(
        auth: auth,
        localBackupService: localService,
        httpClient: mockHttp,
      );

      final files = await service.listBackups();
      expect(capturedHeaders['Authorization'], equals('Bearer token-1'));
      expect(capturedUri.queryParameters['spaces'], equals('appDataFolder'));
      expect(capturedUri.queryParameters['orderBy'], equals('createdTime desc'));
      expect(capturedUri.queryParameters['q'], equals('trashed = false'));
      expect(files.length, equals(1));
      expect(files.first.id, equals('drv-1'));
      expect(files.first.sizeBytes, equals(14500));
    });

    test('uploads client-side encrypted multipart backup and prunes beyond 5 backups', () async {
      Uint8List? uploadedEncryptedPart;
      String? capturedMetadataJson;
      final deletedIds = <String>[];

      final mockHttp = MockClient((request) async {
        if (request.method == 'POST' && request.url.path.contains('/upload/drive/v3/files')) {
          expect(request.url.queryParameters['uploadType'], equals('multipart'));
          final contentType = request.headers['Content-Type'] ?? '';
          final boundaryMatch = RegExp(r'boundary=([^;\s]+)').firstMatch(contentType);
          expect(boundaryMatch, isNotNull);
          final boundary = boundaryMatch!.group(1)!;

          uploadedEncryptedPart = _extractBinaryPartFromMultipart(
            bodyBytes: request.bodyBytes,
            boundary: boundary,
          );
          final rawText = latin1.decode(request.bodyBytes);
          final jsonMatch = RegExp(r'\{[^\r\n]+\}').firstMatch(rawText);
          capturedMetadataJson = jsonMatch?.group(0);

          return http.Response(
            jsonEncode({
              'id': 'drv-new',
              'name': 'tutorly_new.tutorlybak',
              'size': '${uploadedEncryptedPart?.length ?? 0}',
              'createdTime': '2026-12-07T10:00:00Z',
            }),
            200,
          );
        }

        if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
          return http.Response(
            jsonEncode({
              'files': [
                {'id': 'drv-new', 'name': 'b6.tutorlybak', 'size': '100', 'createdTime': '2026-12-07T10:00:00Z'},
                {'id': 'drv-5', 'name': 'b5.tutorlybak', 'size': '100', 'createdTime': '2026-12-06T10:00:00Z'},
                {'id': 'drv-4', 'name': 'b4.tutorlybak', 'size': '100', 'createdTime': '2026-12-05T10:00:00Z'},
                {'id': 'drv-3', 'name': 'b3.tutorlybak', 'size': '100', 'createdTime': '2026-12-04T10:00:00Z'},
                {'id': 'drv-2', 'name': 'b2.tutorlybak', 'size': '100', 'createdTime': '2026-12-03T10:00:00Z'},
                {'id': 'drv-oldest', 'name': 'b1.tutorlybak', 'size': '100', 'createdTime': '2026-12-02T10:00:00Z'},
              ],
            }),
            200,
          );
        }

        if (request.method == 'DELETE') {
          deletedIds.add(request.url.pathSegments.last);
          return http.Response('', 204);
        }

        return http.Response('unexpected', 500);
      });

      final service = GoogleDriveBackupService(
        auth: auth,
        localBackupService: localService,
        httpClient: mockHttp,
      );

      final result = await service.uploadEncryptedBackup(
        password: 'CloudSecret99',
        kdfIterations: 1200,
      );

      expect(result.uploaded.id, equals('drv-new'));
      expect(result.summary.groups, equals(1));
      expect(result.summary.students, equals(1));
      expect(result.prunedCount, equals(1));
      expect(deletedIds, equals(<String>['drv-oldest']));

      final meta = jsonDecode(capturedMetadataJson!) as Map<String, dynamic>;
      expect(meta['parents'], equals(<String>['appDataFolder']));
      expect((meta['name'] as String).endsWith('.tutorlybak'), isTrue);

      // Zero-knowledge check: uploaded bytes are encrypted ciphertext that decrypts with user passphrase
      expect(uploadedEncryptedPart, isNotNull);
      final decryptedMap = BackupCrypto.decryptJsonPayload(
        uploadedEncryptedPart!,
        'CloudSecret99',
      );
      final tables = decryptedMap['tables'] as Map<String, dynamic>;
      expect((tables[AppConstants.tableStudents] as List).first['name'], equals('مريم خالد محمود'));
      expect(await localService.repository.getLastBackupAt(), isNotNull);
    });

    test('retries once after 401 by clearing expired token and fetching fresh token', () async {
      auth.accessTokens = <String>['expired-token', 'fresh-token'];
      int attempts = 0;

      final mockHttp = MockClient((request) async {
        attempts++;
        if (request.headers['Authorization'] == 'Bearer expired-token') {
          return http.Response('{"error":"invalid_token"}', 401);
        }
        expect(request.headers['Authorization'], equals('Bearer fresh-token'));
        return http.Response('{"files":[]}', 200);
      });

      final service = GoogleDriveBackupService(
        auth: auth,
        localBackupService: localService,
        httpClient: mockHttp,
      );

      final files = await service.listBackups();
      expect(files, isEmpty);
      expect(attempts, equals(2));
      expect(auth.clearedTokens, equals(<String>['expired-token']));
    });

    test('maps 403, 404, TimeoutException, and SocketException to Arabic CloudDriveException', () async {
      final service403 = GoogleDriveBackupService(
        auth: auth,
        localBackupService: localService,
        httpClient: MockClient((_) async => http.Response('forbidden', 403)),
      );
      await expectLater(
        () => service403.listBackups(),
        throwsA(isA<CloudDriveException>().having((e) => e.statusCode, 'statusCode', 403)),
      );

      final service404 = GoogleDriveBackupService(
        auth: auth,
        localBackupService: localService,
        httpClient: MockClient((_) async => http.Response('missing', 404)),
      );
      await expectLater(
        () => service404.downloadBackupBytes('missing-id'),
        throwsA(isA<CloudDriveException>().having((e) => e.statusCode, 'statusCode', 404)),
      );

      // DELETE treating 404 as already removed should NOT throw
      await service404.deleteBackup('missing-id');

      final serviceTimeout = GoogleDriveBackupService(
        auth: auth,
        localBackupService: localService,
        httpClient: MockClient((_) async => throw TimeoutException('timeout')),
      );
      await expectLater(
        () => serviceTimeout.listBackups(),
        throwsA(
          isA<CloudDriveException>()
              .having((e) => e.userMessage, 'userMessage', contains('انتهى وقت')),
        ),
      );

      final serviceOffline = GoogleDriveBackupService(
        auth: auth,
        localBackupService: localService,
        httpClient: MockClient((_) async => throw const SocketException('offline')),
      );
      await expectLater(
        () => serviceOffline.listBackups(),
        throwsA(
          isA<CloudDriveException>()
              .having((e) => e.userMessage, 'userMessage', contains('اتصال بالإنترنت')),
        ),
      );
    });
  });

  group('CloudBackupProvider', () {
    late Database db;
    late _FakeCloudAuthGateway auth;
    late LocalBackupService localService;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      db = await _openFreshDb();
      await _seedSampleTeacherData(db);
      auth = _FakeCloudAuthGateway();
      localService = LocalBackupService(runCryptoInIsolate: false);
    });

    tearDown(() async {
      DatabaseHelper.setMockDatabase(null);
      await db.close();
    });

    test('initialize never blocks or errors when offline or session restore fails', () async {
      auth.restoreError = StateError('missing platform channel');
      final provider = CloudBackupProvider(
        auth: auth,
        drive: GoogleDriveBackupService(
          auth: auth,
          localBackupService: localService,
          httpClient: MockClient((_) async => http.Response('{"files":[]}', 200)),
        ),
      );

      await provider.initialize();
      expect(provider.initialized, isTrue);
      expect(provider.isSignedIn, isFalse);
      expect(provider.errorMessage, isNull);
    });

    test('signIn, uploadBackup, deleteBackup, and signOut update state cleanly', () async {
      const session = GoogleAccountSession(
        id: 'acc-1',
        email: 'teacher@gmail.com',
        displayName: 'أ/ محمد علي',
      );
      auth.interactiveSession = session;

      final remoteFiles = <Map<String, dynamic>>[
        {
          'id': 'existing-1',
          'name': 'tutorly_prev.tutorlybak',
          'size': '2048',
          'createdTime': '2026-12-06T12:00:00Z',
        },
      ];

      final mockHttp = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
          return http.Response(jsonEncode({'files': remoteFiles}), 200);
        }
        if (request.method == 'POST' && request.url.path.contains('/upload/drive/v3/files')) {
          final created = <String, dynamic>{
            'id': 'uploaded-99',
            'name': 'tutorly_latest.tutorlybak',
            'size': '4096',
            'createdTime': '2026-12-07T11:00:00Z',
          };
          remoteFiles.insert(0, created);
          return http.Response(jsonEncode(created), 200);
        }
        if (request.method == 'DELETE') {
          final id = request.url.pathSegments.last;
          remoteFiles.removeWhere((f) => f['id'] == id);
          return http.Response('', 204);
        }
        return http.Response('err', 500);
      });

      final provider = CloudBackupProvider(
        auth: auth,
        drive: GoogleDriveBackupService(
          auth: auth,
          localBackupService: localService,
          httpClient: mockHttp,
        ),
      );

      // Canceled sign-in resets cleanly with no error
      auth.interactiveSession = null;
      expect(await provider.signIn(), isFalse);
      expect(provider.isSignedIn, isFalse);
      expect(provider.errorMessage, isNull);

      // Successful sign-in loads cloud files
      auth.interactiveSession = session;
      expect(await provider.signIn(), isTrue);
      expect(provider.account?.email, equals('teacher@gmail.com'));
      expect(provider.cloudFiles.length, equals(1));

      // Upload updates list & persists metadata
      final uploadRes = await provider.uploadBackup(
        password: 'Pass1234',
        kdfIterations: 1200,
      );
      expect(uploadRes, isNotNull);
      expect(provider.cloudFiles.first.id, equals('uploaded-99'));
      expect(provider.lastCloudBackupAt, isNotNull);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppConstants.prefCloudAccountEmail), equals('teacher@gmail.com'));
      expect(prefs.getString(AppConstants.prefCloudLastBackupAt), isNotNull);

      // Delete updates list
      expect(await provider.deleteBackup('existing-1'), isTrue);
      expect(provider.cloudFiles.map((e) => e.id).toList(), equals(<String>['uploaded-99']));

      // SignOut clears account & cached files
      await provider.signOut();
      expect(provider.isSignedIn, isFalse);
      expect(provider.cloudFiles, isEmpty);
      expect(auth.signOutCalls, equals(1));
      expect(prefs.getString(AppConstants.prefCloudAccountEmail), isNull);
    });
  });

  group('Cloud Backup Widget & End-to-End Restore Flow', () {
    late Database db;
    late _FakeCloudAuthGateway auth;
    late LocalBackupService localService;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      db = await _openFreshDb();
      auth = _FakeCloudAuthGateway();
      localService = LocalBackupService(runCryptoInIsolate: false);
    });

    tearDown(() async {
      DatabaseHelper.setMockDatabase(null);
      await db.close();
    });

    Widget wrapWithAllProviders({
      required CloudBackupProvider cloudProvider,
      required Widget child,
      ThemeMode mode = ThemeMode.dark,
    }) {
      return MultiProvider(
        providers: [
          Provider(create: (_) => TrashRepository()),
          Provider(create: (_) => GroupRepository()),
          Provider(create: (_) => StudentRepository()),
          Provider(create: (_) => AttendanceRepository()),
          Provider(create: (_) => ExamRepository()),
          Provider(create: (_) => NoteRepository()),
          Provider(create: (_) => PaymentRepository()),
          Provider(create: (_) => ExpenseRepository()),
          Provider(create: (_) => ActivityLogRepository()),
          Provider(create: (_) => PdfExamRepository()),
          Provider(create: (_) => BackupRepository()),
          ChangeNotifierProvider<CloudBackupProvider>.value(value: cloudProvider),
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

    testWidgets('SettingsScreen shows updated cloud+local backup subtitle', (tester) async {
      final cloudProvider = CloudBackupProvider(
        auth: auth,
        drive: GoogleDriveBackupService(
          auth: auth,
          localBackupService: localService,
          httpClient: MockClient((_) async => http.Response('{"files":[]}', 200)),
        ),
      );

      await tester.runAsync(() async {
        await tester.pumpWidget(
          wrapWithAllProviders(
            cloudProvider: cloudProvider,
            child: const SettingsScreen(),
          ),
        );
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      final subtitleFinder = find.text('نسخ محلي مشفّر وحفظ سحابي على Google Drive');
      await tester.scrollUntilVisible(
        subtitleFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(subtitleFinder, findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('BackupScreen connects Drive, uploads encrypted snapshot, restores it, and deletes on narrow 320px dark RTL screen', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 1. Seed source DB & generate encrypted bytes representing remote cloud snapshot
      late Uint8List remoteSnapshotBytes;
      await tester.runAsync(() async {
        await _seedSampleTeacherData(db);
        SharedPreferences.setMockInitialValues({
          AppConstants.prefTeacherName: 'أ/ سلمى سحابية',
        });
        final createdRemote = await localService.createEncryptedBackupBytes(
          password: 'CloudRestore77',
          kdfIterations: 1200,
        );
        remoteSnapshotBytes = createdRemote.bytes;
      });

      // 2. Wipe local DB to empty different state + set target device lock + API key
      await tester.runAsync(() async {
        await db.delete(AppConstants.tableStudents);
        await db.delete(AppConstants.tableGroups);
        await db.insert(AppConstants.tableAppLock, {
          'id': 1,
          'is_locked': 1,
          'lock_type': 'pin',
          'pin_hash': 'KEEP_MY_LOCK',
          'salt': 'SALT',
          'use_biometric': 0,
        });
        SharedPreferences.setMockInitialValues({
          AppConstants.prefTeacherName: 'مستخدم قبل الاستعادة',
          AppConstants.prefGeminiApiKey: 'KEEP_API_KEY',
        });
      });

      auth.interactiveSession = const GoogleAccountSession(
        id: 'u-1',
        email: 'salma.teacher@gmail.com',
        displayName: 'أ/ سلمى',
      );

      final remoteStorage = <String, Uint8List>{
        'cloud-remote-1': remoteSnapshotBytes,
      };
      final remoteMeta = <Map<String, dynamic>>[
        {
          'id': 'cloud-remote-1',
          'name': 'remote_backup.tutorlybak',
          'size': '${remoteSnapshotBytes.length}',
          'createdTime': '2026-12-07T09:00:00Z',
        },
      ];

      final mockHttp = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
          return http.Response(jsonEncode({'files': remoteMeta}), 200);
        }
        if (request.method == 'POST' && request.url.path.contains('/upload/drive/v3/files')) {
          final boundary =
              RegExp(r'boundary=([^;\s]+)').firstMatch(request.headers['Content-Type'] ?? '')!.group(1)!;
          final uploaded = _extractBinaryPartFromMultipart(
            bodyBytes: request.bodyBytes,
            boundary: boundary,
          )!;
          remoteStorage['cloud-new-2'] = uploaded;
          final item = {
            'id': 'cloud-new-2',
            'name': 'tutorly_uploaded.tutorlybak',
            'size': '${uploaded.length}',
            'createdTime': '2026-12-07T11:30:00Z',
          };
          remoteMeta.insert(0, item);
          return http.Response(jsonEncode(item), 200);
        }
        if (request.method == 'GET' &&
            request.url.path.startsWith('/drive/v3/files/') &&
            request.url.queryParameters['alt'] == 'media') {
          final id = request.url.pathSegments.last;
          final bytes = remoteStorage[id];
          if (bytes == null) return http.Response('missing', 404);
          return http.Response.bytes(bytes, 200);
        }
        if (request.method == 'DELETE') {
          final id = request.url.pathSegments.last;
          remoteMeta.removeWhere((e) => e['id'] == id);
          remoteStorage.remove(id);
          return http.Response('', 204);
        }
        return http.Response('err', 500);
      });

      final cloudProvider = CloudBackupProvider(
        auth: auth,
        drive: GoogleDriveBackupService(
          auth: auth,
          localBackupService: localService,
          httpClient: mockHttp,
        ),
      );

      Future<void> pumpRealAsyncUntil(
        bool Function() condition, {
        String label = 'condition',
        Duration timeout = const Duration(seconds: 15),
      }) async {
        await tester.runAsync(() async {
          final sw = Stopwatch()..start();
          while (!condition()) {
            if (sw.elapsed > timeout) {
              throw TimeoutException('Timed out waiting for $label', timeout);
            }
            await Future<void>.delayed(const Duration(milliseconds: 25));
            await tester.pump();
          }
          await tester.pump();
        });
      }

      await tester.runAsync(() async {
        await tester.pumpWidget(
          wrapWithAllProviders(
            cloudProvider: cloudProvider,
            mode: ThemeMode.dark,
            child: BackupScreen(
              backupService: localService,
              kdfIterations: 1200,
            ),
          ),
        );
        await tester.pump();
      });
      await pumpRealAsyncUntil(
        () => find.text('حماية البيانات محلياً بالكامل').evaluate().isNotEmpty &&
            find.byType(CircularProgressIndicator).evaluate().isEmpty,
        label: 'initial overview load',
      );
      await tester.pumpAndSettle();

      // Connect Google Drive account
      final connectBtn = find.widgetWithText(AppButton, 'ربط حساب Google Drive');
      await tester.scrollUntilVisible(
        connectBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(connectBtn);
      await tester.pumpAndSettle();
      await tester.tap(connectBtn);
      await pumpRealAsyncUntil(
        () => cloudProvider.isSignedIn && !cloudProvider.isBusy,
        label: 'Google Drive sign-in',
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));

      await tester.ensureVisible(find.text('salma.teacher@gmail.com'));
      await tester.pumpAndSettle();
      expect(find.text('salma.teacher@gmail.com'), findsOneWidget);
      await tester.ensureVisible(find.text('remote_backup.tutorlybak'));
      await tester.pumpAndSettle();
      expect(find.text('remote_backup.tutorlybak'), findsOneWidget);

      // Upload using modal dialog (with top password form empty)
      final uploadBtn = find.widgetWithText(AppButton, 'رفع نسخة مشفّرة إلى Google Drive');
      await tester.ensureVisible(uploadBtn);
      await tester.pumpAndSettle();
      await tester.tap(uploadBtn);
      await tester.pumpAndSettle();

      expect(find.text('تشفير النسخة قبل الرفع السحابي'), findsOneWidget);
      final dialogFields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(dialogFields.at(0), 'UploadPass88');
      await tester.enterText(dialogFields.at(1), 'UploadPass88');

      await tester.tap(find.text('تشفير ورفع'));
      await pumpRealAsyncUntil(
        () => !cloudProvider.busyUpload &&
            remoteStorage.containsKey('cloud-new-2') &&
            find.textContaining('تم تشفير ورفع النسخة السحابية').evaluate().isNotEmpty,
        label: 'cloud upload completion',
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));

      final uploadedItemFinder = find.text('tutorly_uploaded.tutorlybak');
      await tester.ensureVisible(uploadedItemFinder);
      await tester.pumpAndSettle();
      expect(uploadedItemFinder, findsOneWidget);
      expect(remoteStorage.containsKey('cloud-new-2'), isTrue);

      // Restore the previously seeded remote snapshot (cloud-remote-1 is second in list)
      final remoteItemFinder = find.text('remote_backup.tutorlybak');
      await tester.ensureVisible(remoteItemFinder);
      await tester.pumpAndSettle();
      final restoreButtons = find.widgetWithText(TextButton, 'استعادة');
      await tester.ensureVisible(restoreButtons.at(1));
      await tester.pumpAndSettle();
      await tester.tap(restoreButtons.at(1));
      await pumpRealAsyncUntil(
        () => !cloudProvider.busyRestore &&
            find.text('فك تشفير النسخة الاحتياطية').evaluate().isNotEmpty,
        label: 'cloud download & password dialog',
      );
      await tester.pumpAndSettle();

      // Password dialog opens
      expect(find.text('فك تشفير النسخة الاحتياطية'), findsOneWidget);
      await tester.enterText(
        find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'CloudRestore77',
      );
      await tester.tap(find.text('فحص الملف'));
      await pumpRealAsyncUntil(
        () => find.text('معاينة قبل الاستعادة').evaluate().isNotEmpty,
        label: 'backup decrypt preview dialog',
      );
      await tester.pumpAndSettle();

      // Preview dialog appears with 1 group + 1 student
      expect(find.text('معاينة قبل الاستعادة'), findsOneWidget);

      await tester.tap(find.text('استعادة واستبدال البيانات'));
      await pumpRealAsyncUntil(
        () => find.textContaining('تمت استعادة النسخة الاحتياطية').evaluate().isNotEmpty,
        label: 'atomic cloud restore & provider reload',
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));

      // Verify SQLite data restored & lock/API key preserved
      await tester.runAsync(() async {
        final restoredStudents = await db.query(AppConstants.tableStudents);
        expect(restoredStudents.length, equals(1));
        expect(restoredStudents.first['name'], equals('مريم خالد محمود'));
        final locks = await db.query(AppConstants.tableAppLock);
        expect(locks.first['pin_hash'], equals('KEEP_MY_LOCK'));
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(AppConstants.prefTeacherName), equals('أ/ سلمى سحابية'));
        expect(prefs.getString(AppConstants.prefGeminiApiKey), equals('KEEP_API_KEY'));
      });

      // Delete the uploaded backup file via UI confirmation dialog
      final deleteButtons = find.widgetWithText(TextButton, 'حذف');
      await tester.ensureVisible(deleteButtons.first);
      await tester.pumpAndSettle();
      await tester.tap(deleteButtons.first);
      await tester.pumpAndSettle();
      expect(find.text('حذف النسخة السحابية؟'), findsOneWidget);

      await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: find.text('حذف')),
      );
      await pumpRealAsyncUntil(
        () => cloudProvider.deletingFileId == null &&
            find.text('تم حذف النسخة السحابية بنجاح').evaluate().isNotEmpty,
        label: 'cloud backup delete',
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));

      expect(find.text('tutorly_uploaded.tutorlybak'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('SettingsScreen top card and ReportsScreen tile expose Google Sign-In prominently', (tester) async {
      auth.interactiveSession = const GoogleAccountSession(
        id: 'u-2',
        email: 'hoda.teacher@gmail.com',
        displayName: 'أ/ هدى إبراهيم',
      );
      final cloudProvider = CloudBackupProvider(
        auth: auth,
        drive: GoogleDriveBackupService(
          auth: auth,
          localBackupService: localService,
          httpClient: MockClient((_) async => http.Response('{"files":[]}', 200)),
        ),
      );
      await tester.runAsync(() => cloudProvider.initialize());

      // 1. SettingsScreen shows Google Sign-In right at top when disconnected
      await tester.runAsync(() async {
        await tester.pumpWidget(
          wrapWithAllProviders(
            cloudProvider: cloudProvider,
            child: const SettingsScreen(),
          ),
        );
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      expect(find.text('الحساب والنسخ السحابي'), findsOneWidget);
      expect(find.text('تسجيل الدخول بحساب Google'), findsOneWidget);

      // Sign in via provider and verify Settings top card switches to connected account details
      await tester.runAsync(() => cloudProvider.signIn());
      await tester.pumpAndSettle();
      expect(find.text('أ/ هدى إبراهيم'), findsOneWidget);
      expect(find.text('hoda.teacher@gmail.com'), findsOneWidget);

      // 2. ReportsScreen (More tab) shows connected Google account under النظام والإدارة
      await tester.runAsync(() async {
        await tester.pumpWidget(
          wrapWithAllProviders(
            cloudProvider: cloudProvider,
            child: const ReportsScreen(),
          ),
        );
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      final cloudTileFinder = find.text('النسخ السحابي (hoda.teacher@gmail.com)');
      await tester.scrollUntilVisible(
        cloudTileFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(cloudTileFinder, findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('OnboardingScreen Step 1 exposes optional Google Sign-In and connects account cleanly', (tester) async {
      auth.interactiveSession = const GoogleAccountSession(
        id: 'u-3',
        email: 'kareem@gmail.com',
        displayName: 'أ/ كريم',
      );
      final cloudProvider = CloudBackupProvider(
        auth: auth,
        drive: GoogleDriveBackupService(
          auth: auth,
          localBackupService: localService,
          httpClient: MockClient((_) async => http.Response('{"files":[]}', 200)),
        ),
      );
      await tester.runAsync(() => cloudProvider.initialize());

      await tester.runAsync(() async {
        await tester.pumpWidget(
          wrapWithAllProviders(
            cloudProvider: cloudProvider,
            child: const OnboardingScreen(),
          ),
        );
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pumpAndSettle();

      final signInFinder = find.text('تسجيل الدخول');
      expect(find.text('تسجيل الدخول بحساب Google (اختياري)'), findsOneWidget);
      expect(find.text('استعادة نسخة سابقة'), findsOneWidget);

      await tester.ensureVisible(signInFinder);
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(signInFinder);
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        await tester.pump();
      });
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));

      expect(cloudProvider.isSignedIn, isTrue);
      expect(find.text('kareem@gmail.com'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('HomeScreen shows dismissible Google Drive reminder for existing data and persists dismissal', (tester) async {
      await tester.runAsync(() => _seedSampleTeacherData(db));

      final cloudProvider = CloudBackupProvider(
        auth: auth,
        drive: GoogleDriveBackupService(
          auth: auth,
          localBackupService: localService,
          httpClient: MockClient((_) async => http.Response('{"files":[]}', 200)),
        ),
      );
      await tester.runAsync(() => cloudProvider.initialize());

      await tester.runAsync(() async {
        await tester.pumpWidget(
          wrapWithAllProviders(
            cloudProvider: cloudProvider,
            child: const HomeScreen(),
          ),
        );
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await tester.pump();
      });
      // HomeScreen repeats pulse animation indefinitely, so pump fixed duration rather than pumpAndSettle.
      await tester.pump(const Duration(milliseconds: 100));

      final reminderTitle = find.text('احمِ بياناتك بنسخة سحابية مجانية');
      expect(reminderTitle, findsOneWidget);
      expect(find.text('تسجيل الدخول وربط Drive'), findsOneWidget);

      final dismissIcon = find.byTooltip('إخفاء التنبيه');
      await tester.ensureVisible(dismissIcon);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(() async {
        await tester.tap(dismissIcon);
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      });
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('احمِ بياناتك بنسخة سحابية مجانية'), findsNothing);
      await tester.runAsync(() async {
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool(AppConstants.prefCloudPromptDismissed), isTrue);
      });

      await tester.pumpWidget(const SizedBox());
    });
  });
}
