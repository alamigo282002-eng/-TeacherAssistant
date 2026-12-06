import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/utils/app_logger.dart';

void main() {
  group('AppLogger Unit Tests', () {
    test('AppLogger methods execute cleanly without throwing', () {
      expect(() => AppLogger.d('Debug message test', tag: 'TestTag'), returnsNormally);
      expect(() => AppLogger.i('Info message test', tag: 'TestTag'), returnsNormally);
      expect(() => AppLogger.w('Warning message test', tag: 'TestTag', error: Exception('warn')), returnsNormally);
      expect(
        () => AppLogger.e(
          'Error message test',
          tag: 'TestTag',
          error: StateError('state error test'),
          stackTrace: StackTrace.current,
        ),
        returnsNormally,
      );
    });
  });
}
