import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../constants/app_constants.dart';
import '../utils/app_logger.dart';

/// تمثيل مبسّط وخالٍ من الاعتماد على تفاصيل الحزمة لحساب Google المتصل.
@immutable
class GoogleAccountSession {
  final String id;
  final String email;
  final String? displayName;
  final String? photoUrl;

  const GoogleAccountSession({
    required this.id,
    required this.email,
    this.displayName,
    this.photoUrl,
  });

  factory GoogleAccountSession.fromGoogleSignInAccount(
    GoogleSignInAccount account,
  ) {
    return GoogleAccountSession(
      id: account.id,
      email: account.email,
      displayName: account.displayName,
      photoUrl: account.photoUrl,
    );
  }
}

/// استثناء صريح لعمليات المصادقة وتخويل Google Drive.
class GoogleAuthException implements Exception {
  final String userMessage;
  final bool isCanceled;

  const GoogleAuthException(
    this.userMessage, {
    this.isCanceled = false,
  });

  @override
  String toString() => 'GoogleAuthException: $userMessage';
}

/// واجهة مجرّدة لبوابة مصادقة Google لتسهيل الاختبارات المعزولة دون شبكة.
abstract class CloudAuthGateway {
  Future<void> ensureInitialized();
  Future<GoogleAccountSession?> restoreSession();
  Future<GoogleAccountSession?> signInInteractive();
  Future<Map<String, String>?> getDriveAuthorizationHeaders({
    required bool promptIfNecessary,
  });
  Future<void> clearCachedAccessToken(String token);
  Future<void> signOut();
  Future<void> disconnect();
}

/// التنفيذ الفعلي لبوابة المصادقة عبر `google_sign_in` (`7.2.0`).
class GoogleAuthService implements CloudAuthGateway {
  static const List<String> driveScopes = <String>[
    AppConstants.googleDriveAppDataScope,
  ];

  final GoogleSignIn _googleSignIn;
  Future<void>? _initFuture;
  GoogleSignInAccount? _currentAccount;

  GoogleAuthService({GoogleSignIn? googleSignIn})
      : _googleSignIn = googleSignIn ?? GoogleSignIn.instance;

  @override
  Future<void> ensureInitialized() {
    _initFuture ??= _googleSignIn
        .initialize(
          clientId: kIsWeb ? AppConstants.googleWebClientId : null,
          serverClientId: kIsWeb ? null : AppConstants.googleWebClientId,
        )
        .catchError((Object e, StackTrace st) {
      _initFuture = null;
      Error.throwWithStackTrace(e, st);
    });
    return _initFuture!;
  }

  @override
  Future<GoogleAccountSession?> restoreSession() async {
    try {
      await ensureInitialized();
      final attempt = _googleSignIn.attemptLightweightAuthentication();
      if (attempt == null) return null;
      final account = await attempt;
      _currentAccount = account;
      return account != null
          ? GoogleAccountSession.fromGoogleSignInAccount(account)
          : null;
    } on GoogleSignInException catch (e) {
      AppLogger.w(
        'Lightweight Google Sign-In failed (${e.code})',
        tag: 'GoogleAuth',
        error: e,
      );
      return null;
    } catch (e) {
      AppLogger.w(
        'Failed to restore Google session: $e',
        tag: 'GoogleAuth',
      );
      return null;
    }
  }

  @override
  Future<GoogleAccountSession?> signInInteractive() async {
    await ensureInitialized();
    if (!_googleSignIn.supportsAuthenticate()) {
      throw const GoogleAuthException(
        'تسجيل الدخول التفاعلي غير مدعوم مباشرة على هذه المنصة',
      );
    }

    try {
      final account = await _googleSignIn.authenticate(
        scopeHint: driveScopes,
      );
      _currentAccount = account;
      return GoogleAccountSession.fromGoogleSignInAccount(account);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      AppLogger.w(
        'Google authenticate error (${e.code}): ${e.description}',
        tag: 'GoogleAuth',
        error: e,
      );
      throw GoogleAuthException(_mapSignInException(e));
    } catch (e, stack) {
      AppLogger.e(
        'Unexpected Google Sign-In failure',
        tag: 'GoogleAuth',
        error: e,
        stackTrace: stack,
      );
      throw const GoogleAuthException(
        'تعذر تسجيل الدخول بحساب Google، يرجى التحقق من الاتصال بالإنترنت',
      );
    }
  }

  @override
  Future<Map<String, String>?> getDriveAuthorizationHeaders({
    required bool promptIfNecessary,
  }) async {
    await ensureInitialized();
    final authClient =
        _currentAccount?.authorizationClient ?? _googleSignIn.authorizationClient;

    try {
      return await authClient.authorizationHeaders(
        driveScopes,
        promptIfNecessary: promptIfNecessary,
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      AppLogger.w(
        'Google Drive scope authorization failed (${e.code}): ${e.description}',
        tag: 'GoogleAuth',
        error: e,
      );
      throw GoogleAuthException(_mapSignInException(e));
    }
  }

  @override
  Future<void> clearCachedAccessToken(String token) async {
    if (token.isEmpty) return;
    try {
      await ensureInitialized();
      final authClient =
          _currentAccount?.authorizationClient ?? _googleSignIn.authorizationClient;
      await authClient.clearAuthorizationToken(accessToken: token);
    } catch (_) {}
  }

  @override
  Future<void> signOut() async {
    await ensureInitialized();
    _currentAccount = null;
    await _googleSignIn.signOut();
  }

  @override
  Future<void> disconnect() async {
    await ensureInitialized();
    _currentAccount = null;
    await _googleSignIn.disconnect();
  }

  String _mapSignInException(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.canceled:
      case GoogleSignInExceptionCode.interrupted:
        return 'تم إلغاء العملية';
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        return 'إعدادات عميل Google Cloud غير مكتملة لهذا الإصدار';
      case GoogleSignInExceptionCode.uiUnavailable:
        return 'تعذر عرض نافذة تسجيل الدخول حاليًا';
      case GoogleSignInExceptionCode.userMismatch:
        return 'الحساب المختار لا يطابق الجلسة الحالية';
      case GoogleSignInExceptionCode.unknownError:
        return 'حدث خطأ أثناء الاتصال بحساب Google، يرجى المحاولة مرة أخرى';
    }
  }
}
