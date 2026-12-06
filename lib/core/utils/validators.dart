class AppValidators {
  static String? required(String? value, [String? fieldName]) {
    if (value == null || value.trim().isEmpty) {
      return fieldName != null ? '$fieldName مطلوب' : 'هذا الحقل مطلوب';
    }
    return null;
  }

  static String? name(String? value, [String? fieldName, int minLength = 2]) {
    if (value == null || value.trim().isEmpty) {
      return fieldName != null ? '$fieldName مطلوب' : 'هذا الحقل مطلوب';
    }
    if (value.trim().length < minLength) {
      return fieldName != null
          ? 'يجب أن يحتوي $fieldName على $minLength أحرف على الأقل'
          : 'الاسم قصير جداً (حرفان على الأقل)';
    }
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return null; // optional
    final cleaned = value.replaceAll(RegExp(r'[\s\-]'), '');
    if (cleaned.length < 10) return 'رقم الهاتف غير صحيح';
    if (!RegExp(r'^\+?[0-9]{10,15}$').hasMatch(cleaned)) {
      return 'رقم الهاتف غير صحيح';
    }
    return null;
  }

  static String? requiredPhone(String? value) {
    if (value == null || value.trim().isEmpty) return 'رقم الهاتف مطلوب';
    return phone(value);
  }

  static String? positiveNumber(String? value, [String? fieldName]) {
    if (value == null || value.trim().isEmpty) {
      return fieldName != null ? '$fieldName مطلوب' : 'هذا الحقل مطلوب';
    }
    final n = double.tryParse(value.trim());
    if (n == null || n <= 0) return 'يجب أن يكون رقماً موجباً أكبر من صفر';
    return null;
  }

  static String? nonNegativeNumber(String? value, [String? fieldName]) {
    if (value == null || value.trim().isEmpty) {
      return fieldName != null ? '$fieldName مطلوب' : 'هذا الحقل مطلوب';
    }
    final n = double.tryParse(value.trim());
    if (n == null || n < 0) return 'لا يمكن أن يكون الرقم سالباً (يجب أن يكون 0 أو أكبر)';
    return null;
  }

  static String? percent(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final n = double.tryParse(value.trim());
    if (n == null || n < 0 || n > 100) return 'النسبة يجب أن تكون بين 0 و 100%';
    return null;
  }

  static String? marks(String? value, double totalMarks) {
    if (value == null || value.trim().isEmpty) return null; // marks are optional
    final n = double.tryParse(value.trim());
    if (n == null || n < 0) return 'الدرجة لا يمكن أن تكون سالبة';
    if (n > totalMarks) return 'الدرجة لا يمكن أن تتجاوز الدرجة العظمى ($totalMarks)';
    return null;
  }

  static String? recitation(String? value, [double maxMarks = 10.0]) {
    if (value == null || value.trim().isEmpty) return null;
    final n = double.tryParse(value.trim());
    if (n == null || n < 0) return 'درجة التسميع لا يمكن أن تكون سالبة';
    if (n > maxMarks) return 'درجة التسميع لا يمكن أن تزيد عن الدرجة العظمى ($maxMarks)';
    return null;
  }

  static String? date(String? value) {
    if (value == null || value.trim().isEmpty) return 'التاريخ مطلوب';
    final d = DateTime.tryParse(value);
    if (d == null) return 'تنسيق التاريخ غير صحيح';
    return null;
  }

  /// Clean phone number for WhatsApp/calls (Egyptian format)
  static String cleanPhone(String phone) {
    String cleaned = phone.replaceAll(RegExp(r'[\s\-]'), '');
    if (cleaned.startsWith('0') && cleaned.length == 11) {
      cleaned = '2$cleaned'; // Egypt country code
    } else if (!cleaned.startsWith('+') && !cleaned.startsWith('2')) {
      cleaned = '2$cleaned';
    }
    return cleaned.startsWith('+') ? cleaned.substring(1) : cleaned;
  }
}
