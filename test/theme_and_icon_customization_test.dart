import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helper/core/theme/app_icon_style.dart';
import 'package:helper/core/theme/theme_preset.dart';

void main() {
  group('🎨 Theme Customization & Presets Tests', () {
    test('Should verify curated presets exist with valid colors and IDs', () {
      expect(AppThemePresets.presets.isNotEmpty, isTrue);

      for (final preset in AppThemePresets.presets) {
        expect(preset.name.isNotEmpty, isTrue);
        expect(preset.subtitle.isNotEmpty, isTrue);
        expect(preset.primary, isNotNull);
        expect(preset.darkPrimary, isNotNull);
        expect(preset.secondary, isNotNull);
        expect(preset.darkSecondary, isNotNull);
        expect(preset.accent, isNotNull);
        expect(preset.darkAccent, isNotNull);
      }
    });

    test('Should return default preset for unknown or null IDs', () {
      final defaultPreset = AppThemePresets.getPreset(null);
      expect(defaultPreset.id, equals('default'));

      final unknownPreset = AppThemePresets.getPreset('non_existent_preset_id');
      expect(unknownPreset.id, equals('default'));

      final specific = ThemePresetModel.getById('default');
      expect(specific.id, equals('default'));
      expect(specific.displayName, equals(specific.name));
    });

    test('Should calculate relative luminance and contrast ratio accurately', () {
      // Black vs White contrast is 21.0
      final contrast = AppThemePresets.getContrastRatio(Colors.black, Colors.white);
      expect(contrast, closeTo(21.0, 0.5));

      // Same colors contrast is 1.0
      final sameContrast = AppThemePresets.getContrastRatio(Colors.white, Colors.white);
      expect(sameContrast, closeTo(1.0, 0.05));

      // Dark background should recommend white text
      final textOnDark = AppThemePresets.getAccessibleTextColor(const Color(0xFF1B4D3B));
      expect(textOnDark, equals(Colors.white));

      // Very bright background should recommend dark text
      final textOnBright = AppThemePresets.getAccessibleTextColor(const Color(0xFFFDE68A));
      expect(textOnBright, equals(const Color(0xFF02120B)));
    });

    test('Curated color palettes should have valid harmonious options', () {
      expect(AppThemePresets.curatedPrimaries.length, equals(4));
      expect(AppThemePresets.curatedSecondaries.length, equals(4));
      expect(AppThemePresets.curatedAccents.length, equals(4));

      for (final color in AppThemePresets.curatedPrimaries) {
        expect(color, isA<Color>());
      }
    });
  });

  group('🔲 UI Icon Customization Tests', () {
    test('Should parse icon styles with safe fallback to outlined', () {
      expect(AppIcons.parseStyle('outlined'), equals(AppIconStyle.outlined));
      expect(AppIcons.parseStyle('filled'), equals(AppIconStyle.filled));
      expect(AppIcons.parseStyle('unknown_style'), equals(AppIconStyle.outlined));
      expect(AppIcons.parseStyle(null), equals(AppIconStyle.outlined));
    });

    test('Should resolve all AppIconKeys across every AppIconStyle without null or missing icons', () {
      final keys = [
        AppIconKey.navHome,
        AppIconKey.navGroups,
        AppIconKey.navStudents,
        AppIconKey.navSchedule,
        AppIconKey.navMore,
        AppIconKey.featureAttendance,
        AppIconKey.featureExams,
        AppIconKey.featureFinance,
        AppIconKey.featureNotes,
        AppIconKey.featureSettings,
        AppIconKey.actionAdd,
        AppIconKey.actionEdit,
        AppIconKey.actionDelete,
        AppIconKey.actionSearch,
        AppIconKey.actionFilter,
      ];

      for (final style in AppIconStyle.values) {
        for (final key in keys) {
          final icon = AppIcons.get(key, style: style);
          expect(icon, isNotNull, reason: 'Key $key must have a valid IconData for style $style');
          expect(icon.codePoint > 0, isTrue);
        }
      }
    });

    test('Should apply individual custom icon overrides when provided', () {
      // Default outlined students icon is school_outlined
      final defaultStudentsIcon = AppIcons.get(AppIconKey.navStudents, style: AppIconStyle.outlined);
      expect(defaultStudentsIcon, equals(Icons.school_outlined));

      // Override students icon with face_rounded
      final overrides = {'navStudents': 'face_rounded'};
      final overriddenIcon = AppIcons.get(
        AppIconKey.navStudents,
        style: AppIconStyle.outlined,
        overrides: overrides,
      );

      expect(overriddenIcon, equals(Icons.face_rounded));
      expect(overriddenIcon, isNot(equals(defaultStudentsIcon)));

      // Non-overridden key should continue to follow base style (groups_outlined)
      final groupsIcon = AppIcons.get(
        AppIconKey.navGroups,
        style: AppIconStyle.outlined,
        overrides: overrides,
      );
      expect(groupsIcon, equals(Icons.groups_outlined));
    });

    test('Customizable application icons map should cover key domains', () {
      expect(AppIcons.customizableIcons.length, greaterThanOrEqualTo(7));

      final keys = AppIcons.customizableIcons.keys.toSet();
      expect(keys.contains(AppIconKey.navStudents), isTrue);
      expect(keys.contains(AppIconKey.navGroups), isTrue);
      expect(keys.contains(AppIconKey.featureFinance), isTrue);
      expect(keys.contains(AppIconKey.featureAttendance), isTrue);
      expect(keys.contains(AppIconKey.featureExams), isTrue);
      expect(keys.contains(AppIconKey.featureNotes), isTrue);
      expect(keys.contains(AppIconKey.navSchedule), isTrue);

      for (final entry in AppIcons.customizableIcons.entries) {
        expect(entry.value.isNotEmpty, isTrue);
        for (final opt in entry.value) {
          expect(opt.id.isNotEmpty, isTrue);
          expect(opt.label.isNotEmpty, isTrue);
          expect(opt.icon, isNotNull);
        }
      }
    });
  });
}
