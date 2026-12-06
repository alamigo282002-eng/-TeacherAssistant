class FinanceCalculator {
  /// Rounds any floating-point value to 2 decimal places (standard currency cents)
  /// and eliminates negative zero (-0.0) artifacts.
  static double round(double val, [int decimals = 2]) {
    if (val.isNaN || val.isInfinite) return 0.0;
    // Fast path for 2 decimal places (cents)
    if (decimals == 2) {
      final rounded = (val * 100.0).roundToDouble() / 100.0;
      return rounded == -0.0 ? 0.0 : rounded;
    }
    num factor = 1.0;
    for (int i = 0; i < decimals; i++) {
      factor *= 10.0;
    }
    final rounded = (val * factor).roundToDouble() / factor;
    return rounded == -0.0 ? 0.0 : rounded;
  }

  /// Safe addition avoiding floating-point precision drift
  static double safeAdd(double a, double b) => round(a + b);

  /// Safe subtraction avoiding floating-point precision drift
  static double safeSubtract(double a, double b) => round(a - b);

  /// Calculate remaining balance safely: (totalDue - amountPaid).
  /// Returns 0.0 if paid amount exceeds or meets due amount.
  static double calculateRemaining(double totalDue, double amountPaid) {
    final diff = safeSubtract(totalDue, amountPaid);
    return diff <= 0.0 ? 0.0 : diff;
  }

  /// Calculate collection rate as a ratio between 0.0 and 1.0 safely
  static double calculateCollectionRate(double totalExpected, double totalCollected) {
    if (totalExpected <= 0.0) {
      return totalCollected > 0.0 ? 1.0 : 0.0;
    }
    final rate = totalCollected / totalExpected;
    return round(rate.clamp(0.0, 1.0), 4);
  }

  /// Calculate actual expected fee given the base price and discount details with precise rounding
  static double calculateDueAmount({
    required double basePrice,
    required double discountAmount,
    required String discountType,
    required bool isExempt,
  }) {
    if (isExempt || discountType == 'exempt') {
      return 0.0;
    }

    if (discountType == 'fixed' || discountType == 'sibling') {
      return round((basePrice - discountAmount).clamp(0.0, double.infinity));
    }

    if (discountType == 'percent') {
      // Prevent percentage > 100 or < 0
      final validPercent = discountAmount.clamp(0.0, 100.0);
      return round((basePrice * (1.0 - (validPercent / 100.0))).clamp(0.0, double.infinity));
    }

    return round(basePrice.clamp(0.0, double.infinity));
  }

  static const Map<String, String> _arabicToWesternDigits = {
    '٠': '0', '١': '1', '٢': '2', '٣': '3', '٤': '4',
    '٥': '5', '٦': '6', '٧': '7', '٨': '8', '٩': '9',
    '٫': '.', // Arabic decimal separator
    '٬': ',', // Arabic thousands separator
    '،': ',', // Arabic comma
  };

  /// Validates and parses string input into a safe non-negative monetary double.
  /// Handles both Western and Arabic-Indic numerals, and differentiates between
  /// thousands separators (e.g., 1,500 or 15,000) and decimal points (e.g., 150.50 or 15,5).
  /// Returns null if string is invalid, negative, NaN or infinite.
  static double? parseAmount(String? text) {
    if (text == null) return null;
    final clean = text.trim();
    if (clean.isEmpty) return null;

    final buffer = StringBuffer();
    for (int i = 0; i < clean.length; i++) {
      final char = clean[i];
      buffer.write(_arabicToWesternDigits[char] ?? char);
    }
    String normalized = buffer.toString().trim();

    // Differentiate comma as thousands separator vs decimal separator
    final hasComma = normalized.contains(',');
    final hasDot = normalized.contains('.');

    if (hasComma && hasDot) {
      final firstComma = normalized.indexOf(',');
      final lastDot = normalized.lastIndexOf('.');
      if (firstComma < lastDot) {
        // Standard format: 1,500.50 -> strip comma
        normalized = normalized.replaceAll(',', '');
      } else {
        // European format: 1.500,50 -> strip dot, comma becomes dot
        normalized = normalized.replaceAll('.', '').replaceAll(',', '.');
      }
    } else if (hasComma) {
      // If it matches thousands format: e.g. "1,500", "15,000", "1,000,000"
      final thousandsPattern = RegExp(r'^\d{1,3}(,\d{3})+$');
      if (thousandsPattern.hasMatch(normalized)) {
        normalized = normalized.replaceAll(',', '');
      } else {
        // E.g. "15,5" or "100,50" -> decimal separator
        normalized = normalized.replaceAll(',', '.');
      }
    }

    final parsed = double.tryParse(normalized);
    if (parsed == null || parsed.isNaN || parsed.isInfinite || parsed < 0) {
      return null;
    }
    return round(parsed);
  }

  /// Check if a monetary amount is valid
  static bool isValidAmount(double? amount) {
    if (amount == null) return false;
    return !amount.isNaN && !amount.isInfinite && amount >= 0;
  }
}
