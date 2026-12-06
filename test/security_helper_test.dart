import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/utils/security_helper.dart';
import 'package:helper/data/models/app_lock_model.dart';

void main() {
  group('SecurityHelper - Unit Tests', () {
    test('generateSalt produces valid 32-char hex string (16 bytes)', () {
      final salt1 = SecurityHelper.generateSalt(16);
      final salt2 = SecurityHelper.generateSalt(16);

      expect(salt1.length, 32);
      expect(salt2.length, 32);
      expect(salt1, isNot(equals(salt2)));
      expect(RegExp(r'^[0-9a-f]+$').hasMatch(salt1), isTrue);
    });

    test('hashPin produces 64-character SHA-256 hex string', () {
      final salt = SecurityHelper.generateSalt();
      final hash = SecurityHelper.hashPin('1234', salt);

      expect(hash.length, 64);
      expect(RegExp(r'^[0-9a-f]+$').hasMatch(hash), isTrue);

      // Reproducibility
      final hash2 = SecurityHelper.hashPin('1234', salt);
      expect(hash, equals(hash2));
    });

    test('verifyPin correctly validates exact PIN and rejects wrong ones', () {
      final salt = SecurityHelper.generateSalt();
      final correctHash = SecurityHelper.hashPin('5821', salt);

      expect(
        SecurityHelper.verifyPin(inputPin: '5821', salt: salt, expectedHash: correctHash),
        isTrue,
      );

      expect(
        SecurityHelper.verifyPin(inputPin: '5822', salt: salt, expectedHash: correctHash),
        isFalse,
      );

      expect(
        SecurityHelper.verifyPin(inputPin: '', salt: salt, expectedHash: correctHash),
        isFalse,
      );
    });

    test('hashAnswer normalizes casing and extra spaces', () {
      final salt = SecurityHelper.generateSalt();
      final hash1 = SecurityHelper.hashAnswer('مدرسة النور الخاصة', salt);
      final hash2 = SecurityHelper.hashAnswer('  مدرسة   النور   الخاصة  ', salt);

      expect(hash1, equals(hash2));

      expect(
        SecurityHelper.verifyAnswer(
          inputAnswer: ' مدرسة النور الخاصة ',
          salt: salt,
          expectedHash: hash1,
        ),
        isTrue,
      );
    });

    test('constantTimeEquals returns true for identical and false for different', () {
      expect(SecurityHelper.constantTimeEquals('abcdef123456', 'abcdef123456'), isTrue);
      expect(SecurityHelper.constantTimeEquals('abcdef123456', 'abcdef123457'), isFalse);
      expect(SecurityHelper.constantTimeEquals('abcdef', 'abcdef123'), isFalse);
    });
  });

  group('AppLockModel - Serialization & Fields', () {
    test('AppLockModel serialization toMap and fromMap with salt and securityAnswerHash', () {
      final model = AppLockModel(
        id: 1,
        isEnabled: true,
        pinHash: 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2',
        salt: '1234567890abcdef1234567890abcdef',
        useBiometric: true,
        securityQuestion: 'اسم مدرستك؟',
        securityAnswerHash: 'fedcba0987654321fedcba0987654321fedcba0987654321fedcba0987654321',
      );

      final map = model.toMap();
      expect(map['is_locked'], 1);
      expect(map['salt'], '1234567890abcdef1234567890abcdef');
      expect(map['security_answer_hash'], 'fedcba0987654321fedcba0987654321fedcba0987654321fedcba0987654321');

      final reconstructed = AppLockModel.fromMap(map);
      expect(reconstructed.isEnabled, isTrue);
      expect(reconstructed.pinHash, model.pinHash);
      expect(reconstructed.salt, model.salt);
      expect(reconstructed.useBiometric, isTrue);
      expect(reconstructed.securityQuestion, model.securityQuestion);
      expect(reconstructed.securityAnswerHash, model.securityAnswerHash);
    });
  });
}
