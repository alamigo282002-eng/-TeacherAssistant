import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/app_toast.dart';

/// وحدة استيراد جهات الاتصال بالاعتماد المباشر على منتقي النظام الأصلي (Native System Phone Picker)
/// خفيفة جداً، بدون أي مكتبات خارجية ثقيلة، ولا تتطلب إذن قراءة جهات الاتصال (Zero Permission Required)
class ImportContactsSheet {
  static const MethodChannel _channel = MethodChannel('com.tutorly.app/contact_picker');

  /// يفتح واجهة اختيار أرقام الهواتف الرسمية في نظام التشغيل
  /// ويعيد خريطة تحتوي على الاسم والرقم المختار: `{'name': '...', 'phone': '...'}`
  static Future<Map<String, String>?> show(BuildContext context) async {
    try {
      // 1. استدعاء منتقي أرقام الهواتف الأصلي للنظام (Native Phone Intent)
      final dynamic result = await _channel.invokeMethod('pickContactPhone');

      if (result == null) {
        // المستخدم أغلق منتقي النظام دون اختيار
        return null;
      }

      if (result is Map) {
        final rawName = result['name']?.toString().trim() ?? '';
        final rawPhone = result['phone']?.toString() ?? '';

        // تنظيف الرقم من المسافات والأقواس والشرطات، والإبقاء فقط على الأرقام و +
        final cleanPhone = rawPhone.replaceAll(RegExp(r'[^\d+]'), '').trim();

        if (cleanPhone.isEmpty) {
          if (context.mounted) {
            AppToast.showWarning(
              context,
              rawName.isNotEmpty
                  ? 'جهة الاتصال ($rawName) لا تحتوي على رقم هاتف'
                  : 'لم يتم العثور على رقم هاتف لجهة الاتصال المختارة',
              belowAppBar: true,
            );
          }
          return {'name': rawName, 'phone': ''};
        }

        if (context.mounted) {
          AppToast.showSuccess(
            context,
            rawName.isNotEmpty
                ? 'تم استيراد رقم ($rawName): $cleanPhone'
                : 'تم استيراد الرقم: $cleanPhone',
            duration: const Duration(seconds: 2),
            belowAppBar: true,
          );
        }

        return {
          'name': rawName,
          'phone': cleanPhone,
        };
      }

      return null;
    } catch (e) {
      debugPrint('Error picking contact via Native MethodChannel: $e');
      if (context.mounted) {
        AppToast.showError(
          context,
          'تعذر فتح جهات الاتصال: $e',
          belowAppBar: true,
        );
      }
      return null;
    }
  }
}
