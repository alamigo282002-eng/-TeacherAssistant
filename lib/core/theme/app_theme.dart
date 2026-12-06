import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'theme_preset.dart';

enum AppThemeMode {
  light,
  dark,
}

/// Custom ThemeExtension providing specialized design system tokens
class CustomThemeColors extends ThemeExtension<CustomThemeColors> {
  final Color activeNavBg;
  final Color activeNavIcon;
  final Color inactiveNavIcon;
  final Color cardBorder;
  final Color chipBg;
  final Color chipText;
  final Color badgeError;
  final Color timelineColor;
  final LinearGradient headerGradient;

  const CustomThemeColors({
    required this.activeNavBg,
    required this.activeNavIcon,
    required this.inactiveNavIcon,
    required this.cardBorder,
    required this.chipBg,
    required this.chipText,
    required this.badgeError,
    required this.timelineColor,
    required this.headerGradient,
  });

  @override
  CustomThemeColors copyWith({
    Color? activeNavBg,
    Color? activeNavIcon,
    Color? inactiveNavIcon,
    Color? cardBorder,
    Color? chipBg,
    Color? chipText,
    Color? badgeError,
    Color? timelineColor,
    LinearGradient? headerGradient,
  }) {
    return CustomThemeColors(
      activeNavBg: activeNavBg ?? this.activeNavBg,
      activeNavIcon: activeNavIcon ?? this.activeNavIcon,
      inactiveNavIcon: inactiveNavIcon ?? this.inactiveNavIcon,
      cardBorder: cardBorder ?? this.cardBorder,
      chipBg: chipBg ?? this.chipBg,
      chipText: chipText ?? this.chipText,
      badgeError: badgeError ?? this.badgeError,
      timelineColor: timelineColor ?? this.timelineColor,
      headerGradient: headerGradient ?? this.headerGradient,
    );
  }

  @override
  CustomThemeColors lerp(ThemeExtension<CustomThemeColors>? other, double t) {
    if (other is! CustomThemeColors) return this;
    return CustomThemeColors(
      activeNavBg: Color.lerp(activeNavBg, other.activeNavBg, t)!,
      activeNavIcon: Color.lerp(activeNavIcon, other.activeNavIcon, t)!,
      inactiveNavIcon: Color.lerp(inactiveNavIcon, other.inactiveNavIcon, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      chipBg: Color.lerp(chipBg, other.chipBg, t)!,
      chipText: Color.lerp(chipText, other.chipText, t)!,
      badgeError: Color.lerp(badgeError, other.badgeError, t)!,
      timelineColor: Color.lerp(timelineColor, other.timelineColor, t)!,
      headerGradient: headerGradient,
    );
  }
}

/// Backward compatibility and standard brand palette definitions
class AppColors {
  // -------------------------------------------------------------
  // 🌞 1. Light Palette Standards (الوضع الفاتح: البيج الملكي والأخضر الفاخر)
  // -------------------------------------------------------------
  static const Color lightBg = Color(0xFFF3EBD6);                 // الخلفية: #f3ebd6
  static const Color lightCard = Color(0xFFFAF6EA);               // الكروت/الأسطح: #faf6ea (أفتح من البيج)
  static const Color lightCardAlt = Color(0xFFFFFFFF);            // أبيض نقي إضافي
  static const Color lightInk = Color(0xFF02110C);                // النص الأساسي: #02110c
  static const Color lightMuted = Color(0x9902110C);              // نصوص ثانوية: #02110c بشفافية 60%
  static const Color lightPrimary = Color(0xFF1A422F);            // الـ accent: #1a422f
  static const Color lightBorder = Color(0xFFE2D9C0);             // حدود ناعمة متناسقة مع البيج
  static const Color lightRed = Color(0xFFC84B31);                // أحمر ترابي هادئ متماشي مع الأخضر
  static const Color lightOrange = Color(0xFFD97706);             // عنبري دافئ هادئ
  static const Color lightSecondary = Color(0xFF2F6B4D);          // أخضر وسيط
  static const Color lightSecondaryContainer = Color(0x1F1A422F); // حاوية ثانوية
  static const Color lightNavActiveBg = Color(0x1F1A422F);
  static const Color lightNavActiveIcon = Color(0xFF1A422F);

