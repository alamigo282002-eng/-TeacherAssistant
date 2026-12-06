class PdfTextSanitizer {
  static final RegExp _emojiRegExp = RegExp(
    r'[\u{1F300}-\u{1F5FF}\u{1F600}-\u{1F64F}\u{1F680}-\u{1F6FF}\u{1F700}-\u{1F77F}\u{1F780}-\u{1F7FF}\u{1F800}-\u{1F8FF}\u{1F900}-\u{1F9FF}\u{1FA00}-\u{1FA6F}\u{1FA70}-\u{1FAFF}\u{2600}-\u{26FF}\u{2700}-\u{27BF}\u{FE00}-\u{FE0F}\u{1F1E6}-\u{1F1FF}\u{200D}\u{20E3}\u{E0020}-\u{E007F}]',
    unicode: true,
  );

  /// Strips emojis and replaces unsupported special characters to prevent square tofu glyphs in PDF
  static String clean(String? text) {
    if (text == null || text.isEmpty) return '';
    String s = text
        .replaceAll('🟢', '')
        .replaceAll('🔴', '')
        .replaceAll('🟡', '')
        .replaceAll('⚪', '')
        .replaceAll('✅', '')
        .replaceAll('❌', '')
        .replaceAll('⚠️', '')
        .replaceAll('⭐', '')
        .replaceAll('🌟', '')
        .replaceAll('🏆', '')
        .replaceAll('🥇', '(الأول)')
        .replaceAll('🥈', '(الثاني)')
        .replaceAll('🥉', '(الثالث)')
        .replaceAll('📅', '')
        .replaceAll('📝', '')
        .replaceAll('💵', '')
        .replaceAll('💡', '')
        .replaceAll('🎓', '')
        .replaceAll('👥', '')
        .replaceAll('📖', '')
        .replaceAll('✨', '')
        .replaceAll('✍️', '')
        .replaceAll('☕', '')
        .replaceAll('💰', '')
        .replaceAll('📋', '')
        .replaceAll('📊', '')
        .replaceAll('⚙️', '')
        .replaceAll('💬', '');

    s = s.replaceAll(_emojiRegExp, '');
    return s.replaceAll(RegExp(r'[ \t]+'), ' ').trim();
  }
}
