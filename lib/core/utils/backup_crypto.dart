import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// أخطاء التشفير وفك التشفير لملفات النسخ الاحتياطي.
enum BackupCryptoError {
  emptyPassword,
  passwordTooShort,
  emptyPayload,
  invalidHeader,
  unsupportedVersion,
  invalidKdfParameters,
  corruptedOrWrongPassword,
}

/// استثناء صريح وواضح لأخطاء التشفير وفك التشفير في النسخ الاحتياطية.
class BackupCryptoException implements Exception {
  final BackupCryptoError error;
  final String userMessage;

  const BackupCryptoException(this.error, this.userMessage);

  @override
  String toString() => 'BackupCryptoException($error): $userMessage';
}

/// محرك التشفير الموثّق للنسخ الاحتياطية (PBKDF2-HMAC-SHA256 + AES-256-GCM).
///
/// هيكل الغلاف الثنائي (`.tutorlybak`):
/// - [0..7]   : Magic Header (`TUTORLYB`) — 8 بايت
/// - [8]      : إصدار الغلاف (`0x01`) — 1 بايت
/// - [9..12]  : عدد دورات PBKDF2 (`uint32` Big-Endian) — 4 بايت
/// - [13..28] : Salt عشوائي آمن — 16 بايت
/// - [29..40] : Nonce/IV عشوائي آمن — 12 بايت (NIST SP 800-38D)
/// - [41..N]  : النص المشفّر + وسْم المصادقة GCM Tag بطول 16 بايت (128-bit)
///
/// كامل الترويسة (41 بايت) تُربط كـ Additional Authenticated Data (AAD)
/// بحيث يُرفض أي تعديل في الترويسة أو البيانات أو كلمة المرور فورًا.
class BackupCrypto {
  static const List<int> magicBytes = <int>[
    0x54, 0x55, 0x54, 0x4F, 0x52, 0x4C, 0x59, 0x42, // 'TUTORLYB'
  ];
  static const int formatVersion = 1;
  static const int defaultKdfIterations = 100000;
  static const int minAcceptedIterations = 1000;
  static const int maxAcceptedIterations = 2000000;
  static const int minPasswordLength = 6;
  static const int saltLength = 16;
  static const int nonceLength = 12;
  static const int keyLength = 32; // 256-bit AES
  static const int macBitLength = 128; // 16-byte GCM tag
  static const int headerLength = 8 + 1 + 4 + saltLength + nonceLength; // 41

  static final Random _secureRandom = Random.secure();

  /// توليد بايتات عشوائية آمنة تشفيريًا.
  static Uint8List randomBytes(int length) {
    return Uint8List.fromList(
      List<int>.generate(length, (_) => _secureRandom.nextInt(256)),
    );
  }

  /// التحقق من استيفاء الحد الأدنى لكلمة مرور النسخة الاحتياطية في الواجهة.
  static bool isValidBackupPassword(String password) {
    return password.isNotEmpty && password.length >= minPasswordLength;
  }

