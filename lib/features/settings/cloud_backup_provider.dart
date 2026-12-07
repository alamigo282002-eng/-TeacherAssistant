import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/google_auth_service.dart';
import '../../core/services/google_drive_cloud_service.dart';
import '../../core/utils/app_logger.dart';
import '../../core/utils/backup_crypto.dart';
import '../../data/repositories/backup_repository.dart';

/// نتيجة نجاح رفع نسخة احتياطية مشفّرة إلى Google Drive.
@immutable
class CloudBackupUploadResult {
  final CloudBackupFile uploaded;
  final BackupSummary summary;
  final int prunedCount;

  const CloudBackupUploadResult({
    required this.uploaded,
    required this.summary,
    required this.prunedCount,
  });
}

/// مزوّد الحالة للنسخ الاحتياطي السحابي المشفّر عبر Google Drive (`appDataFolder`).
///
/// يعمل وفق مبدأ Offline-First: فشل التهيئة أو انقطاع الشبكة لا يمنع تشغيل
/// التطبيق أو النسخ الاحتياطي المحلي بأي حال.
class CloudBackupProvider extends ChangeNotifier {
  final CloudAuthGateway _auth;
  final GoogleDriveBackupService _drive;
  final Future<SharedPreferences> Function() _prefsFactory;

  GoogleAccountSession? _account;
  List<CloudBackupFile> _cloudFiles = const [];
  DateTime? _lastCloudBackupAt;
  bool _initialized = false;
  bool _cloudPromptDismissed = false;
  bool _loadingAccount = false;
  bool _loadingFiles = false;
  bool _busyUpload = false;
  String? _activeRestoreFileId;
  String? _deletingFileId;
  String? _errorMessage;
  bool _disposed = false;

  CloudBackupProvider({
    required CloudAuthGateway auth,
    required GoogleDriveBackupService drive,
    Future<SharedPreferences> Function()? prefsFactory,
  })  : _auth = auth,
        _drive = drive,
        _prefsFactory = prefsFactory ?? SharedPreferences.getInstance;

