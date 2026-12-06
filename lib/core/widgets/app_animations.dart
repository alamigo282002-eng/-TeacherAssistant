import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// ════════════════════════════════════════════════════════════════════════════
/// 🚀 APP ANIMATION SYSTEM — Centralized, 60/120fps Hardware-Accelerated Kit
/// ════════════════════════════════════════════════════════════════════════════

/// Staggered Entrance Animation for list items, cards, and page sections.
/// Uses hardware-accelerated Transform and Opacity with optimal durations.
class AppEntranceAnimation extends StatelessWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final Duration baseDelay;
  final double delayPerIndexMs;
  final double maxDelayMs;
  final Offset slideOffset;
  final double beginScale;
  final Curve curve;

  const AppEntranceAnimation({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 260),
    this.baseDelay = Duration.zero,
    this.delayPerIndexMs = 28.0,
    this.maxDelayMs = 220.0,
    this.slideOffset = const Offset(0, 0.08),
    this.beginScale = 0.98,
    this.curve = Curves.easeOutCubic,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveDelayMs = (index * delayPerIndexMs).clamp(0.0, maxDelayMs);
    final totalDelay = baseDelay + Duration(milliseconds: effectiveDelayMs.round());

    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        duration: duration + totalDelay,
        curve: Interval(
          totalDelay.inMilliseconds / (duration + totalDelay).inMilliseconds,
          1.0,
          curve: curve,
        ),
        builder: (context, value, child) {
          final currentSlide = Offset(
            slideOffset.dx * (1.0 - value),
            slideOffset.dy * (1.0 - value),
          );
          final currentScale = beginScale + (1.0 - beginScale) * value;

          return Opacity(
            opacity: value.clamp(0.0, 1.0),
            child: Transform.translate(
              offset: currentSlide,
              child: Transform.scale(
                scale: currentScale,
                alignment: Alignment.center,
                child: child,
              ),
            ),
          );
        },
        child: child,
      ),
    );
  }
}

/// Extension helper on [Widget] for super clean syntax: `myWidget.animateEntrance(index: i)`
extension AppEntranceExtension on Widget {
  Widget animateEntrance({
    int index = 0,
    Duration duration = const Duration(milliseconds: 260),
    Duration baseDelay = Duration.zero,
    double delayPerIndexMs = 28.0,
    double maxDelayMs = 220.0,
    Offset slideOffset = const Offset(0, 0.08),
    double beginScale = 0.98,
    Curve curve = Curves.easeOutCubic,
  }) {
    return AppEntranceAnimation(
      index: index,
      duration: duration,
      baseDelay: baseDelay,
      delayPerIndexMs: delayPerIndexMs,
      maxDelayMs: maxDelayMs,
      slideOffset: slideOffset,
      beginScale: beginScale,
      curve: curve,
      child: this,
    );
  }
}

/// ════════════════════════════════════════════════════════════════════════════
/// 🔄 DYNAMIC STATE-CHANGE ICON (Micro-Interaction)
/// Replaces static icon swaps with smooth rotation, scale, and cross-fade.
/// ════════════════════════════════════════════════════════════════════════════
class AnimatedStateIcon extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double size;
  final Duration duration;
  final Curve curve;
  final double turns;

  const AnimatedStateIcon({
    super.key,
    required this.icon,
    this.color,
    this.size = 22,
    this.duration = const Duration(milliseconds: 240),
    this.curve = Curves.easeOutBack,
    this.turns = 0.5,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: curve,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) {
        return RotationTransition(
          turns: Tween<double>(begin: turns, end: 1.0).animate(anim),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.6, end: 1.0).animate(anim),
            child: FadeTransition(
              opacity: anim,
              child: child,
            ),
          ),
        );
      },
      child: Icon(
        icon,
        key: ValueKey<IconData>(icon),
        color: color,
        size: size,
      ),
    );
  }
}

/// ════════════════════════════════════════════════════════════════════════════
/// ☀️🌙 DYNAMIC THEME TOGGLE ICON (Micro-Interaction)
/// Seamless 180° rotation and scale morph between Sun, Moon, and Exam flask.
/// ════════════════════════════════════════════════════════════════════════════
class AnimatedThemeToggleIcon extends StatelessWidget {
  final String themeMode; // 'light', 'dark', 'exam'
  final double size;
  final Color? color;

  const AnimatedThemeToggleIcon({
    super.key,
    required this.themeMode,
    this.size = 24,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Color effectiveColor;

    if (themeMode == 'exam') {
      icon = Icons.science_rounded;
      effectiveColor = color ?? const Color(0xFF00E5CC);
    } else if (themeMode == 'dark') {
      icon = Icons.dark_mode_rounded;
      effectiveColor = color ?? const Color(0xFF34D399);
    } else {
      icon = Icons.light_mode_rounded;
      effectiveColor = color ?? const Color(0xFFD97706);
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, anim) {
        return RotationTransition(
          turns: Tween<double>(begin: -0.5, end: 0.0).animate(anim),
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.5, end: 1.0).animate(anim),
            child: FadeTransition(
              opacity: anim,
              child: child,
            ),
          ),
        );
      },
      child: Icon(
        icon,
        key: ValueKey<String>(themeMode),
        color: effectiveColor,
        size: size,
      ),
    );
  }
}

/// ════════════════════════════════════════════════════════════════════════════
/// 🎯 INTERACTIVE BOUNCE PRESS (Micro-Interaction)
/// Provides a natural tactile spring bounce response on press.
/// ════════════════════════════════════════════════════════════════════════════
class AppInteractiveBounce extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleDown;
  final Duration duration;
  final bool enableHaptics;
  final HitTestBehavior behavior;

  const AppInteractiveBounce({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scaleDown = 0.95,
    this.duration = const Duration(milliseconds: 120),
    this.enableHaptics = true,
    this.behavior = HitTestBehavior.opaque,
  });

  @override
  State<AppInteractiveBounce> createState() => _AppInteractiveBounceState();
}

class _AppInteractiveBounceState extends State<AppInteractiveBounce>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _scaleAnim = Tween<double>(begin: 1.0, end: widget.scaleDown).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutCubic),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onTap != null || widget.onLongPress != null) {
      if (widget.enableHaptics) {
        HapticFeedback.selectionClick();
      }
      _ctrl.forward();
    }
  }

  void _onTapUp(TapUpDetails details) {
    if (widget.onTap != null || widget.onLongPress != null) {
      _ctrl.reverse();
    }
  }

  void _onTapCancel() {
    if (widget.onTap != null || widget.onLongPress != null) {
      _ctrl.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedBuilder(
        animation: _scaleAnim,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnim.value,
            child: child,
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// ════════════════════════════════════════════════════════════════════════════
/// 🕊️ HERO FLIGHT SHUTTLE HELPER
/// Ensures text and complex widgets don't overflow or glitch during Hero flight.
/// ════════════════════════════════════════════════════════════════════════════
class AppHeroHelper {
  static Widget flightShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final Hero toHero = toHeroContext.widget as Hero;
    return Material(
      color: Colors.transparent,
      child: DefaultTextStyle(
        style: DefaultTextStyle.of(toHeroContext).style,
        child: toHero.child,
      ),
    );
  }
}