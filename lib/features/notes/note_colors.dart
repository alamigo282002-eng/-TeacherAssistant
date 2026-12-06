import 'package:flutter/material.dart';

class NoteColorItem {
  final String hex;
  final String name;
  final Color swatchColor;
  final Color lightBg;
  final Color lightBorder;
  final Color lightAccent;
  final Color lightText;
  final Color darkBg;
  final Color darkBorder;
  final Color darkAccent;
  final Color darkText;

  const NoteColorItem({
    required this.hex,
    required this.name,
    required this.swatchColor,
    required this.lightBg,
    required this.lightBorder,
    required this.lightAccent,
    required this.lightText,
    required this.darkBg,
    required this.darkBorder,
    required this.darkAccent,
    required this.darkText,
  });
}

class NotePalette {
  static const List<NoteColorItem> items = [
    NoteColorItem(
      hex: '#FEF3C7',
      name: 'أصفر دافئ',
      swatchColor: Color(0xFFFBBF24),
      lightBg: Color(0xFFFEFCE8),
      lightBorder: Color(0xFFFDE047),
      lightAccent: Color(0xFFD97706),
      lightText: Color(0xFF451A03),
      darkBg: Color(0xFF281F10),
      darkBorder: Color(0xFF6B4B14),
      darkAccent: Color(0xFFFBBF24),
      darkText: Color(0xFFFEF08A),
    ),
    NoteColorItem(
      hex: '#DCFCE7',
      name: 'أخضر نعناعي',
      swatchColor: Color(0xFF34D399),
      lightBg: Color(0xFFF0FDF4),
      lightBorder: Color(0xFF86EFAC),
      lightAccent: Color(0xFF16A34A),
      lightText: Color(0xFF052E16),
      darkBg: Color(0xFF10281C),
      darkBorder: Color(0xFF1A5836),
      darkAccent: Color(0xFF4ADE80),
      darkText: Color(0xFFDCFCE7),
    ),
    NoteColorItem(
      hex: '#DBEAFE',
      name: 'أزرق سماوي',
      swatchColor: Color(0xFF60A5FA),
      lightBg: Color(0xFFEFF6FF),
      lightBorder: Color(0xFF93C5FD),
      lightAccent: Color(0xFF2563EB),
      lightText: Color(0xFF172554),
      darkBg: Color(0xFF12233C),
      darkBorder: Color(0xFF1F4A7A),
      darkAccent: Color(0xFF60A5FA),
      darkText: Color(0xFFDBEAFE),
    ),
    NoteColorItem(
      hex: '#FCE7F3',
      name: 'وردي هادئ',
      swatchColor: Color(0xFFF472B6),
      lightBg: Color(0xFFFDF2F8),
      lightBorder: Color(0xFFF9A8D4),
      lightAccent: Color(0xFFDB2777),
      lightText: Color(0xFF500724),
      darkBg: Color(0xFF2C1324),
      darkBorder: Color(0xFF67224F),
      darkAccent: Color(0xFFF472B6),
      darkText: Color(0xFFFCE7F3),
    ),
    NoteColorItem(
      hex: '#EDE9FE',
      name: 'بنفسجي لافندر',
      swatchColor: Color(0xFFA78BFA),
      lightBg: Color(0xFFFAF5FF),
      lightBorder: Color(0xFFC4B5FD),
      lightAccent: Color(0xFF7C3AED),
      lightText: Color(0xFF2E1065),
      darkBg: Color(0xFF211538),
      darkBorder: Color(0xFF4C2B7A),
      darkAccent: Color(0xFFA78BFA),
      darkText: Color(0xFFEDE9FE),
    ),
    NoteColorItem(
      hex: '#F3EBD6',
      name: 'البيج والزمرد الملكي',
      swatchColor: Color(0xFF2F6B4D),
      lightBg: Color(0xFFFAF6EA),
      lightBorder: Color(0xFFE2D9C0),
      lightAccent: Color(0xFF1A422F),
      lightText: Color(0xFF02110C),
      darkBg: Color(0xFF1A422F),
      darkBorder: Color(0xFF25583F),
      darkAccent: Color(0xFF2F6B4D),
      darkText: Color(0xFFF3EBD6),
    ),
  ];

  static NoteColorItem getItem(String? hex) {
    if (hex == null || hex.isEmpty) return items[0];
    final normalized = hex.toUpperCase();
    if (normalized == '#F3F4F6') {
      return items.firstWhere((i) => i.hex == '#F3EBD6');
    }
    for (final item in items) {
      if (item.hex.toUpperCase() == normalized) return item;
    }
    return items[0];
  }

  static Color getBgColor(String? hex, bool isDark) {
    final item = getItem(hex);
    return isDark ? item.darkBg : item.lightBg;
  }

  static Color getBorderColor(String? hex, bool isDark, {bool isPinned = false}) {
    if (isPinned) {
      return isDark ? const Color(0xFFF59E0B) : const Color(0xFFD97706);
    }
    final item = getItem(hex);
    return isDark ? item.darkBorder : item.lightBorder;
  }

  static Color getAccentColor(String? hex, bool isDark) {
    final item = getItem(hex);
    return isDark ? item.darkAccent : item.lightAccent;
  }

  static Color getTextColor(String? hex, bool isDark) {
    final item = getItem(hex);
    return isDark ? item.darkText : item.lightText;
  }
}
