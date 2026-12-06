import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../constants/app_constants.dart';
import 'app_scale_button.dart';

class EmptyState extends StatelessWidget {
  final String message;
  final String? subtitle;
  final IconData icon;
  final Widget? action;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.message,
    this.subtitle,
    this.icon = Icons.inbox_outlined,
    this.action,
    this.actionLabel,
    this.onAction,
  });

  /// 🎓 Preset for Empty Students List
  factory EmptyState.students({VoidCallback? onAdd}) {
    return EmptyState(
      message: 'لم يتم إضافة أي طلاب بعد',
      subtitle: 'ابدأ ببناء سجل طلابك، واحرص على تسجيل أرقام الهواتف لربط واتساب بسهولة.',
      icon: Icons.school_rounded,
      action: onAdd != null
          ? ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.person_add_rounded, size: 18),
              label: Text('إضافة طالب جديد', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              ),
            )
          : null,
    );
  }

  /// 👥 Preset for Empty Groups List
  factory EmptyState.groups({VoidCallback? onAdd}) {
    return EmptyState(
      message: 'لا توجد مجموعات دراسية حالياً',
      subtitle: 'أنشئ مجموعاتك الدراسية وحدد مواعيد الحصص لتبدأ في الرصد والمتابعة.',
      icon: Icons.groups_rounded,
      action: onAdd != null
          ? ElevatedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.group_add_rounded, size: 18),
              label: Text('إنشاء أول مجموعة', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              ),
            )
          : null,
    );
  }

  /// 🔍 Preset for Empty Search Results
  factory EmptyState.search({VoidCallback? onClear}) {
    return EmptyState(
      message: 'لم نعثر على نتائج مطابقة',
      subtitle: 'تأكد من كتابة الاسم أو رقم الهاتف بشكل صحيح، أو امسح شريط البحث.',
      icon: Icons.search_off_rounded,
      action: onClear != null
          ? TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text('مسح البحث وعرض الكل', style: GoogleFonts.alexandria(fontWeight: FontWeight.bold)),
            )
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Concentric layered rings icon
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark ? const Color(0xFF16241D) : const Color(0xFFEAF5EE),
                border: Border.all(
                  color: isDark ? const Color(0xFF26382D) : const Color(0xFFCFE5D6),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? const Color(0xFF1E3227) : const Color(0xFFD6EDE0),
                  ),
                  child: Icon(
                    icon,
                    size: 36,
                    color: primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              message,
              style: GoogleFonts.changa(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : AppColors.ink,
              ),
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  subtitle!,
                  style: GoogleFonts.alexandria(
                    fontSize: 13,
                    height: 1.45,
                    color: isDark ? const Color(0xFF9AA39C) : AppColors.muted,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 22),
              action!,
            ] else if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.calendar_month_rounded, size: 18),
                label: Text(
                  actionLabel!,
                  style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// ويدجت موحدة ومرتبة لعرض حالات الخطأ غير المتوقع مع زر إعادة المحاولة
class AppErrorState extends StatelessWidget {
  final String message;
  final String? subtitle;
  final VoidCallback? onRetry;

  const AppErrorState({
    super.key,
    required this.message,
    this.subtitle,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: (isDark ? AppColors.darkRed : AppColors.red).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline_rounded,
                size: 52,
                color: isDark ? AppColors.darkRed : AppColors.red,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              message,
              style: GoogleFonts.changa(
                fontSize: 16.5,
                fontWeight: FontWeight.bold,
                color: isDark ? AppColors.darkText : AppColors.ink,
              ),
              textAlign: TextAlign.center,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                style: GoogleFonts.alexandria(
                  fontSize: 12.5,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  'إعادة المحاولة',
                  style: GoogleFonts.alexandria(fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final card = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: GoogleFonts.changa(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppColors.darkText : AppColors.ink,
                ),
              ),
              Text(
                label,
                style: GoogleFonts.alexandria(
                  fontSize: 12,
                  color: isDark ? AppColors.darkMuted : AppColors.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: card,
      );
    }
    return card;
  }
}

class StudentAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final Color? backgroundColor;
  final String? heroTag;

  const StudentAvatar({
    super.key,
    required this.name,
    this.radius = 20,
    this.backgroundColor,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final initial = name.isNotEmpty ? name.characters.first : '?';
    final bg = backgroundColor ?? (isDark ? const Color(0xFF1B382A) : AppColors.primaryLight);
    final fg = isDark ? AppColors.darkPrimary : AppColors.primary;
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: bg,
      child: Text(
        initial,
        style: GoogleFonts.changa(
          fontSize: radius * 0.9,
          fontWeight: FontWeight.bold,
          color: fg,
        ),
      ),
    );

    if (heroTag != null && heroTag!.isNotEmpty) {
      return Hero(
        tag: heroTag!,
        child: avatar,
      );
    }

    return avatar;
  }
}

/// Location/type badge chip
class LocationBadge extends StatelessWidget {
  final String label;
  final Color? color;

  const LocationBadge({super.key, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c = color ?? (isDark ? AppColors.darkPrimary : AppColors.primary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: isDark ? 0.4 : 0.3)),
      ),
      child: Text(
        label,
        style: GoogleFonts.alexandria(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: c,
        ),
      ),
    );
  }
}

