import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils/security_helper.dart';
import '../../data/models/app_lock_model.dart';
import '../../data/repositories/app_lock_repository.dart';

class LockProvider extends ChangeNotifier {
  final AppLockRepository _repo = AppLockRepository();
  AppLockModel _settings = AppLockModel();
  bool _isUnlocked = false;
  bool _initialized = false;
  bool _isAuthenticating = false;
  DateTime? _lastBackgroundedTime;
  DateTime? _lastUnlockedTime;
  int _failedAttempts = 0;
  DateTime? _lockoutUntil;

  AppLockModel get settings => _settings;
  bool get isLockEnabled => _settings.isEnabled;
  bool get useBiometric => _settings.useBiometric;
  bool get isLocked => _settings.isEnabled && !_isUnlocked;
  bool get isUnlocked => _isUnlocked;
  bool get initialized => _initialized;
  bool get isAuthenticating => _isAuthenticating;
  int get failedAttempts => _failedAttempts;
  bool get isTemporarilyLockedOut =>
      _lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!);
  int get remainingLockoutSeconds =>
      isTemporarilyLockedOut ? _lockoutUntil!.difference(DateTime.now()).inSeconds : 0;
  bool get isPinConfigured => _settings.pinHash != null && _settings.pinHash!.isNotEmpty;
  String? get securityQuestion => _settings.securityQuestion;
  bool get hasSecurityQuestion =>
      _settings.securityQuestion != null && _settings.securityQuestion!.trim().isNotEmpty;

  void setAuthenticating(bool value) {
    _isAuthenticating = value;
    if (value) {
      _lastBackgroundedTime = null;
    }
  }

  /// تحميل الإعدادات والترحيل التلقائي لـ Salted Hash في حال وجود بيانات قديمة
  Future<void> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final prefEnabled = prefs.getBool('app_lock_enabled');
      final prefHash = prefs.getString('app_lock_pin_hash');
      final legacyPrefPin = prefs.getString('app_lock_pin'); // للترحيل القديم
      final prefSalt = prefs.getString('app_lock_salt');
      final prefBio = prefs.getBool('app_lock_biometric');
      final prefSecQ = prefs.getString('app_lock_sec_q');
      final prefSecAHash = prefs.getString('app_lock_sec_a_hash');
      final legacyPrefSecA = prefs.getString('app_lock_sec_a'); // للترحيل القديم

      final dbSettings = await _repo.getLockSettings();

      final effectiveEnabled = dbSettings.isEnabled || (prefEnabled ?? false);
      String? effectiveSalt = dbSettings.salt ?? prefSalt;
      String? effectivePinHash = dbSettings.pinHash ?? prefHash;
      String? effectiveSecQ = dbSettings.securityQuestion ?? prefSecQ;
      String? effectiveSecAHash = dbSettings.securityAnswerHash ?? prefSecAHash;

      // -------------------------------------------------------------
      // ترحيل تلقائي (Auto-Migration) إذا كان الرمز قديماً بدون Salt
      // -------------------------------------------------------------
      bool needsMigration = false;

      // 1. إذا كان لا يوجد Salt وموجود رمز PIN (سواء في DB أو SharedPreferences)
      if (effectiveEnabled && (effectiveSalt == null || effectiveSalt.isEmpty)) {
        effectiveSalt = SecurityHelper.generateSalt();
        needsMigration = true;

        final rawPin = dbSettings.pinHash ?? legacyPrefPin;
        if (rawPin != null && rawPin.isNotEmpty) {
          // إذا كان الرمز القديم غير مشفر بـ SHA-256 (طوله ليس 64 حرفاً سداسياً)
          if (rawPin.length != 64) {
            effectivePinHash = SecurityHelper.hashPin(rawPin, effectiveSalt);
          } else {
            effectivePinHash = rawPin;
          }
        }
      }

      // 2. ترحيل إجابة سؤال الأمان
      if (effectiveSalt != null && effectiveSalt.isNotEmpty) {
        final rawAnswer = dbSettings.securityAnswer ?? legacyPrefSecA;
        if (rawAnswer != null && rawAnswer.isNotEmpty && (effectiveSecAHash == null || effectiveSecAHash.isEmpty)) {
          if (rawAnswer.length != 64) {
            effectiveSecAHash = SecurityHelper.hashAnswer(rawAnswer, effectiveSalt);
          } else {
            effectiveSecAHash = rawAnswer;
          }
          needsMigration = true;
        }
      }

      _settings = AppLockModel(
        isEnabled: effectiveEnabled,
        pinHash: effectivePinHash,
        salt: effectiveSalt,
        useBiometric: dbSettings.useBiometric || (prefBio ?? false),
        securityQuestion: effectiveSecQ,
        securityAnswerHash: effectiveSecAHash,
      );

      // حفظ الترحيل ومسح النصوص الصريحة من SharedPreferences فوراً
      if (needsMigration) {
        await _persistSettings(_settings);
        await prefs.remove('app_lock_pin');
        await prefs.remove('app_lock_sec_a');
      }
    } catch (_) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final isEn = prefs.getBool('app_lock_enabled') ?? false;
        final salt = prefs.getString('app_lock_salt');
        final pinHash = prefs.getString('app_lock_pin_hash');
        final bio = prefs.getBool('app_lock_biometric') ?? false;
        final secQ = prefs.getString('app_lock_sec_q');
        final secAHash = prefs.getString('app_lock_sec_a_hash');
        _settings = AppLockModel(
          isEnabled: isEn,
          pinHash: pinHash,
          salt: salt,
          useBiometric: bio,
          securityQuestion: secQ,
          securityAnswerHash: secAHash,
        );
      } catch (_) {}
    }

    _initialized = true;
    notifyListeners();
  }

  /// تفعيل القفل وحفظ الـ PIN وسؤال الأمان مشفرين
  Future<void> enableLock({
    required String pin,
    required bool useBiometric,
    String? securityQuestion,
    String? securityAnswer,
  }) async {
    final salt = SecurityHelper.generateSalt();
    final pinHash = SecurityHelper.hashPin(pin, salt);
    final secAnswerHash = (securityAnswer != null && securityAnswer.trim().isNotEmpty)
        ? SecurityHelper.hashAnswer(securityAnswer, salt)
        : null;

    _settings = _settings.copyWith(
      isEnabled: true,
      pinHash: pinHash,
      salt: salt,
      useBiometric: useBiometric,
      securityQuestion: securityQuestion,
      securityAnswerHash: secAnswerHash,
      securityAnswer: null, // منع حفظ النص الصريح
    );

    await _persistSettings(_settings);

    _isUnlocked = true;
    notifyListeners();
  }

  /// تعطيل قفل التطبيق ومسح البيانات المشفرة
  Future<void> disableLock() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('app_lock_enabled', false);
      await prefs.remove('app_lock_pin_hash');
      await prefs.remove('app_lock_salt');
      await prefs.remove('app_lock_pin'); // تنظيف القديم
      await prefs.setBool('app_lock_biometric', false);
      await prefs.remove('app_lock_sec_q');
      await prefs.remove('app_lock_sec_a_hash');
      await prefs.remove('app_lock_sec_a'); // تنظيف القديم
    } catch (_) {}

    try {
      await _repo.clearLock();
    } catch (_) {}

    _settings = AppLockModel(isEnabled: false, pinHash: null, salt: null, useBiometric: false);
    _isUnlocked = true;
    notifyListeners();
  }

  /// تغيير رمز PIN مع إعادة توليد Salt جديد لزيادة الأمان
  Future<void> updatePin(String newPin) async {
    final newSalt = SecurityHelper.generateSalt();
    final newPinHash = SecurityHelper.hashPin(newPin, newSalt);

    _settings = _settings.copyWith(
      pinHash: newPinHash,
      salt: newSalt,
    );

    await _persistSettings(_settings);
    notifyListeners();
  }

  /// تبديل حالة الفتح بالبصمة
  Future<void> setBiometric(bool enabled) async {
    _settings = _settings.copyWith(useBiometric: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('app_lock_biometric', enabled);
    } catch (_) {}

    try {
      await _repo.saveLockSettings(_settings);
    } catch (_) {}

    notifyListeners();
  }

  /// التحقق من صحة رمز PIN القديم (مستخدم في شاشة الإعدادات لتغيير الرمز دون كشف الـ PIN)
  bool verifyOldPin(String oldPin) {
    if (_settings.pinHash == null || _settings.salt == null) return false;
    return SecurityHelper.verifyPin(
      inputPin: oldPin,
      salt: _settings.salt!,
      expectedHash: _settings.pinHash!,
    );
  }

  void _markUnlocked() {
    _isUnlocked = true;
    _lastBackgroundedTime = null;
    _lastUnlockedTime = DateTime.now();
    _isAuthenticating = false;
    notifyListeners();
  }

  /// محاولة فتح التطبيق بالرمز المشفر مع الحماية من التخمين المتكرر (Rate-Limiting)
  bool unlockWithPin(String pin) {
    if (isTemporarilyLockedOut) {
      return false;
    }

    if (_settings.pinHash == null || _settings.salt == null) {
      return false;
    }
    final isValid = SecurityHelper.verifyPin(
      inputPin: pin,
      salt: _settings.salt!,
      expectedHash: _settings.pinHash!,
    );

    if (isValid) {
      _failedAttempts = 0;
      _lockoutUntil = null;
      _markUnlocked();
      return true;
    }

    _failedAttempts++;
    if (_failedAttempts >= 10) {
      _lockoutUntil = DateTime.now().add(const Duration(minutes: 5));
    } else if (_failedAttempts >= 5) {
      _lockoutUntil = DateTime.now().add(const Duration(seconds: 30));
    }
    notifyListeners();
    return false;
  }

  /// التحقق من إجابة سؤال الأمان المشفرة
  bool verifySecurityAnswer(String answer) {
    if (_settings.securityAnswerHash == null || _settings.salt == null) {
      return false;
    }
    return SecurityHelper.verifyAnswer(
      inputAnswer: answer,
      salt: _settings.salt!,
      expectedHash: _settings.securityAnswerHash!,
    );
  }

  /// إعادة تعيين الرمز عبر سؤال الأمان
  Future<bool> resetPinWithSecurityAnswer({
    required String answer,
    required String newPin,
  }) async {
    if (verifySecurityAnswer(answer)) {
      _failedAttempts = 0;
      _lockoutUntil = null;
      await updatePin(newPin);
      _markUnlocked();
      return true;
    }
    return false;
  }

  /// فتح التطبيق بعد نجاح التحقق البيومتري من الشاشة
  void unlockBiometric() {
    _failedAttempts = 0;
    _lockoutUntil = null;
    _markUnlocked();
  }

  void unlockDirectly() {
    _failedAttempts = 0;
    _lockoutUntil = null;
    _markUnlocked();
  }

  /// قفل التطبيق فورياً
  void lock() {
    if (_settings.isEnabled && !_isAuthenticating) {
      _isUnlocked = false;
      _lastBackgroundedTime = null;
      notifyListeners();
    }
  }

  /// استجابة لدورة حياة التطبيق عند الدخول في الخلفية
  void onAppBackgrounded() {
    // عدم تسجيل توقيت الخلفية إذا كان التحقق البيومتري نشطاً أو إذا لم يكن التطبيق مفتوحاً
    if (_isAuthenticating || !_isUnlocked) return;
    _lastBackgroundedTime = DateTime.now();
  }

  /// استجابة لدورة حياة التطبيق عند العودة للواجهة
  void onAppResumed() {
    if (_isAuthenticating) {
      _lastBackgroundedTime = null;
      return;
    }

    if (_settings.isEnabled && _isUnlocked && _lastBackgroundedTime != null) {
      final diff = DateTime.now().difference(_lastBackgroundedTime!);
      // فترة سماح: عدم القفل إذا تم الفتح حديثاً خلال آخر 15 ثانية
      final recentlyUnlocked = _lastUnlockedTime != null &&
          DateTime.now().difference(_lastUnlockedTime!).inSeconds < 15;

      // قفل التطبيق عند الخروج الفعلي للخلفية لمدة تتجاوز 45 ثانية
      if (diff.inSeconds >= 45 && !recentlyUnlocked) {
        lock();
      }
    }
    _lastBackgroundedTime = null;
  }

  // -------------------------------------------------------------
  // المزامنة والحفظ في SQLite و SharedPreferences
  // -------------------------------------------------------------
  Future<void> _persistSettings(AppLockModel model) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('app_lock_enabled', model.isEnabled);
      if (model.pinHash != null) {
        await prefs.setString('app_lock_pin_hash', model.pinHash!);
      }
      if (model.salt != null) {
        await prefs.setString('app_lock_salt', model.salt!);
      }
      await prefs.setBool('app_lock_biometric', model.useBiometric);
      if (model.securityQuestion != null && model.securityQuestion!.isNotEmpty) {
        await prefs.setString('app_lock_sec_q', model.securityQuestion!);
      }
      if (model.securityAnswerHash != null && model.securityAnswerHash!.isNotEmpty) {
        await prefs.setString('app_lock_sec_a_hash', model.securityAnswerHash!);
      }
    } catch (_) {}

    try {
      await _repo.saveLockSettings(model);
    } catch (_) {}
  }
}
