import 'package:flutter/foundation.dart';

/// نظام تسجيل مركزي وموحد (Centralized Logger) للتطبيق
/// يتيح تتبع الرسائل والأخطاء بوضوح في وضع التطوير (Debug Mode)
/// دون التأثير على أداء التطبيق في الإنتاج (Release Mode).
class AppLogger {
  AppLogger._();

  /// تسجيل رسالة تصحيح (Debug)
  static void d(String message, {String? tag}) {
    if (kDebugMode) {
      final prefix = tag != null ? '[$tag] ' : '';
      debugPrint('DEBUG: $prefix$message');
    }
  }

  /// تسجيل معلومة عامة (Info)
  static void i(String message, {String? tag}) {
    if (kDebugMode) {
      final prefix = tag != null ? '[$tag] ' : '';
      debugPrint('INFO: $prefix$message');
    }
  }

  /// تسجيل تحذير (Warning)
  static void w(String message, {String? tag, Object? error}) {
    if (kDebugMode) {
      final prefix = tag != null ? '[$tag] ' : '';
      final errStr = error != null ? ' | Error: $error' : '';
      debugPrint('WARN: $prefix$message$errStr');
    }
  }

  /// تسجيل خطأ برمجي أو استثناء (Error) مع تفاصيل التتبع (StackTrace)
  static void e(
    String message, {
    String? tag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (kDebugMode) {
      final prefix = tag != null ? '[$tag] ' : '';
      debugPrint('ERROR: $prefix$message');
      if (error != null) {
        debugPrint('   Details: $error');
      }
      if (stackTrace != null) {
        debugPrint('   StackTrace:\n$stackTrace');
      }
    }
  }
}
