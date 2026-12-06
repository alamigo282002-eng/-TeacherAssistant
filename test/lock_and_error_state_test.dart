import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/widgets/shared_widgets.dart';
import 'package:helper/features/auth/lock_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LockProvider Rate-Limiting & Brute-Force Lockout Tests', () {
    test('failed PIN attempts increment counter and trigger temporary lockout', () async {
      final lockP = LockProvider();
      await lockP.enableLock(pin: '1234', useBiometric: false);

      expect(lockP.failedAttempts, 0);
      expect(lockP.isTemporarilyLockedOut, isFalse);

      // 4 wrong attempts: should not lockout yet
      for (int i = 0; i < 4; i++) {
        final result = lockP.unlockWithPin('9999');
        expect(result, isFalse);
      }
      expect(lockP.failedAttempts, 4);
      expect(lockP.isTemporarilyLockedOut, isFalse);

      // 5th wrong attempt: should trigger lockout
      final fifth = lockP.unlockWithPin('0000');
      expect(fifth, isFalse);
      expect(lockP.failedAttempts, 5);
      expect(lockP.isTemporarilyLockedOut, isTrue);
      expect(lockP.remainingLockoutSeconds, greaterThan(0));

      // During lockout, even correct PIN should be rejected
      final blocked = lockP.unlockWithPin('1234');
      expect(blocked, isFalse);
    });

    test('successful unlock resets failed attempts and lockout', () async {
      final lockP = LockProvider();
      await lockP.enableLock(pin: '4321', useBiometric: false);

      // 2 failed attempts
      lockP.unlockWithPin('1111');
      lockP.unlockWithPin('2222');
      expect(lockP.failedAttempts, 2);

      // Correct attempt resets count
      final ok = lockP.unlockWithPin('4321');
      expect(ok, isTrue);
      expect(lockP.failedAttempts, 0);
      expect(lockP.isTemporarilyLockedOut, isFalse);
    });
  });

  group('AppErrorState Widget Tests', () {
    testWidgets('renders message, subtitle and triggers onRetry callback', (tester) async {
      bool retried = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppErrorState(
              message: 'فشل تحميل البيانات',
              subtitle: 'حدث خطأ في قاعدة البيانات',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('فشل تحميل البيانات'), findsOneWidget);
      expect(find.text('حدث خطأ في قاعدة البيانات'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);

      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pump();

      expect(retried, isTrue);
    });
  });
}
