import 'package:flutter/material.dart';

/// ═══════════════════════════════════════════════════════════════════════════════
/// 🎨 THEME PRESET & COLOR CUSTOMIZATION MODEL
/// Defines presets, color palettes, and contrast checking utilities.
/// ═══════════════════════════════════════════════════════════════════════════════
class ThemePresetModel {
  final String id;
  final String name;
  final String subtitle;
  final Color primary;
  final Color darkPrimary;
  final Color secondary;
  final Color darkSecondary;
  final Color accent;
  final Color darkAccent;
  final IconData icon;

  const ThemePresetModel({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.primary,
    required this.darkPrimary,
    required this.secondary,
    required this.darkSecondary,
    required this.accent,
    required this.darkAccent,
    required this.icon,
  });

  String get displayName => name;

  Color getPrimary(bool isDark) => isDark ? darkPrimary : primary;
  Color getSecondary(bool isDark) => isDark ? darkSecondary : secondary;
  Color getAccent(bool isDark) => isDark ? darkAccent : accent;

  static ThemePresetModel getById(String? id) => AppThemePresets.getPreset(id);
}

class AppThemePresets {
  // Default preset aligned with Emerald & Royal Beige palette
  static const List<ThemePresetModel> presets = [
    ThemePresetModel(
      id: 'default',
      name: 'الافتراضي',
      subtitle: 'الزمرد الملكي والبيج الهادئ',
      primary: Color(0xFF1A422F),
      darkPrimary: Color(0xFF10B981),
      secondary: Color(0xFF2F6B4D),
      darkSecondary: Color(0xFF10B981),
      accent: Color(0xFF1A422F),
      darkAccent: Color(0xFFE8F0EB),
      icon: Icons.palette_outlined,
    ),
  ];

  static ThemePresetModel getPreset(String? id) {
    return presets.first;
  }

  // -------------------------------------------------------------
  // Curated Custom Palette Swatches (Harmonious with the new palette)
  // -------------------------------------------------------------
  static const List<Color> curatedPrimaries = [
    Color(0xFF1A422F), // أخضر زيتي ملكي
    Color(0xFF2F6B4D), // زمردي أفتح
    Color(0xFF3B7A57), // أخضر أندلسي
    Color(0xFF24573E), // غابي عميق
  ];

  static const Map<int, String> primaryColorNames = {
    0xFF1A422F: 'أخضر زيتي ملكي (الأساسي)',
    0xFF2F6B4D: 'زمردي أفتح (الـ Accent)',
    0xFF3B7A57: 'أخضر أندلسي',
    0xFF24573E: 'غابي عميق',
  };

  static String getColorName(Color color) {
    return primaryColorNames[color.toARGB32()] ?? 'لون مخصص';
  }

  static List<Color> get curatedSecondaries => curatedPrimaries;
  static List<Color> get curatedAccents => curatedPrimaries;

  /// Ensures a color has sufficient luminance and contrast for dark backgrounds.
  /// If the color is too dark (e.g. deep forest green or dark navy), its lightness is lifted
  /// to 0.42 so it stays rich, vibrant, and visible without appearing washed out or pastel.
  static Color ensureAccessibleDarkColor(Color color) {
    final hsl = HSLColor.fromColor(color);
    if (hsl.lightness < 0.35) {
      final newLightness = 0.42;
      final newSaturation = (hsl.saturation * 1.15).clamp(0.40, 1.0);
      return hsl.withLightness(newLightness).withSaturation(newSaturation).toColor();
    }
    if (hsl.lightness > 0.88) {
      return hsl.withLightness(0.80).toColor();
    }
    return color;
  }

  /// Calculates WCAG-compliant on-color (text/icon color) with optimal contrast.
  /// Any color with luminance > 0.28 (such as emerald green #10B981, lime, amber) receives
  /// rich obsidian dark green/black (#02120B) for high contrast and razor-sharp readability.
  static Color getAccessibleTextColor(Color background) {
    final lum = background.computeLuminance();
    return lum > 0.28 ? const Color(0xFF02120B) : Colors.white;
  }

  /// Calculates contrast ratio between two colors (1.0 to 21.0)
  static double getContrastRatio(Color color1, Color color2) {
    final l1 = color1.computeLuminance();
    final l2 = color2.computeLuminance();
    final lighter = l1 > l2 ? l1 : l2;
    final darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }
}