/// Group status badge chip
class GroupStatusBadge extends StatelessWidget {
  final GroupStatus status;
  const GroupStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isActive = status == GroupStatus.active;
    final color = isActive
        ? (isDark ? AppColors.darkPrimary : AppColors.green)
        : (isDark ? AppColors.darkMuted : AppColors.muted);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: isDark
            ? (isActive ? AppColors.darkGreenSoft : AppColors.darkBorder.withValues(alpha: 0.5))
            : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        status.label,
        style: GoogleFonts.alexandria(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

/// Animated counter that counts from 0 to value
class AnimatedCounter extends StatefulWidget {
  final int value;
  final TextStyle? style;
  final Duration duration;

  const AnimatedCounter({
    super.key,
    required this.value,
    this.style,
    this.duration = const Duration(milliseconds: 800),
  });

  @override
  State<AnimatedCounter> createState() => _AnimatedCounterState();
}

class _AnimatedCounterState extends State<AnimatedCounter>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _anim = Tween<double>(begin: 0, end: widget.value.toDouble())
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(AnimatedCounter old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _anim = Tween<double>(begin: _anim.value, end: widget.value.toDouble())
          .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
      _ctrl
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) => Text(
        _anim.value.toInt().toString(),
        style: widget.style ??
            GoogleFonts.changa(fontSize: 24, fontWeight: FontWeight.bold),
      ),
    );
  }
}

/// A unified secondary tonal icon button (38x38, rounded 10.0, tonal primary tint).
/// Follows the Tutorly action button spec across light and dark modes:
/// - Size: 38x38
/// - Border radius: 10.0
/// - Border: none
/// - Background fill: primaryColor.withValues(alpha: isDark ? 0.12 : 0.08)
/// - Icon color: primaryColor (18–19px)
class TonalIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;
  final double size;
  final double iconSize;
  final double borderRadius;
  final Color? color;
  final Color? backgroundColor;

  const TonalIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.onLongPress,
    this.tooltip,
    this.size = 38.0,
    this.iconSize = 18.5,
    this.borderRadius = 10.0,
    this.color,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = color ?? theme.colorScheme.primary;
    final bgColor = backgroundColor ??
        primaryColor.withValues(alpha: isDark ? 0.12 : 0.08);

    Widget button = AppScaleButton(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        constraints: const BoxConstraints(minWidth: 44.0, minHeight: 44.0),
        alignment: Alignment.center,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: iconSize,
            color: primaryColor,
          ),
        ),
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(
        message: tooltip!,
        child: button,
      );
    }
    return button;
  }
}