  GoogleAccountSession? get account => _account;
  List<CloudBackupFile> get cloudFiles => _cloudFiles;
  DateTime? get lastCloudBackupAt => _lastCloudBackupAt;
  bool get initialized => _initialized;
  bool get cloudPromptDismissed => _cloudPromptDismissed;
  bool get isSignedIn => _account != null;
  bool get loadingAccount => _loadingAccount;
  bool get loadingFiles => _loadingFiles;
  bool get busyUpload => _busyUpload;
  String? get activeRestoreFileId => _activeRestoreFileId;
  String? get deletingFileId => _deletingFileId;
  bool get busyRestore => _activeRestoreFileId != null;
  bool get isBusy =>
      _loadingAccount ||
      _loadingFiles ||
      _busyUpload ||
      _activeRestoreFileId != null ||
      _deletingFileId != null;
  String? get errorMessage => _errorMessage;

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _safeNotify();
  }

  /// استعادة الجلسة المخفّفة وتاريخ آخر نسخ سحابي دون حجب بدء التشغيل.
  Future<void> initialize() async {
    if (_initialized || _loadingAccount) return;
    _loadingAccount = true;
    _safeNotify();

    try {
      await _loadPersistedMetadata();

      final restored = await _auth.restoreSession();
      _account = restored;
      if (restored != null) {
        await _persistAccountEmail(restored.email);
        await refreshBackups(promptIfNecessary: false, silent: true);
      } else {
        _cloudFiles = const [];
      }
      _initialized = true;
    } catch (e) {
      AppLogger.w(
        'Cloud backup initialization skipped cleanly: $e',
        tag: 'CloudBackupProvider',
        error: e,
      );
      _initialized = true;
    } finally {
      _loadingAccount = false;
      _safeNotify();
    }
  }

  /// تسجيل الدخول التفاعلي بحساب Google وجلب قائمة النسخ السحابية.
  Future<bool> signIn() async {
    if (isBusy) return false;
    _loadingAccount = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final session = await _auth.signInInteractive();
      if (session == null) {
        return false;
      }

      _account = session;
      _initialized = true;
      await _persistAccountEmail(session.email);
      _loadingAccount = false;
      _safeNotify();

      // طلب صلاحية `drive.appdata` وعرض النسخ السحابية فور تسجيل الدخول.
      await refreshBackups(promptIfNecessary: true, silent: false);
      return true;
    } on GoogleAuthException catch (e) {
      if (!e.isCanceled) {
        _errorMessage = e.userMessage;
      }
      AppLogger.w(
        'Google Sign-In failed: ${e.userMessage}',
        tag: 'CloudBackupProvider',
        error: e,
      );
      return false;
    } catch (e, st) {
      _errorMessage = 'تعذّر تسجيل الدخول بحساب Google، حاول مرة أخرى.';
      AppLogger.e(
        'Unexpected signIn error: $e',
        tag: 'CloudBackupProvider',
        error: e,
        stackTrace: st,
      );
      return false;
    } finally {
      _loadingAccount = false;
      _safeNotify();
    }
  }

  /// تحديث قائمة النسخ السحابية من مجلد التطبيق المخفي (`appDataFolder`).
  Future<void> refreshBackups({
    bool promptIfNecessary = false,
    bool silent = false,
  }) async {
    if (_account == null) {
      _cloudFiles = const [];
      _safeNotify();
      return;
    }

    _loadingFiles = true;
    if (!silent) {
      _errorMessage = null;
    }
    _safeNotify();

    try {
      final files = await _drive.listBackups(
        promptIfNecessary: promptIfNecessary,
      );
      _cloudFiles = List<CloudBackupFile>.unmodifiable(files);
    } on GoogleAuthException catch (e) {
      AppLogger.w(
        'Cloud list backups auth issue: ${e.userMessage}',
        tag: 'CloudBackupProvider',
        error: e,
      );
      if (!silent) {
        _errorMessage = e.isCanceled
            ? 'يلزم منح صلاحية مجلد التطبيقات في Google Drive لعرض النسخ.'
            : e.userMessage;
      }
    } on CloudDriveException catch (e) {
      AppLogger.w(
        'Cloud list backups error: ${e.userMessage}',
        tag: 'CloudBackupProvider',
        error: e,
      );
      if (!silent) {
        _errorMessage = e.userMessage;
      }
    } catch (e, st) {
      AppLogger.e(
        'Unexpected cloud list error: $e',
        tag: 'CloudBackupProvider',
        error: e,
        stackTrace: st,
      );
      if (!silent) {
        _errorMessage = 'تعذّر جلب النسخ السحابية، تأكد من الاتصال بالإنترنت.';
      }
    } finally {
      _loadingFiles = false;
      _safeNotify();
    }
  }

  /// تشفير قاعدة البيانات محليًا ثم رفعها كملف `.tutorlybak` إلى Google Drive.
  Future<CloudBackupUploadResult?> uploadBackup({
    required String password,
    int kdfIterations = BackupCrypto.defaultKdfIterations,
  }) async {
    if (isBusy) return null;

    if (_account == null) {
      final signedIn = await signIn();
      if (!signedIn || _account == null) {
        return null;
      }
    }

    _busyUpload = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final result = await _drive.uploadEncryptedBackup(
        password: password,
        kdfIterations: kdfIterations,
      );

      final now = DateTime.now();
      _lastCloudBackupAt = now;
      await _persistLastCloudBackupAt(now);

      final updatedList = <CloudBackupFile>[
        result.uploaded,
        ..._cloudFiles.where((file) => file.id != result.uploaded.id),
      ].take(GoogleDriveBackupService.maxRetainedBackups).toList();
      _cloudFiles = List<CloudBackupFile>.unmodifiable(updatedList);

      return CloudBackupUploadResult(
        uploaded: result.uploaded,
        summary: result.summary,
        prunedCount: result.prunedCount,
      );
    } on BackupCryptoException catch (e) {
      _errorMessage = e.userMessage;
      return null;
    } on GoogleAuthException catch (e) {
      _errorMessage = e.isCanceled
          ? 'تم إلغاء منح صلاحية Google Drive.'
          : e.userMessage;
      return null;
    } on CloudDriveException catch (e) {
      _errorMessage = e.userMessage;
      return null;
    } catch (e, st) {
      _errorMessage = 'حدث خطأ أثناء رفع النسخة المشفّرة إلى Google Drive.';
      AppLogger.e(
        'Unexpected uploadBackup error: $e',
        tag: 'CloudBackupProvider',
        error: e,
        stackTrace: st,
      );
      return null;
    } finally {
      _busyUpload = false;
      _safeNotify();
    }
  }

  /// تنزيل بايتات نسخة مشفّرة من السحابة للتحقق منها محليًا واستعادتها.
  Future<Uint8List?> downloadBackupBytes(String fileId) async {
    if (isBusy) return null;
    _activeRestoreFileId = fileId;
    _errorMessage = null;
    _safeNotify();

    try {
      return await _drive.downloadBackupBytes(fileId);
    } on GoogleAuthException catch (e) {
      _errorMessage = e.isCanceled
          ? 'تم إلغاء تخويل Google Drive.'
          : e.userMessage;
      return null;
    } on CloudDriveException catch (e) {
      _errorMessage = e.userMessage;
      return null;
    } catch (e, st) {
      _errorMessage = 'تعذّر تنزيل النسخة السحابية.';
      AppLogger.e(
        'Unexpected downloadBackupBytes error: $e',
        tag: 'CloudBackupProvider',
        error: e,
        stackTrace: st,
      );
      return null;
    } finally {
      _activeRestoreFileId = null;
      _safeNotify();
    }
  }

  /// حذف نسخة احتياطية محددة من السحابة (`appDataFolder`).
  Future<bool> deleteBackup(String fileId) async {
    if (isBusy) return false;
    _deletingFileId = fileId;
    _errorMessage = null;
    _safeNotify();

    try {
      await _drive.deleteBackup(fileId);
      _cloudFiles = List<CloudBackupFile>.unmodifiable(
        _cloudFiles.where((file) => file.id != fileId),
      );
      return true;
    } on GoogleAuthException catch (e) {
      _errorMessage = e.isCanceled
          ? 'تم إلغاء تخويل Google Drive.'
          : e.userMessage;
      return false;
    } on CloudDriveException catch (e) {
      _errorMessage = e.userMessage;
      return false;
    } catch (e, st) {
      _errorMessage = 'تعذّر حذف النسخة السحابية.';
      AppLogger.e(
        'Unexpected deleteBackup error: $e',
        tag: 'CloudBackupProvider',
        error: e,
        stackTrace: st,
      );
      return false;
    } finally {
      _deletingFileId = null;
      _safeNotify();
    }
  }

  /// تسجيل الخروج المحلي من حساب Google مع إبقاء النسخ السحابية كما هي.
  Future<void> signOut() async {
    if (isBusy) return;
    _loadingAccount = true;
    _errorMessage = null;
    _safeNotify();

    try {
      await _auth.signOut();
      _account = null;
      _cloudFiles = const [];
      await _persistAccountEmail(null);
    } catch (e) {
      _errorMessage = 'تعذّر تسجيل الخروج من الحساب، حاول مرة أخرى.';
      AppLogger.w(
        'Cloud signOut warning: $e',
        tag: 'CloudBackupProvider',
        error: e,
      );
    } finally {
      _loadingAccount = false;
      _safeNotify();
    }
  }

  /// فصل الحساب وإلغاء ربط الصلاحية من حساب Google.
  Future<void> disconnectAccount() async {
    if (isBusy) return;
    _loadingAccount = true;
    _errorMessage = null;
    _safeNotify();

    try {
      await _auth.disconnect();
      _account = null;
      _cloudFiles = const [];
      await _persistAccountEmail(null);
    } catch (e) {
      _errorMessage = 'تعذّر فصل الحساب، حاول مرة أخرى.';
      AppLogger.w(
        'Cloud disconnect warning: $e',
        tag: 'CloudBackupProvider',
        error: e,
      );
    } finally {
      _loadingAccount = false;
      _safeNotify();
    }
  }

  /// إخفاء تنبيه ربط حساب Google في الشاشة الرئيسية.
  Future<void> dismissCloudPrompt() async {
    if (_cloudPromptDismissed) return;
    _cloudPromptDismissed = true;
    _safeNotify();
    try {
      final prefs = await _prefsFactory();
      await prefs.setBool(AppConstants.prefCloudPromptDismissed, true);
    } catch (e) {
      AppLogger.w(
        'Failed saving cloud prompt dismissal: $e',
        tag: 'CloudBackupProvider',
      );
    }
  }

  Future<void> _loadPersistedMetadata() async {
    try {
      final prefs = await _prefsFactory();
      _cloudPromptDismissed =
          prefs.getBool(AppConstants.prefCloudPromptDismissed) ?? false;
      final rawDate = prefs.getString(AppConstants.prefCloudLastBackupAt);
      if (rawDate != null && rawDate.isNotEmpty) {
        _lastCloudBackupAt = DateTime.tryParse(rawDate);
      }
    } catch (e) {
      AppLogger.w(
        'Failed loading cloud backup metadata: $e',
        tag: 'CloudBackupProvider',
      );
    }
  }

  Future<void> _persistAccountEmail(String? email) async {
    try {
      final prefs = await _prefsFactory();
      if (email == null || email.trim().isEmpty) {
        await prefs.remove(AppConstants.prefCloudAccountEmail);
      } else {
        await prefs.setString(AppConstants.prefCloudAccountEmail, email);
      }
    } catch (e) {
      AppLogger.w(
        'Failed saving cloud email pref: $e',
        tag: 'CloudBackupProvider',
      );
    }
  }

  Future<void> _persistLastCloudBackupAt(DateTime timestamp) async {
    try {
      final prefs = await _prefsFactory();
      await prefs.setString(
        AppConstants.prefCloudLastBackupAt,
        timestamp.toIso8601String(),
      );
    } catch (e) {
      AppLogger.w(
        'Failed saving cloud last backup timestamp: $e',
        tag: 'CloudBackupProvider',
      );
    }
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