  /// اشتقاق مفتاح AES-256 عبر PBKDF2-HMAC-SHA256.
  static Uint8List deriveKey({
    required String password,
    required Uint8List salt,
    required int iterations,
  }) {
    if (password.isEmpty) {
      throw const BackupCryptoException(
        BackupCryptoError.emptyPassword,
        'يرجى إدخال كلمة مرور النسخة الاحتياطية',
      );
    }
    if (iterations < minAcceptedIterations || iterations > maxAcceptedIterations) {
      throw const BackupCryptoException(
        BackupCryptoError.invalidKdfParameters,
        'معاملات التشفير في الملف غير صالحة',
      );
    }

    final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64));
    derivator.init(Pbkdf2Parameters(salt, iterations, keyLength));
    return derivator.process(Uint8List.fromList(utf8.encode(password)));
  }

  /// تشفير بايتات خام وإنتاج غلاف `.tutorlybak` موثّق بـ AES-256-GCM.
  static Uint8List encryptBytes(
    Uint8List plaintext,
    String password, {
    int iterations = defaultKdfIterations,
    Uint8List? saltOverride,
    Uint8List? nonceOverride,
  }) {
    if (password.isEmpty) {
      throw const BackupCryptoException(
        BackupCryptoError.emptyPassword,
        'يرجى إدخال كلمة المرور لتشفير النسخة الاحتياطية',
      );
    }
    if (iterations < minAcceptedIterations || iterations > maxAcceptedIterations) {
      throw const BackupCryptoException(
        BackupCryptoError.invalidKdfParameters,
        'عدد دورات اشتقاق المفتاح غير مدعوم',
      );
    }

    final salt = saltOverride ?? randomBytes(saltLength);
    final nonce = nonceOverride ?? randomBytes(nonceLength);
    if (salt.length != saltLength || nonce.length != nonceLength) {
      throw const BackupCryptoException(
        BackupCryptoError.invalidKdfParameters,
        'أطوال Salt أو Nonce غير صالحة',
      );
    }

    final header = Uint8List(headerLength);
    header.setRange(0, 8, magicBytes);
    header[8] = formatVersion;
    final headerData = ByteData.sublistView(header);
    headerData.setUint32(9, iterations, Endian.big);
    header.setRange(13, 13 + saltLength, salt);
    header.setRange(13 + saltLength, headerLength, nonce);

    final key = deriveKey(
      password: password,
      salt: salt,
      iterations: iterations,
    );

    final cipher = GCMBlockCipher(AESEngine());
    cipher.init(
      true,
      AEADParameters(
        KeyParameter(key),
        macBitLength,
        nonce,
        header,
      ),
    );
    final cipherAndTag = cipher.process(plaintext);

    final out = Uint8List(headerLength + cipherAndTag.length);
    out.setRange(0, headerLength, header);
    out.setRange(headerLength, out.length, cipherAndTag);
    return out;
  }

  /// فك تشفير غلاف `.tutorlybak` والتحقق التام من الهوية والنزاهة.
  static Uint8List decryptBytes(Uint8List encryptedEnvelope, String password) {
    if (password.isEmpty) {
      throw const BackupCryptoException(
        BackupCryptoError.emptyPassword,
        'يرجى إدخال كلمة مرور النسخة الاحتياطية',
      );
    }
    const minEnvelopeLen = headerLength + (macBitLength ~/ 8);
    if (encryptedEnvelope.length < minEnvelopeLen) {
      throw const BackupCryptoException(
        BackupCryptoError.invalidHeader,
        'الملف المختار غير مكتمل أو ليس نسخة احتياطية صالحة من Tutorly',
      );
    }

    for (int i = 0; i < magicBytes.length; i++) {
      if (encryptedEnvelope[i] != magicBytes[i]) {
        throw const BackupCryptoException(
          BackupCryptoError.invalidHeader,
          'الملف المختار ليس نسخة احتياطية صالحة من Tutorly',
        );
      }
    }

    final version = encryptedEnvelope[8];
    if (version != formatVersion) {
      throw const BackupCryptoException(
        BackupCryptoError.unsupportedVersion,
        'إصدار النسخة الاحتياطية غير مدعوم في هذه النسخة من التطبيق',
      );
    }

    final header = Uint8List.sublistView(encryptedEnvelope, 0, headerLength);
    final iterations = ByteData.sublistView(header).getUint32(9, Endian.big);
    if (iterations < minAcceptedIterations || iterations > maxAcceptedIterations) {
      throw const BackupCryptoException(
        BackupCryptoError.invalidKdfParameters,
        'معاملات التشفير في الملف تالفة أو غير صالحة',
      );
    }

    final salt = Uint8List.sublistView(header, 13, 13 + saltLength);
    final nonce = Uint8List.sublistView(header, 13 + saltLength, headerLength);
    final ciphertextAndTag = Uint8List.sublistView(encryptedEnvelope, headerLength);

    final key = deriveKey(
      password: password,
      salt: salt,
      iterations: iterations,
    );

    final cipher = GCMBlockCipher(AESEngine());
    cipher.init(
      false,
      AEADParameters(
        KeyParameter(key),
        macBitLength,
        nonce,
        header,
      ),
    );

    try {
      return cipher.process(ciphertextAndTag);
    } on InvalidCipherTextException {
      throw const BackupCryptoException(
        BackupCryptoError.corruptedOrWrongPassword,
        'كلمة المرور غير صحيحة أو الملف تالف',
      );
    } catch (_) {
      throw const BackupCryptoException(
        BackupCryptoError.corruptedOrWrongPassword,
        'تعذر فك تشفير الملف؛ تأكد من كلمة المرور وسلامة الملف',
      );
    }
  }

  /// تشفير خريطة JSON وتحويلها إلى غلاف ثنائي موثّق.
  static Uint8List encryptJsonPayload(
    Map<String, dynamic> payload,
    String password, {
    int iterations = defaultKdfIterations,
  }) {
    final jsonBytes = Uint8List.fromList(utf8.encode(jsonEncode(payload)));
    return encryptBytes(jsonBytes, password, iterations: iterations);
  }

  /// فك تشفير غلاف ثنائي وإرجاع خريطة JSON بعد التحقق من نوعها.
  static Map<String, dynamic> decryptJsonPayload(
    Uint8List encryptedEnvelope,
    String password,
  ) {
    final plainBytes = decryptBytes(encryptedEnvelope, password);
    try {
      final decoded = jsonDecode(utf8.decode(plainBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Root payload must be a JSON object');
      }
      return decoded;
    } catch (_) {
      throw const BackupCryptoException(
        BackupCryptoError.corruptedOrWrongPassword,
        'محتوى النسخة الاحتياطية غير صالح أو تالف',
      );
    }
  }
}
