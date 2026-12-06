import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme/app_theme.dart';
import 'models/pdf_exam_models.dart';

/// اسم نوع القسم بالعربي.
String formatLabel(String f) {
  switch (f) {
    case QFormat.mcq:
      return 'اختيار من متعدد';
    case QFormat.trueFalse:
      return 'صح وخطأ';
    case QFormat.fillBlank:
      return 'أكمل';
    case QFormat.matching:
      return 'وصّل';
    case QFormat.passage:
      return 'قطعة';
    default:
      return 'مقالي / مفتوح';
  }
}

/// ألوان وعناصر واجهة مشتركة لشاشات "تجهيز امتحان من PDF" (نفس باليت التطبيق).
class PX {
  final BuildContext context;
  PX(this.context);

  bool get dark => Theme.of(context).brightness == Brightness.dark;
  Color get primary => Theme.of(context).primaryColor;
  Color get onPrimary => dark ? AppColors.darkOnPrimary : const Color(0xFFF3EBD6);
  Color get bg => Theme.of(context).scaffoldBackgroundColor;
  Color get card => dark ? AppColors.darkCard : AppColors.lightCard;
  Color get cardAlt => dark ? AppColors.darkBg : AppColors.lightCardAlt;
  Color get border => dark ? AppColors.darkBorder : AppColors.lightBorder;
  Color get text => dark ? AppColors.darkText : AppColors.lightInk;
  Color get muted => dark ? AppColors.darkMuted : AppColors.lightMuted;
  Color get red => dark ? AppColors.darkRed : AppColors.lightRed;
  Color get orange => dark ? AppColors.darkOrange : AppColors.lightOrange;
  Color get blue => const Color(0xFF1E4FA3);
  Color get blueText => dark ? const Color(0xFF8DB4F0) : const Color(0xFF1E4FA3);

  TextStyle title({double size = 16, Color? color}) =>
      GoogleFonts.changa(fontSize: size, fontWeight: FontWeight.bold, color: color ?? text);
  TextStyle body({double size = 14, Color? color, FontWeight? weight, double? height}) =>
      GoogleFonts.alexandria(fontSize: size, color: color ?? text, fontWeight: weight, height: height);

  PreferredSizeWidget appBar(String titleText, {List<Widget>? actions, Widget? leading}) => AppBar(
        backgroundColor: dark ? AppColors.darkCard : primary,
        foregroundColor: dark ? AppColors.darkText : const Color(0xFFF3EBD6),
        leading: leading,
        title: Text(titleText, style: GoogleFonts.changa(fontSize: 17, fontWeight: FontWeight.bold, color: dark ? AppColors.darkText : const Color(0xFFF3EBD6))),
        actions: actions,
      );

  BoxDecoration cardDecoration({Color? color, Color? borderColor}) => BoxDecoration(
        color: color ?? card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor ?? border),
      );

  InputDecoration field(String label, {String? hint, Widget? suffix}) => InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: suffix,
        labelStyle: body(color: muted, size: 13),
        hintStyle: body(color: muted.withValues(alpha: 0.6), size: 13),
        filled: true,
        fillColor: cardAlt,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: primary, width: 1.6)),
      );

  Widget sectionLabel(String t, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 18, color: primary), const SizedBox(width: 6)],
          Text(t, style: title(size: 15)),
        ]),
      );

  Widget chip(String label, Color color, {IconData? icon}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Flexible(child: Text(label, style: body(size: 11.5, color: color, weight: FontWeight.bold))),
        ]),
      );
}

/// بطاقة خطأ بزر "إعادة المحاولة" — بدون فقدان بيانات المعلم.
class PxErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback? onSecondary;
  final String secondaryLabel;

  const PxErrorCard({
    super.key,
    required this.message,
    required this.onRetry,
    this.onSecondary,
    this.secondaryLabel = 'رجوع للتعديل',
  });

  @override
  Widget build(BuildContext context) {
    final px = PX(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: px.cardDecoration(color: px.red.withValues(alpha: 0.10), borderColor: px.red.withValues(alpha: 0.5)),
      child: Column(
        children: [
          Icon(Icons.error_outline_rounded, color: px.red, size: 40),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: px.body(height: 1.5)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton.icon(
                key: const ValueKey('pdf_exam_retry_btn'),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text('إعادة المحاولة', style: px.body(weight: FontWeight.bold, color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: px.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (onSecondary != null)
                OutlinedButton(
                  onPressed: onSecondary,
                  style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: Text(secondaryLabel, style: px.body(weight: FontWeight.bold)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
