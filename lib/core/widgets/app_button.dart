import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import 'app_scale_button.dart';

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool outlined;
  final bool danger;
  final IconData? icon;
  final double? width;
  final Color? color;

  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.outlined = false,
    this.danger = false,
    this.icon,
    this.width,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final defaultPrimary = theme.primaryColor;
    final effectiveColor = color ?? (danger ? (isDark ? AppColors.darkRed : AppColors.error) : defaultPrimary);
    final Color textColor;
    if (outlined) {
      textColor = effectiveColor;
    } else if (danger) {
      textColor = Colors.white;
    } else if (color != null) {
      // Automatic high contrast calculation: on light green / bright colors, use dark black/pine ink
      textColor = (color!.computeLuminance() > 0.30) ? const Color(0xFF02120B) : Colors.white;
    } else {
      textColor = theme.colorScheme.onPrimary;
    }

    final child = AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) {
        return ScaleTransition(
          scale: anim,
          child: FadeTransition(opacity: anim, child: child),
        );
      },
      child: loading
          ? SizedBox(
              key: const ValueKey('button_loading'),
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: textColor,
              ),
            )
          : Row(
              key: const ValueKey('button_content'),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 18, color: textColor),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.alexandria(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),
    );

    final Widget buttonWidget;
    if (outlined) {
      buttonWidget = SizedBox(
        width: width,
        child: OutlinedButton(
          onPressed: loading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: effectiveColor,
            side: BorderSide(color: effectiveColor),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: GoogleFonts.alexandria(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          child: child,
        ),
      );
    } else {
      buttonWidget = SizedBox(
        width: width,
        child: ElevatedButton(
          onPressed: loading ? null : onPressed,
          style: ElevatedButton.styleFrom(
            backgroundColor: effectiveColor,
            foregroundColor: textColor,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: GoogleFonts.alexandria(fontSize: 15, fontWeight: FontWeight.bold),
            disabledBackgroundColor: effectiveColor.withValues(alpha: 0.5),
          ),
          child: child,
        ),
      );
    }

    if (onPressed == null || loading) {
      return buttonWidget;
    }

    return AppScaleButton(
      scaleDown: 0.96,
      enableHaptics: false,
      onTap: () {
        HapticFeedback.lightImpact();
        onPressed?.call();
      },
      child: IgnorePointer(
        child: buttonWidget,
      ),
    );
  }
}