  // -------------------------------------------------------------
  // 🌙 2. Dark Palette Standards (الوضع الداكن: الزمرد الليلي والبيج الملكي)
  // -------------------------------------------------------------
  static const Color darkBg = Color(0xFF0A1410);                  // الخلفية العميقة: #0A1410
  static const Color darkCard = Color(0xFF14211B);                // الكروت والأسطح: #14211B تباين متوازن
  static const Color darkCardAlt = Color(0xFF1B2B23);             // كروت بديلة وحاويات: #1B2B23
  static const Color darkText = Color(0xFFF1F7F4);                // النص الأساسي: #F1F7F4 ناصع ومريح للعين
  static const Color darkMuted = Color(0xFFA1B4AB);               // نصوص ثانوية واضحة ومقروءة تحقق معيار WCAG AAA
  static const Color darkPrimary = Color(0xFF10B981);             // الأساسي للأزرار (زمردي مشرق مريح): #10B981
  static const Color darkOnPrimary = Color(0xFF02120B);           // النص والأيقونة داخل الزر الزمردي: أسود داكن عالي التباين
  static const Color darkAccent = Color(0xFF10B981);              // الـ accent المتناسق
  static const Color darkBorder = Color(0xFF24382E);              // حدود رقيقة متناسقة: #24382E
  static const Color darkRed = Color(0xFFF87171);                 // أحمر واضح وهادئ: #F87171
  static const Color darkOrange = Color(0xFFFBBF24);              // عنبري هادئ وواضح: #FBBF24
  static const Color darkSecondary = Color(0xFF10B981);           // أخضر متناسق: #10B981
  static const Color darkSecondaryContainer = Color(0xFF16281F);  // حاوية داكنة: #16281F
  static const Color darkNavActiveBg = Color(0xFF1B3328);         // خلفية الناف بار النشط: #1B3328
  static const Color darkNavActiveIcon = Color(0xFF10B981);       // أيقونة الناف بار النشطة: #10B981

  // Legacy Aliases (preserved for backwards-compatibility)
  static const Color extraPrimary = darkPrimary;
  static const Color extraBg = darkBg;
  static const Color extraCard = darkCard;
  static const Color extraText = darkText;
  static const Color extraMuted = darkMuted;
  static const Color extraBorder = darkBorder;
  static const Color extraRed = darkRed;
  static const Color extraSecondary = darkSecondary;
  static const Color extraSecondaryContainer = darkSecondaryContainer;
  static const Color extraNavActiveBg = darkNavActiveBg;
  static const Color extraNavActiveIcon = darkNavActiveIcon;

  static const Color tealPrimary = darkPrimary;
  static const Color tealAccent = darkAccent;
  static const Color tealBg = darkBg;
  static const Color tealCard = darkCard;
  static const Color tealCardAlt = darkSecondaryContainer;
  static const Color tealText = darkText;
  static const Color tealMuted = darkMuted;
  static const Color tealBorder = darkBorder;
  static const Color tealNavActiveBg = darkNavActiveBg;
  static const Color tealNavActiveIcon = darkNavActiveIcon;
  static const Color tealRed = darkRed;
  static const Color tealSecondary = darkSecondary;
  static const Color tealSecondaryContainer = darkSecondaryContainer;
  static const Color tealChipBg = darkSecondaryContainer;
  static const Color tealSoft = Color(0x2810B981);
  static const Color tealOrangeSoft = Color(0x28FBBF24);
  static const Color tealRedSoft = Color(0x28F87171);
  static const Color tealGreenSoft = Color(0x2810B981);

