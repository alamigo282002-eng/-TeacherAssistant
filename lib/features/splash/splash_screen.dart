import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_pattern_background.dart';
import '../auth/lock_provider.dart';
import '../auth/lock_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../settings/settings_provider.dart';
import '../shell/main_shell.dart';

/// شاشة البداية بهوية Tutorly الرسمية:
/// باترن الهوية في الخلفية، شعار T، وشريط تحميل مستوحى من الباترن.
///
/// التحولات بناءً على حالة الإعداد والقفل المحلي:
///   • أول مرة (الإعداد ناقص) → OnboardingScreen
///   • الإعداد مكتمل → MainShell (أو LockScreen لو مفعّل القفل)
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _navigate();
  }

  Future<void> _navigate() async {
    final stopwatch = Stopwatch()..start();

    // 1. تحميل الإعدادات وتأمين الشاشة
    final lockP = context.read<LockProvider>();
    await lockP.loadSettings();

    // 2. مدة عرض هادئة وفخمة للشعار والهوية (3500ms)
    final elapsed = stopwatch.elapsedMilliseconds;
    if (elapsed < 3500) {
      await Future.delayed(Duration(milliseconds: 3500 - elapsed));
    }

    if (!mounted) return;
    _routeToNextScreen();
  }

  /// يحدد الشاشة التالية (مباشرة بدون إجبار تسجيل الدخول بالفايربيس)
  void _routeToNextScreen() {
    if (_navigated) return;
    _navigated = true;

    final lockP = context.read<LockProvider>();
    final settings = context.read<SettingsProvider>();

    Widget nextScreen;

    // ─────────────────────────────────────────────────────────────
    // مسار التنقل:
    // 1. القفل مفعّل (PIN/Biometric) → شاشة القفل
    // 2. أول مرة يفتح التطبيق → شاشة التهيئة (Onboarding)
    // 3. كل شيء جاهز → الشاشة الرئيسية (MainShell)
    // ─────────────────────────────────────────────────────────────
    if (lockP.isLocked) {
      nextScreen = const LockScreen();
    } else if (!settings.onboardingDone) {
      nextScreen = const OnboardingScreen();
    } else {
      nextScreen = const MainShell();
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => nextScreen,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 250),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BrandPatternBackground(
        child: SafeArea(
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(flex: 3),

                // ── شعار T بهوية العلامة (شفاف بدون خلفية) ──
                SizedBox(
                  width: 96,
                  height: 96,
                  child: Image.asset(
                    'assets/logo_t.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) => const Center(
                      child: Icon(
                        Icons.school_rounded,
                        size: 44,
                        color: AppColors.lightPrimary,
                      ),
                    ),
                  ),
                )
                    .animate()
                    .fadeIn(duration: 450.ms, curve: Curves.easeOut)
                    .scale(
                      begin: const Offset(0.9, 0.9),
                      end: const Offset(1.0, 1.0),
                      duration: 500.ms,
                      curve: Curves.easeOutCubic,
                    ),

                const SizedBox(height: 20),

                // ── اسم العلامة ──
                Text(
                  'Tutorly',
                  style: GoogleFonts.alexandria(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: AppColors.lightPrimary,
                    letterSpacing: 0.5,
                  ),
                )
                    .animate()
                    .fadeIn(duration: 500.ms, delay: 150.ms, curve: Curves.easeOut)
                    .slideY(begin: 0.15, end: 0, duration: 450.ms, curve: Curves.easeOutCubic),

                const SizedBox(height: 8),

                // ── الوصف المختصر ──
                Text(
                  'رفيق المعلم الذكي',
                  style: GoogleFonts.alexandria(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: AppColors.lightPrimary.withValues(alpha: 0.55),
                    letterSpacing: 0.3,
                  ),
                )
                    .animate()
                    .fadeIn(duration: 500.ms, delay: 250.ms, curve: Curves.easeOut),

                const Spacer(flex: 3),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
