import 'package:pdf/pdf.dart';

/// نظام التصميم الموحد لمستندات الـ PDF (الألوان، المقاسات، المسافات، والحواف).
/// يضمن عدم كتابة ألوان أو أحجام مباشرة داخل القوالب ويسهل الطباعة بالأبيض والأسود.
class PdfTheme {
  final PdfColor primary;
  final PdfColor text;
  final PdfColor muted;
  final PdfColor line;
  final PdfColor fillSoft;
  final PdfColor success;
  final PdfColor warning;
  final PdfColor danger;

  // الأحجام
  final double titleSize;
  final double sectionTitleSize;
  final double bodySize;
  final double smallSize;

  // المسافات
  final double space4;
  final double space8;
  final double space12;
  final double space20;

  // الهامش العام والحواف
  final double margin;
  final double borderRadius;

  const PdfTheme({
    this.primary = const PdfColor.fromInt(0xFF1F3A5F),
    this.text = const PdfColor.fromInt(0xFF1A1A1A),
    this.muted = const PdfColor.fromInt(0xFF555555),
    this.line = const PdfColor.fromInt(0xFFD0D7DE),
    this.fillSoft = const PdfColor.fromInt(0xFFF6F8FA),
    this.success = const PdfColor.fromInt(0xFF1A7F37),
    this.warning = const PdfColor.fromInt(0xFFD97706),
    this.danger = const PdfColor.fromInt(0xFFCF222E),
    this.titleSize = 20.0,
    this.sectionTitleSize = 13.0,
    this.bodySize = 11.0,
    this.smallSize = 9.0,
    this.space4 = 4.0,
    this.space8 = 8.0,
    this.space12 = 12.0,
    this.space20 = 20.0,
    this.margin = 28.0,
    this.borderRadius = 4.0,
  });

  /// خيارات الألوان المميزة المتاحة من الإعدادات (5 خيارات جاهزة ومناسبة للطباعة).
  static const List<({String key, String name, int colorValue})> presetAccents = [
    (key: 'navy', name: 'أزرق كحلي رسمي', colorValue: 0xFF1F3A5F),
    (key: 'teal', name: 'أخضر بترولي وقور', colorValue: 0xFF0E6251),
    (key: 'charcoal', name: 'فحمي داكن (طباعة مثالية)', colorValue: 0xFF2C3E50),
    (key: 'burgundy', name: 'خمري ملكي', colorValue: 0xFF641E16),
    (key: 'slate', name: 'أردوازي هادئ', colorValue: 0xFF1B4F72),
  ];

  /// إنشاء ثيم مع لون مميز مخصص (مثلاً من الإعدادات).
  factory PdfTheme.withPrimary(int primaryValue) {
    return PdfTheme(primary: PdfColor.fromInt(primaryValue));
  }

  /// الثيم الافتراضي المعتمد.
  static const PdfTheme standard = PdfTheme();
}