  // General Brand & Status Aliases
  static const Color primary = lightPrimary;
  static const Color bg = lightBg;
  static const Color card = lightCard;
  static const Color ink = lightInk;
  static const Color muted = lightMuted;
  static const Color border = lightBorder;
  static const Color red = lightRed;
  static const Color green = Color(0xFF2F6B4D);
  static const Color greenSoft = Color(0x282F6B4D);
  static const Color orange = lightOrange;
  static const Color orangeSoft = Color(0x28D97706);
  static const Color redSoft = Color(0x28C84B31);
  static const Color chipTeal = Color(0x1F1A422F);
  static const Color chipTealText = Color(0xFF1A422F);
  static const Color forestGreen = Color(0xFF1A422F);
  static const Color pineGreen = Color(0xFF02110C);
  static const Color obsidianForest = Color(0xFF02110C);
  static const Color darkSurface = darkCard;
  static const Color darkGreenSoft = Color(0x2810B981);
  static const Color darkOrangeSoft = Color(0x28FBBF24);
  static const Color darkRedSoft = Color(0x28F87171);
  static const Color primaryLight = Color(0xFF2F6B4D);
  static const Color darkPrimaryLight = Color(0xFF34D399);
  static const Color accent = Color(0xFF1A422F);
  static const Color darkTextSecondary = darkMuted;
  static const Color lightTextSecondary = lightMuted;
  static const Color lightBackground = lightBg;
  static const Color darkBackground = darkBg;
  static const Color examBg = darkBg;
  static const Color examBorder = darkBorder;
  static const Color sageGreen = Color(0x241A422F);
  static const Color lime = Color(0xFF84CC16);

  // Status Aliases
  static const Color success = green;
  static const Color warning = orange;
  static const Color error = red;
  static const Color info = Color(0xFF2F6B4D);
  static const Color present = green;
  static const Color absent = red;
  static const Color paid = green;
  static const Color partial = orange;
  static const Color unpaid = red;
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);

  // Group Palette (Harmonious tones matching Emerald & Warm Beige)
  static const List<Color> groupPalette = [
    Color(0xFF1A422F), // أخضر ملكي داكن
    Color(0xFF2F6B4D), // زمردي متوسط
    Color(0xFFC84B31), // أحمر ترابي هادئ
    Color(0xFFD97706), // عنبري دافئ
    Color(0xFF2E6B7A), // أزرق بترولي
    Color(0xFF6B4E71), // بنفسجي وقور
    Color(0xFF9E4770), // توتي هادئ
    Color(0xFF3B7A57), // تيل غابي
  ];

  static const LinearGradient headerGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF1A422F), Color(0xFF24573E)],
  );

  static const LinearGradient darkHeaderGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF0D1813), Color(0xFF17251E)],
  );

  static const LinearGradient darkAccentGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF059669), Color(0xFF10B981)],
  );

  static const LinearGradient extraHeaderGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF0D1813), Color(0xFF17251E)],
  );

  static const LinearGradient tealHeaderGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF0D1813), Color(0xFF17251E)],
  );

  static const LinearGradient cardGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFFFAF6EA), Color(0xFFF3EBD6)],
  );
}

