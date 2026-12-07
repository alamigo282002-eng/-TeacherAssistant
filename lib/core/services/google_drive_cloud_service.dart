import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/app_logger.dart';
import '../utils/backup_crypto.dart';
import '../../data/repositories/backup_repository.dart';
import 'backup_manager.dart';
import 'google_auth_service.dart';

/// بيانات ملف نسخة احتياطية محفوظة داخل مجلد التطبيق المخفي على Google Drive (`appDataFolder`).
@immutable
class CloudBackupFile {
  final String id;
  final String name;
  final int sizeBytes;
  final DateTime createdTime;

  const CloudBackupFile({
    required this.id,
    required this.name,
    required this.sizeBytes,
    required this.createdTime,
  });

  factory CloudBackupFile.fromDriveJson(Map<String, dynamic> map) {
    final rawSize = map['size'];
    final parsedSize = rawSize is int
        ? rawSize
        : int.tryParse(rawSize?.toString() ?? '') ?? 0;

    final rawDate = (map['modifiedTime'] ?? map['createdTime'])?.toString();
    final parsedDate =
        rawDate != null ? (DateTime.tryParse(rawDate) ?? DateTime.now()) : DateTime.now();

    return CloudBackupFile(
      id: (map['id'] ?? '').toString(),
      name: (map['name'] ?? 'tutorly_backup.tutorlybak').toString(),
      sizeBytes: parsedSize,
      createdTime: parsedDate.toUtc(),
    );
  }
}

/// استثناء واضح لعمليات الرفع والاستعادة من Google Drive.
class CloudDriveException implements Exception {
  final String userMessage;
  final int? statusCode;

  const CloudDriveException(this.userMessage, {this.statusCode});

  @override
  String toString() => 'CloudDriveException($statusCode): $userMessage';
}

/// خدمة النسخ الاحتياطي السحابي المشفّر عبر Google Drive AppData API v3.
///
/// تعمل بنظام Zero-Knowledge: لا يُرفع إلا ملف `.tutorlybak` مشفّرًا محليًا
/// بـ AES-256-GCM + PBKDF2، مع الاحتفاظ بأحدث [maxRetainedBackups] نسخ في السحابة.
class GoogleDriveBackupService {
  static const String _driveFilesBaseUrl = 'https://www.googleapis.com/drive/v3/files';
  static const String _driveUploadBaseUrl =
      'https://www.googleapis.com/upload/drive/v3/files';
  static const int maxRetainedBackups = 5;
  static const Duration _requestTimeout = Duration(seconds: 45);

  final CloudAuthGateway _auth;
  final LocalBackupService _localBackupService;
  final http.Client _httpClient;

  GoogleDriveBackupService({
    required CloudAuthGateway auth,
    LocalBackupService? localBackupService,
    http.Client? httpClient,
  })  : _auth = auth,
        _localBackupService = localBackupService ?? LocalBackupService(),
        _httpClient = httpClient ?? http.Client();

  /// جلب قائمة النسخ الاحتياطية المشفّرة الموجودة في `appDataFolder`.
  Future<List<CloudBackupFile>> listBackups({
    bool promptIfNecessary = false,
  }) async {
    final response = await _sendAuthorized(
      promptIfNecessary: promptIfNecessary,
      buildRequest: (headers) {
        final uri = Uri.parse(_driveFilesBaseUrl).replace(
          queryParameters: <String, String>{
            'spaces': 'appDataFolder',
            'fields': 'files(id,name,size,createdTime,modifiedTime)',
            'orderBy': 'createdTime desc',
            'pageSize': '25',
            'q': 'trashed = false',
          },
        );
        return _httpClient.get(uri, headers: headers);
      },
    );

    if (response.statusCode != 200) {
      throw _mapHttpError(response);
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      return const <CloudBackupFile>[];
    }
    final files = decoded['files'];
    if (files is! List) return const <CloudBackupFile>[];

    return files
        .whereType<Map>()
        .map((m) => CloudBackupFile.fromDriveJson(Map<String, dynamic>.from(m)))
        .where((f) => f.id.isNotEmpty)
        .toList(growable: false);
  }

  /// إنشاء نسخة احتياطية محلية مشفّرة بكلمة المرور ورفعها إلى Google Drive (`appDataFolder`).
  Future<({CloudBackupFile uploaded, BackupSummary summary, int prunedCount})>
      uploadEncryptedBackup({
    required String password,
    int kdfIterations = BackupCrypto.defaultKdfIterations,
  }) async {
    final fileName = LocalBackupService.buildBackupFileName();
    final created = await _localBackupService.createEncryptedBackupBytes(
      password: password,
      kdfIterations: kdfIterations,
    );

    final boundary = 'tutorly_bak_${DateTime.now().microsecondsSinceEpoch}';
    final multipartBody = _buildMultipartBody(
      boundary: boundary,
      metadataJson: jsonEncode(<String, dynamic>{
        'name': fileName,
        'parents': <String>['appDataFolder'],
        'mimeType': 'application/octet-stream',
      }),
      fileBytes: created.bytes,
    );

    final response = await _sendAuthorized(
      promptIfNecessary: true,
      buildRequest: (headers) {
        final uri = Uri.parse(_driveUploadBaseUrl).replace(
          queryParameters: <String, String>{
            'uploadType': 'multipart',
            'fields': 'id,name,size,createdTime,modifiedTime',
          },
        );
        return _httpClient.post(
          uri,
          headers: <String, String>{
            ...headers,
            'Content-Type': 'multipart/related; boundary=$boundary',
          },
          body: multipartBody,
        );
      },
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw _mapHttpError(response);
    }

    final decoded =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final uploadedFile = CloudBackupFile.fromDriveJson(decoded);
    await _localBackupService.repository.markLastBackupAt();

    // حذف النسخ الأقدم من [maxRetainedBackups] بعد نجاح رفع النسخة الجديدة
    int pruned = 0;
    try {
      final allFiles = await listBackups(promptIfNecessary: false);
      if (allFiles.length > maxRetainedBackups) {
        for (final stale in allFiles.skip(maxRetainedBackups)) {
          if (stale.id == uploadedFile.id) continue;
          await deleteBackup(stale.id);
          pruned++;
        }
      }
    } catch (e) {
      AppLogger.w(
        'Cloud backup uploaded but retention pruning skipped: $e',
        tag: 'GoogleDriveBackup',
      );
    }

    AppLogger.i(
      'Uploaded encrypted backup "${uploadedFile.name}" (${created.bytes.length} B), pruned=$pruned',
      tag: 'GoogleDriveBackup',
    );
    return (
      uploaded: uploadedFile,
      summary: created.summary,
      prunedCount: pruned,
    );
  }

