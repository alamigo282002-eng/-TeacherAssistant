import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

enum AppToastType { success, error, warning, info }

/// Centralized helper for interactive SnackBars (e.g., Undo actions or exit confirmation)
/// that always dismisses any currently visible SnackBar and floats safely above bottom bars/FABs.
class AppSnackBar {
  static void show(
    BuildContext context, {
    required String message,
    SnackBarAction? action,
    Duration duration = const Duration(seconds: 3),
    Color? backgroundColor,
    TextStyle? textStyle,
    ShapeBorder? shape,
    double bottomMargin = 16.0,
  }) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();

    final viewInsetsBottom = MediaQuery.maybeOf(context)?.viewInsets.bottom ?? 0.0;
    final effectiveBottomMargin = bottomMargin + (viewInsetsBottom > 0 ? 8.0 : 0.0);

    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: textStyle ??
              GoogleFonts.alexandria(
                fontWeight: FontWeight.w600,
                fontSize: 12.5,
              ),
        ),
        action: action,
        duration: duration,
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, effectiveBottomMargin),
        shape: shape ??
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
      ),
    );
  }
}

/// ════════════════════════════════════════════════════════════════════════════
/// 🚀 MODERN TOP FLOATING ISLAND TOAST
/// Clean, solid, hardware-accelerated toast with smooth spring slide & tactile haptics.
/// ════════════════════════════════════════════════════════════════════════════
class AppToast {
  static OverlayEntry? _currentEntry;

  static void showSuccess(
    BuildContext context,
    String message, {
    Duration? duration,
    bool belowAppBar = false,
    bool enableHaptics = true,
  }) {
    _show(
      context,
      message: message,
      type: AppToastType.success,
      duration: duration ?? const Duration(milliseconds: 1400),
      belowAppBar: belowAppBar,
      enableHaptics: enableHaptics,
    );
  }

  static void showError(
    BuildContext context,
    String message, {
    Duration? duration,
    bool belowAppBar = false,
    bool enableHaptics = true,
  }) {
    _show(
      context,
      message: message,
      type: AppToastType.error,
      duration: duration ?? const Duration(milliseconds: 1600),
      belowAppBar: belowAppBar,
      enableHaptics: enableHaptics,
    );
  }

  static void showWarning(
    BuildContext context,
    String message, {
    Duration? duration,
    bool belowAppBar = false,
    bool enableHaptics = true,
  }) {
    _show(
      context,
      message: message,
      type: AppToastType.warning,
      duration: duration ?? const Duration(milliseconds: 1500),
      belowAppBar: belowAppBar,
      enableHaptics: enableHaptics,
    );
  }

  static void showInfo(
    BuildContext context,
    String message, {
    Duration? duration,
    bool belowAppBar = false,
    bool enableHaptics = true,
  }) {
    _show(
      context,
      message: message,
      type: AppToastType.info,
      duration: duration ?? const Duration(milliseconds: 1400),
      belowAppBar: belowAppBar,
      enableHaptics: enableHaptics,
    );
  }

  static void _show(
    BuildContext context, {
    required String message,
    required AppToastType type,
    required Duration duration,
    bool belowAppBar = false,
    bool enableHaptics = true,
  }) {
    if (!context.mounted) return;

    // Clear any standard SnackBars immediately
    try {
      ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    } catch (_) {}

    // Dismiss any existing toast immediately
    if (_currentEntry != null) {
      try {
        _currentEntry!.remove();
      } catch (_) {}
      _currentEntry = null;
    }

    // Tactile haptic feedback
    if (enableHaptics) {
      switch (type) {
        case AppToastType.success:
          HapticFeedback.lightImpact();
          break;
        case AppToastType.warning:
          HapticFeedback.mediumImpact();
          break;
        case AppToastType.error:
          HapticFeedback.heavyImpact();
          break;
        case AppToastType.info:
          HapticFeedback.selectionClick();
          break;
      }
    }

    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    final ancestorScaffold = context.findAncestorWidgetOfExactType<Scaffold>();
    final detectedAppBarHeight = ancestorScaffold?.appBar?.preferredSize.height ?? 0.0;
    final double appBarHeight =
        detectedAppBarHeight > 0 ? detectedAppBarHeight : (belowAppBar ? kToolbarHeight : 0.0);

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _AppToastWidget(
        message: message,
        type: type,
        duration: duration,
        appBarHeight: appBarHeight,
        onDismiss: () {
          if (_currentEntry == entry) {
            entry.remove();
            _currentEntry = null;
          }
        },
      ),
    );

    _currentEntry = entry;
    overlay.insert(entry);
  }
}

class _AppToastWidget extends StatefulWidget {
  final String message;
  final AppToastType type;
  final Duration duration;
  final double appBarHeight;
  final VoidCallback onDismiss;

  const _AppToastWidget({
    required this.message,
    required this.type,
    required this.duration,
    required this.appBarHeight,
    required this.onDismiss,
  });

  @override
  State<_AppToastWidget> createState() => _AppToastWidgetState();
}

class _AppToastWidgetState extends State<_AppToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _slideAnim;
  late final Animation<double> _fadeAnim;
  Timer? _dismissTimer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
    );

    _slideAnim = Tween<double>(begin: -1.0, end: 0.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack),
    );
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
    );

    _ctrl.forward();

    _dismissTimer = Timer(widget.duration, () {
      if (mounted) {
        _dismiss();
      }
    });
  }

  Future<void> _dismiss() async {
    if (!mounted || _isDismissing) return;
    _isDismissing = true;
    _dismissTimer?.cancel();
    await _ctrl.reverse();
    if (mounted) {
      widget.onDismiss();
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color iconColor;
    IconData icon;

    switch (widget.type) {
      case AppToastType.success:
        iconColor = const Color(0xFF34D399);
        icon = Icons.check_circle_rounded;
        break;
      case AppToastType.error:
        iconColor = const Color(0xFFF87171);
        icon = Icons.error_rounded;
        break;
      case AppToastType.warning:
        iconColor = const Color(0xFFFBBF24);
        icon = Icons.warning_amber_rounded;
        break;
      case AppToastType.info:
        iconColor = const Color(0xFF60A5FA);
        icon = Icons.info_outline_rounded;
        break;
    }

    final bg = isDark ? const Color(0xFF1B2B23) : const Color(0xFF1F2622);
    final border = isDark ? const Color(0xFF2B4236) : Colors.white.withValues(alpha: 0.08);
    final textColor = isDark ? const Color(0xFFF1F7F4) : const Color(0xFFF8FAF9);

    final paddingTop = MediaQuery.of(context).padding.top;
    final topOffset = paddingTop + widget.appBarHeight + (widget.appBarHeight > 0 ? 8.0 : 10.0);

    return Positioned(
      top: topOffset,
      left: 16,
      right: 16,
      child: Align(
        alignment: Alignment.topCenter,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, _slideAnim.value * 30),
              child: Opacity(
                opacity: _fadeAnim.value,
                child: child,
              ),
            );
          },
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onTap: _dismiss,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border, width: 1.0),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.16),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: iconColor, size: 19),
                    const SizedBox(width: 9),
                    Flexible(
                      child: Text(
                        widget.message,
                        style: GoogleFonts.alexandria(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: textColor.withValues(alpha: 0.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