class AppTheme {
  /// Builds a theme based on [AppThemeMode], with custom colors, presets, and contrast calculations
  static ThemeData getTheme(
    AppThemeMode mode, {
    bool isBold = false,
    String fontFamily = 'alexandria',
    Brightness? platformBrightness,
    Color? customPrimary,
    Color? customSecondary,
    Color? customAccent,
    String? preset,
  }) {
    final isDark = mode == AppThemeMode.dark;

    // Single primary color that controls icons, buttons, and light tinted backgrounds
    final rawPrimary = customPrimary ?? (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    // In dark mode: ensure high contrast and visibility against dark surfaces
    final effectivePrimary = isDark
        ? AppThemePresets.ensureAccessibleDarkColor(rawPrimary)
        : rawPrimary;

    final effectiveSecondary = customSecondary ?? (isDark ? AppColors.darkSecondary : AppColors.lightSecondary);
    final effectiveAccent = customAccent ?? (isDark ? AppColors.darkOrange : AppColors.accent);

    return isDark
        ? darkTheme(
            isBold: isBold,
            fontFamily: fontFamily,
            primary: effectivePrimary,
            secondary: effectiveSecondary,
            accent: effectiveAccent,
          )
        : lightTheme(
            isBold: isBold,
            fontFamily: fontFamily,
            primary: effectivePrimary,
            secondary: effectiveSecondary,
            accent: effectiveAccent,
          );
  }

  // ═══════════════════════════════════════════════════════════════
  // 🌞 1. LIGHT THEME (الثيم الفاتح)
  // ═══════════════════════════════════════════════════════════════
  static ThemeData lightTheme({
    bool isBold = false,
    String fontFamily = 'alexandria',
    Color? primary,
    Color? secondary,
    Color? accent,
  }) {
    final effectivePrimary = primary ?? AppColors.lightPrimary;
    final effectiveSecondary = secondary ?? AppColors.lightSecondary;
    final onPrimary = (effectivePrimary.computeLuminance() > 0.5) ? AppColors.lightInk : const Color(0xFFF3EBD6);
    final onSecondary = (effectiveSecondary.computeLuminance() > 0.5) ? AppColors.lightInk : const Color(0xFFF3EBD6);

    final colorScheme = ColorScheme.light(
      primary: effectivePrimary,
      surface: AppColors.lightCard,
      error: AppColors.lightRed,
      secondary: effectiveSecondary,
      secondaryContainer: effectiveSecondary.withValues(alpha: 0.14),
      onPrimary: onPrimary,
      onSecondary: onSecondary,
      onSecondaryContainer: effectiveSecondary,
      onSurface: AppColors.lightInk,
      onSurfaceVariant: AppColors.lightMuted,
      onError: Colors.white,
      outline: AppColors.lightBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: effectivePrimary,
      scaffoldBackgroundColor: AppColors.lightBg,
      cardColor: AppColors.lightCard,
      colorScheme: colorScheme,
      textTheme: _buildTextTheme(AppColors.lightInk, AppColors.lightMuted, isBold: isBold, fontFamily: fontFamily),
      appBarTheme: AppBarTheme(
        backgroundColor: effectivePrimary,
        foregroundColor: onPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: getHeadlineTextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
          color: onPrimary,
        ),
        iconTheme: IconThemeData(color: onPrimary),
      ),
      cardTheme: CardThemeData(
        color: AppColors.lightCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.lightBorder, width: 1.0),
        ),
      ),
      inputDecorationTheme: _buildInputDecoration(
        fillColor: AppColors.lightCard,
        borderColor: AppColors.lightBorder,
        focusColor: effectivePrimary,
        errorColor: AppColors.lightRed,
        hintColor: AppColors.lightMuted,
        fontFamily: fontFamily,
      ),
      elevatedButtonTheme: _buildElevatedButton(
        bgColor: effectivePrimary,
        fgColor: onPrimary,
        fontFamily: fontFamily,
      ),
      outlinedButtonTheme: _buildOutlinedButton(
        color: effectivePrimary,
        fontFamily: fontFamily,
      ),
      textButtonTheme: _buildTextButton(
        color: effectivePrimary,
        fontFamily: fontFamily,
      ),
      filledButtonTheme: _buildFilledButton(
        bgColor: effectivePrimary,
        fgColor: onPrimary,
        fontFamily: fontFamily,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: effectivePrimary,
        foregroundColor: onPrimary,
        elevation: 3,
        extendedTextStyle: getHeadlineTextStyle(fontFamily: fontFamily, fontWeight: FontWeight.bold, fontSize: 14, color: onPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: effectivePrimary,
        linearTrackColor: effectivePrimary.withValues(alpha: 0.15),
        circularTrackColor: effectivePrimary.withValues(alpha: 0.15),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return effectivePrimary;
          }
          return null;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return effectivePrimary.withValues(alpha: 0.35);
          }
          return null;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return effectivePrimary;
          }
          return null;
        }),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return effectivePrimary;
          }
          return null;
        }),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: effectivePrimary,
        labelColor: effectivePrimary,
        unselectedLabelColor: AppColors.lightMuted,
        indicatorSize: TabBarIndicatorSize.tab,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: effectivePrimary.withValues(alpha: 0.12),
        selectedColor: effectivePrimary.withValues(alpha: 0.22),
        labelStyle: getCustomTextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
          color: effectivePrimary,
        ),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.lightBorder,
        thickness: 0.8,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.lightCard,
        selectedItemColor: effectivePrimary,
        unselectedItemColor: AppColors.lightMuted,
        selectedLabelStyle: getCustomTextStyle(fontFamily: fontFamily, fontWeight: FontWeight.bold, fontSize: 12, color: effectivePrimary),
        unselectedLabelStyle: getCustomTextStyle(fontFamily: fontFamily, fontSize: 11, fontWeight: FontWeight.normal, color: AppColors.lightMuted),
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 8,
        backgroundColor: const Color(0xFF1B2A22),
        contentTextStyle: getCustomTextStyle(
          fontFamily: fontFamily,
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      extensions: [
        CustomThemeColors(
          activeNavBg: effectivePrimary.withValues(alpha: 0.12),
          activeNavIcon: effectivePrimary,
          inactiveNavIcon: AppColors.lightMuted,
          cardBorder: AppColors.lightBorder,
          chipBg: effectivePrimary.withValues(alpha: 0.10),
          chipText: effectivePrimary,
          badgeError: AppColors.lightRed,
          timelineColor: effectivePrimary,
          headerGradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              effectivePrimary.withValues(alpha: 0.9),
              effectivePrimary,
            ],
          ),
        ),
      ],
      pageTransitionsTheme: _pageTransitionsTheme(),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 🌙 2. DARK THEME (الثيم الغامق)
  // ═══════════════════════════════════════════════════════════════
  static ThemeData darkTheme({
    bool isBold = false,
    String fontFamily = 'alexandria',
    Color? primary,
    Color? secondary,
    Color? accent,
  }) {
    final effectivePrimary = primary ?? AppColors.darkPrimary;
    final effectiveSecondary = secondary ?? AppColors.darkSecondary;
    // On emerald/light green in dark mode, text/icon MUST be dark black/pine ink for maximum contrast & readability
    final onPrimary = (effectivePrimary.computeLuminance() > 0.25) ? AppColors.darkOnPrimary : AppColors.darkText;
    final onSecondary = (effectiveSecondary.computeLuminance() > 0.25) ? AppColors.darkOnPrimary : AppColors.darkText;

    final colorScheme = ColorScheme.dark(
      primary: effectivePrimary,
      surface: AppColors.darkCard,
      error: AppColors.darkRed,
      secondary: effectiveSecondary,
      secondaryContainer: effectiveSecondary.withValues(alpha: 0.2),
      onPrimary: onPrimary,
      onSecondary: onSecondary,
      onSecondaryContainer: AppColors.darkText,
      onSurface: AppColors.darkText,
      onSurfaceVariant: AppColors.darkMuted,
      onError: Colors.white,
      outline: AppColors.darkBorder,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: effectivePrimary,
      scaffoldBackgroundColor: AppColors.darkBg,
      cardColor: AppColors.darkCard,
      colorScheme: colorScheme,
      textTheme: _buildTextTheme(AppColors.darkText, AppColors.darkMuted, isBold: isBold, fontFamily: fontFamily),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.darkBg,
        foregroundColor: AppColors.darkText,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: getHeadlineTextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
          color: AppColors.darkText,
        ),
        iconTheme: const IconThemeData(color: AppColors.darkText),
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.darkBorder, width: 1.0),
        ),
      ),
      inputDecorationTheme: _buildInputDecoration(
        fillColor: AppColors.darkSecondaryContainer,
        borderColor: AppColors.darkBorder,
        focusColor: effectivePrimary,
        errorColor: AppColors.darkRed,
        hintColor: AppColors.darkMuted,
        fontFamily: fontFamily,
      ),
      elevatedButtonTheme: _buildElevatedButton(
        bgColor: effectivePrimary,
        fgColor: onPrimary,
        fontFamily: fontFamily,
      ),
      outlinedButtonTheme: _buildOutlinedButton(
        color: effectivePrimary,
        fontFamily: fontFamily,
      ),
      textButtonTheme: _buildTextButton(
        color: effectivePrimary,
        fontFamily: fontFamily,
      ),
      filledButtonTheme: _buildFilledButton(
        bgColor: effectivePrimary,
        fgColor: onPrimary,
        fontFamily: fontFamily,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: effectivePrimary,
        foregroundColor: onPrimary,
        elevation: 4,
        extendedTextStyle: getHeadlineTextStyle(fontFamily: fontFamily, fontWeight: FontWeight.bold, fontSize: 14, color: onPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: effectivePrimary,
        linearTrackColor: effectivePrimary.withValues(alpha: 0.15),
        circularTrackColor: effectivePrimary.withValues(alpha: 0.15),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return effectivePrimary;
          }
          return null;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return effectivePrimary.withValues(alpha: 0.35);
          }
          return null;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return effectivePrimary;
          }
          return null;
        }),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return effectivePrimary;
          }
          return null;
        }),
      ),
      tabBarTheme: TabBarThemeData(
        indicatorColor: effectivePrimary,
        labelColor: effectivePrimary,
        unselectedLabelColor: AppColors.darkMuted,
        indicatorSize: TabBarIndicatorSize.tab,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: effectivePrimary.withValues(alpha: 0.20),
        selectedColor: effectivePrimary.withValues(alpha: 0.35),
        labelStyle: getCustomTextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
          color: effectivePrimary,
        ),
        side: const BorderSide(color: AppColors.darkBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.darkBorder,
        thickness: 0.8,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.darkCard,
        selectedItemColor: effectivePrimary,
        unselectedItemColor: AppColors.darkMuted,
        selectedLabelStyle: getCustomTextStyle(fontFamily: fontFamily, fontWeight: FontWeight.bold, fontSize: 12, color: effectivePrimary),
        unselectedLabelStyle: getCustomTextStyle(fontFamily: fontFamily, fontSize: 11, fontWeight: FontWeight.normal, color: AppColors.darkMuted),
        type: BottomNavigationBarType.fixed,
        elevation: 10,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.darkBorder, width: 1.0),
        ),
        elevation: 8,
        backgroundColor: AppColors.darkCard,
        contentTextStyle: getCustomTextStyle(
          fontFamily: fontFamily,
          fontSize: 13.5,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.darkBorder, width: 1.0),
        ),
        titleTextStyle: getHeadlineTextStyle(
          fontFamily: fontFamily,
          fontSize: 18,
          fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
          color: AppColors.darkText,
        ),
        contentTextStyle: getCustomTextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.normal,
          color: AppColors.darkMuted,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkCard,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          side: BorderSide(color: AppColors.darkBorder, width: 1.0),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.darkCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.darkBorder, width: 1.0),
        ),
        textStyle: getCustomTextStyle(
          fontFamily: fontFamily,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: AppColors.darkText,
        ),
      ),
      extensions: [
        CustomThemeColors(
          activeNavBg: effectivePrimary.withValues(alpha: 0.22),
          activeNavIcon: effectivePrimary,
          inactiveNavIcon: AppColors.darkMuted,
          cardBorder: AppColors.darkBorder,
          chipBg: effectivePrimary.withValues(alpha: 0.20),
          chipText: effectivePrimary,
          badgeError: AppColors.darkRed,
          timelineColor: effectivePrimary,
          headerGradient: AppColors.darkHeaderGradient,
        ),
      ],
      pageTransitionsTheme: _pageTransitionsTheme(),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  // 3. LEGACY FALLBACKS (الموجهات التوافقية للوضع الداكن الرسمي)
  // ═══════════════════════════════════════════════════════════════
  static ThemeData extraTheme({bool isBold = false, String fontFamily = 'alexandria'}) {
    return darkTheme(isBold: isBold, fontFamily: fontFamily);
  }

  static ThemeData tealDarkTheme({bool isBold = false, String fontFamily = 'alexandria'}) {
    return darkTheme(isBold: isBold, fontFamily: fontFamily);
  }

  // ═══════════════════════════════════════════════════════════════
  // 🛠️ HELPER THEME BUILDERS
  // ═══════════════════════════════════════════════════════════════
  static TextStyle getCustomTextStyle({
    required String fontFamily,
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    double? height,
  }) {
    // خط التطبيق الرسمي = Alexandria (دليل الهوية البصرية 2026 — ص 05).
    // الفروع الأخرى باقية للتوافق مع القيم القديمة المخزّنة، والناتج دائمًا الخط الرسمي.
    switch (fontFamily.toLowerCase()) {
      case 'cairo':
        return GoogleFonts.cairo(fontSize: fontSize, fontWeight: fontWeight, color: color, height: height);
      case 'almarai':
        return GoogleFonts.almarai(fontSize: fontSize, fontWeight: fontWeight, color: color, height: height);
      case 'changa':
        return GoogleFonts.changa(fontSize: fontSize, fontWeight: fontWeight, color: color, height: height);
      case 'alexandria':
        return GoogleFonts.alexandria(fontSize: fontSize, fontWeight: fontWeight, color: color, height: height);
      case 'amiri':
        return GoogleFonts.amiri(fontSize: fontSize, fontWeight: fontWeight, color: color, height: height);
      case 'tajawal':
      default:
        return GoogleFonts.alexandria(fontSize: fontSize, fontWeight: fontWeight, color: color, height: height);
    }
  }

  static TextStyle getHeadlineTextStyle({
    required String fontFamily,
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    double? height,
  }) {
    final headlineFamily = (fontFamily.toLowerCase() == 'tajawal') ? 'changa' : fontFamily;
    return getCustomTextStyle(
      fontFamily: headlineFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }

  static TextTheme _buildTextTheme(
    Color primaryColor,
    Color secondaryColor, {
    bool isBold = false,
    String fontFamily = 'alexandria',
  }) {
    return TextTheme(
      displayLarge: getHeadlineTextStyle(fontFamily: fontFamily, fontSize: 32, fontWeight: isBold ? FontWeight.w900 : FontWeight.bold, color: primaryColor),
      displayMedium: getHeadlineTextStyle(fontFamily: fontFamily, fontSize: 28, fontWeight: isBold ? FontWeight.w900 : FontWeight.bold, color: primaryColor),
      displaySmall: getHeadlineTextStyle(fontFamily: fontFamily, fontSize: 24, fontWeight: isBold ? FontWeight.w900 : FontWeight.bold, color: primaryColor),
      headlineLarge: getHeadlineTextStyle(fontFamily: fontFamily, fontSize: 22, fontWeight: isBold ? FontWeight.w900 : FontWeight.bold, color: primaryColor),
      headlineMedium: getHeadlineTextStyle(fontFamily: fontFamily, fontSize: 20, fontWeight: isBold ? FontWeight.w900 : FontWeight.w700, color: primaryColor),
      headlineSmall: getHeadlineTextStyle(fontFamily: fontFamily, fontSize: 18, fontWeight: isBold ? FontWeight.w900 : FontWeight.w700, color: primaryColor),
      titleLarge: getHeadlineTextStyle(fontFamily: fontFamily, fontSize: 16, fontWeight: isBold ? FontWeight.w900 : FontWeight.bold, color: primaryColor),
      titleMedium: getHeadlineTextStyle(fontFamily: fontFamily, fontSize: 15, fontWeight: isBold ? FontWeight.w900 : FontWeight.w700, color: primaryColor),
      titleSmall: getHeadlineTextStyle(fontFamily: fontFamily, fontSize: 14, fontWeight: isBold ? FontWeight.w900 : FontWeight.w700, color: primaryColor),
      bodyLarge: getCustomTextStyle(fontFamily: fontFamily, fontSize: 16, fontWeight: isBold ? FontWeight.w800 : FontWeight.normal, color: primaryColor),
      bodyMedium: getCustomTextStyle(fontFamily: fontFamily, fontSize: 14, fontWeight: isBold ? FontWeight.w800 : FontWeight.normal, color: primaryColor),
      bodySmall: getCustomTextStyle(fontFamily: fontFamily, fontSize: 12, fontWeight: isBold ? FontWeight.w700 : FontWeight.normal, color: secondaryColor),
      labelLarge: getCustomTextStyle(fontFamily: fontFamily, fontSize: 14, fontWeight: isBold ? FontWeight.w900 : FontWeight.bold, color: primaryColor),
      labelMedium: getCustomTextStyle(fontFamily: fontFamily, fontSize: 12, fontWeight: isBold ? FontWeight.w900 : FontWeight.w700, color: primaryColor),
      labelSmall: getCustomTextStyle(fontFamily: fontFamily, fontSize: 10, fontWeight: isBold ? FontWeight.w800 : FontWeight.normal, color: secondaryColor),
    );
  }

  static InputDecorationTheme _buildInputDecoration({
    required Color fillColor,
    required Color borderColor,
    required Color focusColor,
    required Color errorColor,
    required Color hintColor,
    String fontFamily = 'alexandria',
  }) {
    return InputDecorationTheme(
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor, width: 1.0),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor, width: 1.0),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: focusColor, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: errorColor, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: errorColor, width: 1.8),
      ),
      hintStyle: getCustomTextStyle(
        fontFamily: fontFamily,
        color: hintColor,
        fontSize: 14,
        fontWeight: FontWeight.normal,
      ),
      labelStyle: getCustomTextStyle(
        fontFamily: fontFamily,
        color: hintColor,
        fontSize: 14,
        fontWeight: FontWeight.normal,
      ),
      errorStyle: getCustomTextStyle(
        fontFamily: fontFamily,
        color: errorColor,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  static ElevatedButtonThemeData _buildElevatedButton({
    required Color bgColor,
    required Color fgColor,
    String fontFamily = 'alexandria',
  }) {
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: getHeadlineTextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: fgColor,
        ),
      ),
    );
  }

  static OutlinedButtonThemeData _buildOutlinedButton({
    required Color color,
    String fontFamily = 'alexandria',
  }) {
    return OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withValues(alpha: 0.5), width: 1.2),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: getHeadlineTextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  static TextButtonThemeData _buildTextButton({
    required Color color,
    String fontFamily = 'alexandria',
  }) {
    return TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: getHeadlineTextStyle(
          fontFamily: fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  static FilledButtonThemeData _buildFilledButton({
    required Color bgColor,
    required Color fgColor,
    String fontFamily = 'alexandria',
  }) {
    return FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: bgColor,
        foregroundColor: fgColor,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: getHeadlineTextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: fgColor,
        ),
      ),
    );
  }

  static PageTransitionsTheme _pageTransitionsTheme() {
    return const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: SmoothSlidePageTransitionsBuilder(),
        TargetPlatform.iOS: SmoothSlidePageTransitionsBuilder(),
        TargetPlatform.windows: SmoothSlidePageTransitionsBuilder(),
        TargetPlatform.linux: SmoothSlidePageTransitionsBuilder(),
        TargetPlatform.macOS: SmoothSlidePageTransitionsBuilder(),
      },
    );
  }
}

/// Custom silky-smooth slide & fade transition builder
class SmoothSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curvedAnimation = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    final secondaryCurvedAnimation = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0.06, 0.0),
        end: Offset.zero,
      ).animate(curvedAnimation),
      child: FadeTransition(
        opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curvedAnimation),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset.zero,
            end: const Offset(-0.03, 0.0),
          ).animate(secondaryCurvedAnimation),
          child: child,
        ),
      ),
    );
  }
}

/// Extension for convenient access to theme tokens in any BuildContext
extension ThemeContextExtension on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  CustomThemeColors get customColors =>
      Theme.of(this).extension<CustomThemeColors>() ??
      const CustomThemeColors(
        activeNavBg: Color(0xFFE8F0EC),
        activeNavIcon: AppColors.lightPrimary,
        inactiveNavIcon: AppColors.lightMuted,
        cardBorder: AppColors.lightBorder,
        chipBg: AppColors.chipTeal,
        chipText: AppColors.lightPrimary,
        badgeError: AppColors.lightRed,
        timelineColor: AppColors.lightPrimary,
        headerGradient: AppColors.headerGradient,
      );
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}
