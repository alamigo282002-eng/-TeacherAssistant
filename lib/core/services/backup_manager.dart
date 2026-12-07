import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/repositories/backup_repository.dart';
import '../utils/app_logger.dart';
import '../utils/backup_crypto.dart';

/// نتيجة عملية إنشاء نسخة احتياطية وتصديرها.
class BackupExportResult {
  final String fileName;
  final int byteLength;
  final BackupSummary summary;
  final String? savedPath;
  final bool shared;
  final bool cancelled;

  const BackupExportResult({
    required this.fileName,
    required this.byteLength,
    required this.summary,
    this.savedPath,
    this.shared = false,
    this.cancelled = false,
  });
}

/// بيانات ملف نسخة احتياطية مُختار من الجهاز قبل فك التشفير.
class PickedBackupFile {
  final String fileName;
  final Uint8List bytes;

  const PickedBackupFile({
    required this.fileName,
    required this.bytes,
  });
}

Uint8List _encryptSnapshotInIsolate(
  ({Map<String, dynamic> payload, String password, int iterations}) args,
) {
  return BackupCrypto.encryptJsonPayload(
    args.payload,
    args.password,
    iterations: args.iterations,
  );
}

Map<String, dynamic> _decryptSnapshotInIsolate(
  ({Uint8List encryptedBytes, String password}) args,
) {
  return BackupCrypto.decryptJsonPayload(
    args.encryptedBytes,
    args.password,
  );
}

/// خدمة النسخ الاحتياطي المحلي المشفّر (Offline-First · PBKDF2 + AES-256-GCM).
class LocalBackupService {
  static const String fileExtension = 'tutorlybak';

  final BackupRepository _repository;
  final bool _runCryptoInIsolate;

  LocalBackupService({
    BackupRepository? repository,
    @visibleForTesting bool runCryptoInIsolate = true,
  })  : _repository = repository ?? BackupRepository(),
        _runCryptoInIsolate = runCryptoInIsolate;

  BackupRepository get repository => _repository;

  /// توليد اسم ملف نسخة احتياطية نظيف ومميز بالتاريخ والوقت.
  static String buildBackupFileName([DateTime? timestamp]) {
    final dt = (timestamp ?? DateTime.now()).toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    final datePart = '${dt.year}-${two(dt.month)}-${two(dt.day)}';
    final timePart = '${two(dt.hour)}-${two(dt.minute)}';
    return 'tutorly_backup_${datePart}_$timePart.$fileExtension';
  }

  /// إنشاء بايتات النسخة الاحتياطية المشفّرة مع تنفيذ PBKDF2/AES-GCM في Isolate.
  Future<({Uint8List bytes, BackupSummary summary})> createEncryptedBackupBytes({
    required String password,
    int kdfIterations = BackupCrypto.defaultKdfIterations,
  }) async {
    if (!BackupCrypto.isValidBackupPassword(password)) {
      throw const BackupCryptoException(
        BackupCryptoError.passwordTooShort,
        'يجب أن تتكون كلمة المرور من 6 أحرف على الأقل',
      );
    }

    final snapshot = await _repository.createSnapshot();
    final payload = snapshot.toJsonMap();
    final encrypted = _runCryptoInIsolate
        ? await compute(
            _encryptSnapshotInIsolate,
            (
              payload: payload,
              password: password,
              iterations: kdfIterations,
            ),
          )
        : BackupCrypto.encryptJsonPayload(
            payload,
            password,
            iterations: kdfIterations,
          );
    return (bytes: encrypted, summary: snapshot.summary);
  }

  /// إنشاء النسخة المشفّرة وحفظها عبر منتقي النظام في ذاكرة الجهاز أو Downloads.
  Future<BackupExportResult> exportAndSaveToDevice({
    required String password,
    int kdfIterations = BackupCrypto.defaultKdfIterations,
  }) async {
    final fileName = buildBackupFileName();
    final created = await createEncryptedBackupBytes(
      password: password,
      kdfIterations: kdfIterations,
    );

    final savedPath = await FilePicker.saveFile(
      dialogTitle: 'حفظ النسخة الاحتياطية المشفّرة',
      fileName: fileName,
      type: FileType.any,
      bytes: created.bytes,
    );

    if (savedPath == null || savedPath.trim().isEmpty) {
      return BackupExportResult(
        fileName: fileName,
        byteLength: created.bytes.length,
        summary: created.summary,
        cancelled: true,
      );
    }

    if (!kIsWeb &&
        !savedPath.startsWith('content://') &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      final outFile = File(savedPath);
      if (!outFile.existsSync() || outFile.lengthSync() == 0) {
        await outFile.writeAsBytes(created.bytes, flush: true);
      }
    }

    await _repository.markLastBackupAt();
    AppLogger.i(
      'Saved encrypted backup "$fileName" (${created.bytes.length} bytes)',
      tag: 'LocalBackup',
    );

    return BackupExportResult(
      fileName: fileName,
      byteLength: created.bytes.length,
      summary: created.summary,
      savedPath: savedPath,
    );
  }

