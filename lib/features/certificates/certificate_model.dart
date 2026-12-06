/// ═══════════════════════════════════════════════════════════════════════════════
/// 📜 CERTIFICATE DATA MODEL (نموذج بيانات الشهادة الذكية)
/// Supports multiple distinct Egyptian visual layouts:
/// - school: المدارس الحكومية والأزهرية الرسمية بختم النسر والإطار الإسلامي
/// - tutor_center: مراكز الدروس والأستاذ الخصوصي بنمط لوحة شرف الأوائل ونجم الشهر
/// - print_shop: المطابع والمكتبات الكلاسيكية في مصر بإطار الجيلوش المذهب
/// - royal_luxury: الإصدار الملكي الفاخر مع العلامة المائية والوسام المذهب
/// Includes premium anti-fraud verification (QR, Serial Number, Watermarks, Seals)
/// ═══════════════════════════════════════════════════════════════════════════════
library;

enum CertificateDesignStyle {
  school,       // المدارس المصرية والأزهر
  tutorCenter,  // السنتر والأستاذ الخصوصي
  printShop,    // المطابع والمكتبات الكلاسيكية
  royalLuxury,  // التفوق الملكي الفاخر
  classicGold,  // 🥇 الذهبي الكلاسيك — إطار عربي مذهب بخلفية كريمية
  whiteGold,    // 🏅 الأبيض والذهبي — شريط أزرق/ذهبي مع ختم
  navyWave,     // 🌊 النيفي بلو — أمواج ذهبية وكحلية مع ميدالية
  floralTeal,   // 🌿 الزيتي الورود — إطار ورود ذهبية مع شريط أخضر
  officialBlue, // 🔵 الأزرق الرسمي — إطار guilloche فضي رأسي
}

enum CertificateSealType {
  eagleStamp,     // ختم النسر / الشعار الرسمي
  goldenMedal,    // وسام التميز والتفوق المذهب
  academicShield, // درع الأكاديمية والسنتر
  starRibbon,     // شريط نجم الشهر الذهبي
}

enum CertificateOrientation {
  landscape, // A4 أفقي
  portrait,  // A4 رأسي
}

class CertificateData {
  final String studentName;
  final String certificateTitle; // e.g. "شـهـادة تـقـديـر وتـفـوّق"
  final String groupName;
  final String subject;
  final String reason;
  final String quranVerse;
  final String rankOrGrade; // e.g. "المركز الأول", "الدرجة النهائية", "امتياز مع مرتبة الشرف"
  final String teacherName;
  final String institutionName; // e.g. "جمهورية مصر العربية - وزارة التربية والتعليم"
  final String dateStr;
  final String themeKey; // 'gold', 'navy', 'emerald', 'burgundy'

  // 🌟 Premium & Multi-Design Fields
  final CertificateDesignStyle designStyle;
  final CertificateOrientation orientation;
  final CertificateSealType sealType;
  final String serialNumber;
  final bool showQrCode;
  final String? customQrPayload;
  final bool showWatermark;
  final String watermarkText;
  final String principalTitle;
  final String principalName;
  final bool showThirdSignature;
  final String thirdSignatureTitle;

  const CertificateData({
    required this.studentName,
    this.certificateTitle = 'شـهـادة تـقـديـر وتـفـوّق',
    this.groupName = '',
    this.subject = '',
    this.reason = 'تقديراً لتميزه وتفوقه الدراسي الباهر وحصوله على أعلى الدرجات والالتزام بالأخلاق والواجبات المدرسية',
    this.quranVerse = '﴿ يَرْفَعِ اللَّهُ الَّذِينَ آمَنُوا مِنكُمْ وَالَّذِينَ أُوتُوا الْعِلْمَ دَرَجَاتٍ ﴾',
    this.rankOrGrade = 'المركز الأول',
    this.teacherName = 'المعلم',
    this.institutionName = 'جمهورية مصر العربية - وزارة التربية والتعليم',
    this.dateStr = '',
    this.themeKey = 'gold',
    this.designStyle = CertificateDesignStyle.school,
    this.orientation = CertificateOrientation.landscape,
    this.sealType = CertificateSealType.goldenMedal,
    this.serialNumber = 'EGY-2026-CERT',
    this.showQrCode = true,
    this.customQrPayload,
    this.showWatermark = true,
    this.watermarkText = 'مُعْتَمَد',
    this.principalTitle = 'مدير المدرسة / إدارة السنتر',
    this.principalName = '',
    this.showThirdSignature = false,
    this.thirdSignatureTitle = 'ولي الأمر',
  });

  /// Verification payload formatted for QR scanning
  String get qrVerificationData {
    if (customQrPayload != null && customQrPayload!.isNotEmpty) {
      return customQrPayload!;
    }
    return 'شهادة تفوق معتمدة | الطالب: $studentName | المادة: $subject | التقدير: $rankOrGrade | المعلم: $teacherName | رقم المسلسل: $serialNumber | التاريخ: $dateStr';
  }

  CertificateData copyWith({
    String? studentName,
    String? certificateTitle,
    String? groupName,
    String? subject,
    String? reason,
    String? quranVerse,
    String? rankOrGrade,
    String? teacherName,
    String? institutionName,
    String? dateStr,
    String? themeKey,
    CertificateDesignStyle? designStyle,
    CertificateOrientation? orientation,
    CertificateSealType? sealType,
    String? serialNumber,
    bool? showQrCode,
    String? customQrPayload,
    bool? showWatermark,
    String? watermarkText,
    String? principalTitle,
    String? principalName,
    bool? showThirdSignature,
    String? thirdSignatureTitle,
  }) {
    return CertificateData(
      studentName: studentName ?? this.studentName,
      certificateTitle: certificateTitle ?? this.certificateTitle,
      groupName: groupName ?? this.groupName,
      subject: subject ?? this.subject,
      reason: reason ?? this.reason,
      quranVerse: quranVerse ?? this.quranVerse,
      rankOrGrade: rankOrGrade ?? this.rankOrGrade,
      teacherName: teacherName ?? this.teacherName,
      institutionName: institutionName ?? this.institutionName,
      dateStr: dateStr ?? this.dateStr,
      themeKey: themeKey ?? this.themeKey,
      designStyle: designStyle ?? this.designStyle,
      orientation: orientation ?? this.orientation,
      sealType: sealType ?? this.sealType,
      serialNumber: serialNumber ?? this.serialNumber,
      showQrCode: showQrCode ?? this.showQrCode,
      customQrPayload: customQrPayload ?? this.customQrPayload,
      showWatermark: showWatermark ?? this.showWatermark,
      watermarkText: watermarkText ?? this.watermarkText,
      principalTitle: principalTitle ?? this.principalTitle,
      principalName: principalName ?? this.principalName,
      showThirdSignature: showThirdSignature ?? this.showThirdSignature,
      thirdSignatureTitle: thirdSignatureTitle ?? this.thirdSignatureTitle,
    );
  }
}