  /// تنزيل بايتات نسخة مشفّرة من Google Drive لمعاينتها ثم استعادتها.
  Future<Uint8List> downloadBackupBytes(String fileId) async {
    final response = await _sendAuthorized(
      promptIfNecessary: true,
      buildRequest: (headers) {
        final uri = Uri.parse('$_driveFilesBaseUrl/$fileId').replace(
          queryParameters: const <String, String>{'alt': 'media'},
        );
        return _httpClient.get(uri, headers: headers);
      },
    );

    if (response.statusCode != 200) {
      throw _mapHttpError(response);
    }
    if (response.bodyBytes.isEmpty) {
      throw const CloudDriveException('الملف السحابي فارغ أو غير صالح');
    }
    return response.bodyBytes;
  }

  /// حذف نسخة احتياطية محددة من `appDataFolder`.
  Future<void> deleteBackup(String fileId) async {
    final response = await _sendAuthorized(
      promptIfNecessary: true,
      buildRequest: (headers) {
        final uri = Uri.parse('$_driveFilesBaseUrl/$fileId');
        return _httpClient.delete(uri, headers: headers);
      },
    );

    if (response.statusCode != 200 &&
        response.statusCode != 204 &&
        response.statusCode != 404) {
      throw _mapHttpError(response);
    }
  }

  Future<http.Response> _sendAuthorized({
    required bool promptIfNecessary,
    required Future<http.Response> Function(Map<String, String> headers)
        buildRequest,
  }) async {
    var headers = await _auth.getDriveAuthorizationHeaders(
      promptIfNecessary: promptIfNecessary,
    );
    if (headers == null) {
      throw const CloudDriveException(
        'يرجى منح صلاحية Google Drive لحفظ واستعادة النسخ الاحتياطية',
      );
    }

    try {
      var response = await buildRequest(headers).timeout(_requestTimeout);
      if (response.statusCode == 401) {
        final rawAuth = headers['Authorization'] ?? '';
        final oldToken = rawAuth.startsWith('Bearer ')
            ? rawAuth.substring(7).trim()
            : '';
        await _auth.clearCachedAccessToken(oldToken);

        headers = await _auth.getDriveAuthorizationHeaders(
          promptIfNecessary: promptIfNecessary,
        );
        if (headers == null) {
          throw const CloudDriveException(
            'انتهت جلسة Google، يرجى تسجيل الدخول مرة أخرى',
            statusCode: 401,
          );
        }
        response = await buildRequest(headers).timeout(_requestTimeout);
      }
      return response;
    } on CloudDriveException {
      rethrow;
    } on GoogleAuthException catch (e) {
      throw CloudDriveException(e.userMessage);
    } on TimeoutException {
      throw const CloudDriveException(
        'انتهى وقت الاتصال بخدمة Google Drive، تأكد من سرعة الإنترنت',
      );
    } on SocketException {
      throw const CloudDriveException(
        'لا يوجد اتصال بالإنترنت حاليًا',
      );
    } on http.ClientException {
      throw const CloudDriveException(
        'تعذر الاتصال بخوادم Google Drive حاليًا',
      );
    }
  }

  Uint8List _buildMultipartBody({
    required String boundary,
    required String metadataJson,
    required Uint8List fileBytes,
  }) {
    final builder = BytesBuilder(copy: false);
    builder.add(
      utf8.encode(
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$metadataJson\r\n'
        '--$boundary\r\n'
        'Content-Type: application/octet-stream\r\n\r\n',
      ),
    );
    builder.add(fileBytes);
    builder.add(utf8.encode('\r\n--$boundary--\r\n'));
    return builder.toBytes();
  }

  CloudDriveException _mapHttpError(http.Response response) {
    switch (response.statusCode) {
      case 401:
        return const CloudDriveException(
          'انتهت صلاحية جلسة Google، يرجى إعادة المحاولة أو تسجيل الدخول',
          statusCode: 401,
        );
      case 403:
        return const CloudDriveException(
          'صلاحية Google Drive غير مفعّلة أو مساحة التخزين ممتلئة',
          statusCode: 403,
        );
      case 404:
        return const CloudDriveException(
          'لم يتم العثور على الملف السحابي المطلوب',
          statusCode: 404,
        );
      case 429:
        return const CloudDriveException(
          'تم إرسال طلبات متكررة بسرعة، يرجى المحاولة بعد قليل',
          statusCode: 429,
        );
      default:
        return CloudDriveException(
          'تعذر إتمام العملية على Google Drive (رمز ${response.statusCode})',
          statusCode: response.statusCode,
        );
    }
  }
}