  /// إنشاء النسخة المشفّرة ومشاركتها عبر تطبيقات النظام (Drive / واتساب / ملفات).
  Future<BackupExportResult> exportAndShare({
    required String password,
    int kdfIterations = BackupCrypto.defaultKdfIterations,
  }) async {
    final fileName = buildBackupFileName();
    final created = await createEncryptedBackupBytes(
      password: password,
      kdfIterations: kdfIterations,
    );

    final XFile xFile;
    if (kIsWeb) {
      xFile = XFile.fromData(
        created.bytes,
        mimeType: 'application/octet-stream',
        name: fileName,
      );
    } else {
      final tempDir = await getTemporaryDirectory();
      final tempFile = File('${tempDir.path}/$fileName');
      await tempFile.writeAsBytes(created.bytes, flush: true);
      xFile = XFile(
        tempFile.path,
        mimeType: 'application/octet-stream',
        name: fileName,
      );
    }

    final shareResult = await SharePlus.instance.share(
      ShareParams(
        files: [xFile],
        subject: 'نسخة احتياطية مشفرة - Tutorly',
        text: 'نسخة احتياطية مشفرة لبيانات تطبيق Tutorly ($fileName)',
      ),
    );

    final wasDismissed = shareResult.status == ShareResultStatus.dismissed;
    if (!wasDismissed) {
      await _repository.markLastBackupAt();
    }

    AppLogger.i(
      'Shared encrypted backup "$fileName" status=${shareResult.status}',
      tag: 'LocalBackup',
    );

    return BackupExportResult(
      fileName: fileName,
      byteLength: created.bytes.length,
      summary: created.summary,
      shared: !wasDismissed,
      cancelled: wasDismissed,
    );
  }

  /// اختيار ملف نسخة احتياطية من الجهاز وقراءة بايتاته بأمان.
  Future<PickedBackupFile?> pickBackupFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.any,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;

    final picked = result.files.single;
    Uint8List? bytes = picked.bytes;
    if (bytes == null && !kIsWeb && picked.path != null) {
      bytes = await File(picked.path!).readAsBytes();
    }
    if (bytes == null || bytes.isEmpty) {
      throw const BackupCryptoException(
        BackupCryptoError.emptyPayload,
        'تعذر قراءة الملف المختار أو أنه فارغ',
      );
    }

    return PickedBackupFile(
      fileName: picked.name,
      bytes: bytes,
    );
  }

  /// فك تشفير ومعاينة محتويات ملف النسخة الاحتياطية دون أي تعديل على البيانات الحالية.
  Future<BackupSnapshot> previewEncryptedBackup({
    required Uint8List encryptedBytes,
    required String password,
  }) async {
    final rawMap = _runCryptoInIsolate
        ? await compute(
            _decryptSnapshotInIsolate,
            (encryptedBytes: encryptedBytes, password: password),
          )
        : BackupCrypto.decryptJsonPayload(encryptedBytes, password);
    return _repository.parseAndValidateSnapshot(rawMap);
  }

  /// فك التشفير والتحقق ثم الاستعادة الذرية الكاملة إلى SQLite وSharedPreferences.
  Future<BackupSummary> restoreFromEncryptedBytes({
    required Uint8List encryptedBytes,
    required String password,
  }) async {
    final snapshot = await previewEncryptedBackup(
      encryptedBytes: encryptedBytes,
      password: password,
    );
    final summary = await _repository.restoreSnapshot(snapshot);
    AppLogger.i(
      'Restored encrypted backup (${summary.totalRecords} DB rows, ${summary.onlineQuizDrafts} quiz drafts)',
      tag: 'LocalBackup',
    );
    return summary;
  }
}
