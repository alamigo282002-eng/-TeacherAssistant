import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// خدمة إدارة استقرار عمل التطبيق في الخلفية والودجت
class BackgroundOptimizationService {
  static const _channel = MethodChannel('com.tutorly.app/background_optimization');

  /// التحقق مما إذا كان التطبيق مستثنى من قيود توفير الطاقة في أندرويد
  static Future<bool> isIgnoringBatteryOptimizations() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final res = await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// فتح نافذة أو إعدادات استثناء التطبيق من توفير البطارية لضمان استمرار عمله في الخلفية
  static Future<bool> requestIgnoreBatteryOptimizations() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final res = await _channel.invokeMethod<bool>('requestIgnoreBatteryOptimizations');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  /// إرسال إشعار فوري لنظام أندرويد لتحديث ودجت سطح المكتب
  static Future<void> updateWidget() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('updateWidget');
    } catch (_) {}
  }
}
