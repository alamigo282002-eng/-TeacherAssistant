import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../certificate_model.dart';

/// ═══════════════════════════════════════════════════════════════════════════════
/// 🎨 CERTIFICATE VISUAL RENDERER (المحرك البصري لتصاميم الشهادات المتعددة)
/// Renders 4 authentic Egyptian certificate layouts:
/// 1. School (المدارس المصرية والأزهر): ختم النسر، إطار رسمي، وتواقيع المدرسة
/// 2. Tutor Center (السنتر والأستاذ الخصوصي): لوحة شرف الأوائل، باركود التحقق، وكأس التميز
/// 3. Print Shop (المطابع والمكتبات الكلاسيكية): إطار الجيلوش المذهب والشريطة الحمراء
/// 4. Royal Luxury (الإصدار الملكي الفاخر): الزمرد الملكي، شارة الشرف، والعلامة المائية
/// Supports Landscape (842x595) & Portrait (595x842)
/// ═══════════════════════════════════════════════════════════════════════════════
class CertificateVisualRenderer extends StatelessWidget {
  final CertificateData cert;
  final bool isInteractive;
  final void Function(String title, String initialValue, void Function(String) onSave)? onEditField;

  const CertificateVisualRenderer({
    super.key,
    required this.cert,
    this.isInteractive = false,
    this.onEditField,
  });

  @override
  Widget build(BuildContext context) {
    final isPortrait = cert.orientation == CertificateOrientation.portrait;
    final width = isPortrait ? 595.0 : 842.0;
    final height = isPortrait ? 842.0 : 595.0;

    return AspectRatio(
      aspectRatio: width / height,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: width,
          height: height,
          child: _buildLayout(context, isPortrait),
        ),
      ),
    );
  }

  Widget _buildLayout(BuildContext context, bool isPortrait) {
    switch (cert.designStyle) {
      case CertificateDesignStyle.tutorCenter:
        return _buildTutorCenterDesign(context, isPortrait);
      case CertificateDesignStyle.printShop:
        return _buildPrintShopDesign(context, isPortrait);
      case CertificateDesignStyle.royalLuxury:
        return _buildRoyalLuxuryDesign(context, isPortrait);
      case CertificateDesignStyle.classicGold:
        return _buildClassicGoldDesign(context, isPortrait);
      case CertificateDesignStyle.whiteGold:
        return _buildWhiteGoldDesign(context, isPortrait);
      case CertificateDesignStyle.navyWave:
        return _buildNavyWaveDesign(context, isPortrait);
      case CertificateDesignStyle.floralTeal:
        return _buildFloralTealDesign(context, isPortrait);
      case CertificateDesignStyle.officialBlue:
        return _buildOfficialBlueDesign(context, isPortrait);
      case CertificateDesignStyle.school:
        return _buildEgyptianSchoolDesign(context, isPortrait);
    }
  }

  Color _getPrimaryColor() {
    switch (cert.themeKey) {
      case 'navy':
        return const Color(0xFF1E3A8A);
      case 'emerald':
        return const Color(0xFF065F46);
      case 'burgundy':
        return const Color(0xFF831843);
      case 'gold':
      default:
        return const Color(0xFF854D0E);
    }
  }

  Color _getSecondaryColor() {
    switch (cert.themeKey) {
      case 'navy':
        return const Color(0xFFD97706);
      case 'emerald':
        return const Color(0xFFD4AF37);
      case 'burgundy':
        return const Color(0xFFD97706);
      case 'gold':
      default:
        return const Color(0xFF1A422F);
    }
  }

  // ═════════════════════════════════════════════════════════════════════════════
  // 🏫 1. EGYPTIAN SCHOOL & AZHAR DESIGN (تصميم المدارس المصرية والأزهر)
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildEgyptianSchoolDesign(BuildContext context, bool isPortrait) {
    final primary = _getPrimaryColor();
    final secondary = _getSecondaryColor();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primary, width: 6),
      ),
      padding: const EdgeInsets.all(10),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: secondary, width: 2),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
        child: Stack(
          children: [
            // Watermark if enabled
            if (cert.showWatermark)
              Positioned.fill(
                child: Center(
                  child: Opacity(
                    opacity: 0.05,
                    child: Transform.rotate(
                      angle: -0.3,
                      child: Text(
                        cert.watermarkText.isNotEmpty ? cert.watermarkText : 'وزارة التربية والتعليم',
                        style: GoogleFonts.alexandria(
                          fontSize: isPortrait ? 56 : 72,
                          fontWeight: FontWeight.w900,
                          color: primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Content
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 1. Official 3-Column School Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Right: Official Ministry / Republic Tree
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('جمهورية مصر العربية', style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.bold, color: primary)),
                        Text(cert.institutionName.isNotEmpty ? cert.institutionName : 'وزارة التربية والتعليم والتعليم الفني', style: GoogleFonts.alexandria(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black87)),
                        if (cert.groupName.isNotEmpty)
                          Text('مجموعة / فصل: ${cert.groupName}', style: GoogleFonts.alexandria(fontSize: 10, color: const Color(0xFF475569))),
                      ],
                    ),

                    // Center: Republic Eagle / Official Ministry Insignia Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: primary.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.school_rounded, color: primary, size: 20),
                          const SizedBox(width: 6),
                          Text(
                            'سجل أوائل الطلاب والمتفوقين',
                            style: GoogleFonts.alexandria(fontSize: 11.5, fontWeight: FontWeight.bold, color: primary),
                          ),
                        ],
                      ),
                    ),

                    // Left: Serial Number & Date
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('رقم القيد: ${cert.serialNumber}', style: GoogleFonts.changa(fontSize: 10, fontWeight: FontWeight.bold, color: primary)),
                        Text('العام الدراسي: 2026/2025م', style: GoogleFonts.alexandria(fontSize: 10, color: const Color(0xFF475569))),
                        if (cert.subject.isNotEmpty)
                          Text('مادة: ${cert.subject}', style: GoogleFonts.alexandria(fontSize: 10.5, fontWeight: FontWeight.bold, color: secondary)),
                      ],
                    ),
                  ],
                ),

                // 2. Quranic Verse / Slogan
                if (cert.quranVerse.isNotEmpty)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      decoration: BoxDecoration(
                        color: secondary.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        cert.quranVerse,
                        style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: primary),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),

                // 3. Official Calligraphic Title Banner
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 38, vertical: 7),
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Text(
                      cert.certificateTitle,
                      style: GoogleFonts.alexandria(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                ),

                // 4. Formal School Introduction
                Text(
                  'تشهد إدارة المدرسة وأسرة التعليم بكل فخر واعتزاز بأن الطالب / الطالبة:',
                  style: GoogleFonts.alexandria(fontSize: 12.5, color: const Color(0xFF1E293B)),
                  textAlign: TextAlign.center,
                ),

                // 5. Prominent Student Name with Traditional Dual Underline
                Center(
                  child: Column(
                    children: [
                      Text(
                        cert.studentName,
                        style: GoogleFonts.alexandria(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: primary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 3),
                      Container(width: 240, height: 2, color: secondary),
                      const SizedBox(height: 2),
                      Container(width: 140, height: 1.5, color: primary),
                    ],
                  ),
                ),

                // 6. Reason Description & Achievement
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    cert.reason,
                    style: GoogleFonts.alexandria(fontSize: 12.5, height: 1.4, color: const Color(0xFF334155)),
                    textAlign: TextAlign.center,
                  ),
                ),

                // Rank Badge if present
                if (cert.rankOrGrade.isNotEmpty)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      decoration: BoxDecoration(
                        color: secondary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: secondary, width: 1.2),
                      ),
                      child: Text(
                        'التقدير والشرف: ${cert.rankOrGrade}',
                        style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: primary),
                      ),
                    ),
                  ),

                // 7. Footer: Dual Official Signatures & Traditional School Stamp Seal
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Right: Class Teacher / Subject Teacher
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('مدرس المادة:', style: GoogleFonts.alexandria(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF475569))),
                        const SizedBox(height: 2),
                        Text('أ. ${cert.teacherName}', style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: primary)),
                        const SizedBox(height: 5),
                        Container(width: 80, height: 1, color: primary),
                        Text('التوقيع والاعتماد', style: GoogleFonts.alexandria(fontSize: 9, color: const Color(0xFF64748B))),
                      ],
                    ),

                    // Center: Official School Circular Stamp & QR Code
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildSealWidget(cert.sealType, primary, secondary),
                        if (cert.showQrCode) ...[
                          const SizedBox(width: 12),
                          _buildQrWidget(cert, primary, 48),
                        ],
                      ],
                    ),

                    // Left: School Principal & Issue Date
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(cert.principalTitle.isNotEmpty ? cert.principalTitle : 'ناظر / مدير المدرسة:', style: GoogleFonts.alexandria(fontSize: 11, fontWeight: FontWeight.bold, color: const Color(0xFF475569))),
                        const SizedBox(height: 2),
                        Text(cert.principalName.isNotEmpty ? cert.principalName : 'يعتمد رسميـاً', style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.bold, color: primary)),
                        const SizedBox(height: 5),
                        Container(width: 80, height: 1, color: primary),
                        Text('تحريراً في: ${cert.dateStr}', style: GoogleFonts.alexandria(fontSize: 9.5, color: const Color(0xFF64748B))),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  // 🌟 2. TUTOR & PRIVATE CENTER DESIGN (تصميم المدرسين والسناتر الخاصة)
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildTutorCenterDesign(BuildContext context, bool isPortrait) {
    final primary = _getPrimaryColor();
    final secondary = _getSecondaryColor();

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFFFFFF),
            primary.withValues(alpha: 0.04),
            secondary.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primary, width: 4.5),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.15),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: secondary.withValues(alpha: 0.6), width: 1.5),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top Star Student Header Banner
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: secondary.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.star_rounded, color: secondary, size: 20),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('لوحة شرف الأوائل والصفوة', style: GoogleFonts.changa(fontSize: 12, fontWeight: FontWeight.bold, color: primary)),
                        Text('أكاديمية التفوق العلمي والدروس الخصوصية', style: GoogleFonts.alexandria(fontSize: 10, color: const Color(0xFF64748B))),
                      ],
                    ),
                  ],
                ),

                // Center Trophy Ribbon
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [primary, primary.withValues(alpha: 0.85)]),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.emoji_events_rounded, color: Color(0xFFFDE047), size: 16),
                      const SizedBox(width: 6),
                      Text(
                        cert.rankOrGrade.isNotEmpty ? cert.rankOrGrade : 'نجم الشهر المتفوق',
                        style: GoogleFonts.changa(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ],
                  ),
                ),

                // QR Anti-fraud code preview
                if (cert.showQrCode)
                  _buildQrWidget(cert, primary, 44)
                else
                  Text('كود: ${cert.serialNumber}', style: GoogleFonts.changa(fontSize: 10, fontWeight: FontWeight.bold, color: primary)),
              ],
            ),

            // Verse / Motivational Quote
            if (cert.quranVerse.isNotEmpty)
              Center(
                child: Text(
                  cert.quranVerse,
                  style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.bold, color: primary),
                  textAlign: TextAlign.center,
                ),
              ),

            // Dynamic Main Title
            Center(
              child: Column(
                children: [
                  Text(
                    cert.certificateTitle,
                    style: GoogleFonts.changa(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: primary,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                    decoration: BoxDecoration(
                      color: secondary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'شهادة امتياز وتكريم تُمنح بكل فخر واعتزاز إلى:',
                      style: GoogleFonts.alexandria(fontSize: 11.5, color: const Color(0xFF334155)),
                    ),
                  ),
                ],
              ),
            ),

            // High Impact Student Banner
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: primary, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.12),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  cert.studentName,
                  style: GoogleFonts.alexandria(
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    color: primary,
                  ),
                ),
              ),
            ),

            // Reason & Group Details
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    cert.reason,
                    style: GoogleFonts.alexandria(fontSize: 12.5, height: 1.35, color: const Color(0xFF1E293B)),
                    textAlign: TextAlign.center,
                  ),
                ),
                if (cert.subject.isNotEmpty || cert.groupName.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (cert.subject.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('المادة: ${cert.subject}', style: GoogleFonts.alexandria(fontSize: 11, fontWeight: FontWeight.bold, color: primary)),
                        ),
                      if (cert.groupName.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: secondary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text('المجموعة: ${cert.groupName}', style: GoogleFonts.alexandria(fontSize: 11, fontWeight: FontWeight.bold, color: secondary)),
                        ),
                    ],
                  ),
                ],
              ],
            ),

            // Footer: Teacher signature and Center Management
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Teacher
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('أستاذ المادة والمدرب الأكاديمي:', style: GoogleFonts.alexandria(fontSize: 10.5, color: const Color(0xFF64748B))),
                    Text('أ. ${cert.teacherName}', style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: primary)),
                    const SizedBox(height: 4),
                    Container(width: 80, height: 1.5, color: primary),
                  ],
                ),

                // Center Golden Seal
                _buildSealWidget(cert.sealType, primary, secondary),

                // Center Admin & Date
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('إدارة المركز الأكاديمي', style: GoogleFonts.alexandria(fontSize: 10.5, color: const Color(0xFF64748B))),
                    Text('معتمد رسمياً', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: secondary)),
                    const SizedBox(height: 4),
                    Text('بتاريخ: ${cert.dateStr}', style: GoogleFonts.alexandria(fontSize: 10, color: const Color(0xFF64748B))),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  // 📜 3. CLASSIC EGYPTIAN PRINT SHOP DESIGN (المطابع والمكتبات في مصر - الفجالة)
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildPrintShopDesign(BuildContext context, bool isPortrait) {
    final primary = _getPrimaryColor();
    final secondary = _getSecondaryColor();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFCFBF7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFB45309), width: 3.5),
      ),
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD97706), width: 1.5),
        ),
        padding: const EdgeInsets.all(6),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF92400E), width: 0.8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Top Bar with Guilloche Rosette Frame
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('« وَقُلِ اعْمَلُوا فَسَيَرَى اللَّهُ عَمَلَكُمْ وَرَسُولُهُ وَالْمُؤْمِنُونَ »', style: GoogleFonts.alexandria(fontSize: 10.5, fontWeight: FontWeight.bold, color: const Color(0xFF92400E))),
                  Text('كود المستند: ${cert.serialNumber}', style: GoogleFonts.changa(fontSize: 10, color: const Color(0xFF78350F))),
                ],
              ),

              // Classic Formal Header
              Center(
                child: Column(
                  children: [
                    Text(
                      cert.institutionName.isNotEmpty ? cert.institutionName : 'جمهورية مصر العربية - قطاع التعليم والتدريب',
                      style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.bold, color: const Color(0xFF78350F)),
                    ),
                    const SizedBox(height: 6),
                    // Traditional Ornate Ribbon
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF92400E), Color(0xFFB45309), Color(0xFF92400E)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        cert.certificateTitle,
                        style: GoogleFonts.alexandria(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFFFBEB),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Classical Statement
              Text(
                'تقديراً للجهود المتميزة وتتويجاً لمسيرة الجد والاجتهاد، يُشرفنا منح هذه الشهادة إلى:',
                style: GoogleFonts.alexandria(fontSize: 12, color: const Color(0xFF451A03)),
                textAlign: TextAlign.center,
              ),

              // Student Name
              Center(
                child: Text(
                  cert.studentName,
                  style: GoogleFonts.alexandria(
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF78350F),
                  ),
                ),
              ),

              // Reason
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  cert.reason,
                  style: GoogleFonts.alexandria(fontSize: 12, height: 1.4, color: const Color(0xFF334155)),
                  textAlign: TextAlign.center,
                ),
              ),

              // Triple Signatures (Traditional Egyptian Print Shop Setup)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Signature 1: المعلم المشرف
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('أستاذ المادة المشرف:', style: GoogleFonts.alexandria(fontSize: 10, color: const Color(0xFF78350F))),
                      Text('أ. ${cert.teacherName}', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: const Color(0xFF92400E))),
                      const SizedBox(height: 4),
                      Container(width: 70, height: 1, color: const Color(0xFF92400E)),
                    ],
                  ),

                  // Center Seal: Gold Rosette with Red Ribbon
                  _buildSealWidget(cert.sealType, primary, secondary),

                  // Signature 2: إدارة المركز / ولي الأمر
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('يعتمد / الإدارة العامة:', style: GoogleFonts.alexandria(fontSize: 10, color: const Color(0xFF78350F))),
                      Text('خاتم وتوقيع الاعتماد', style: GoogleFonts.alexandria(fontSize: 11.5, fontWeight: FontWeight.bold, color: const Color(0xFF92400E))),
                      const SizedBox(height: 4),
                      Text('تحريراً في: ${cert.dateStr}', style: GoogleFonts.alexandria(fontSize: 9.5, color: const Color(0xFF78350F))),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  // 👑 4. ROYAL LUXURY VIP DESIGN (الإصدار الملكي الفاخر)
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildRoyalLuxuryDesign(BuildContext context, bool isPortrait) {
    const royalEmerald = Color(0xFF022C22);
    const royalGold = Color(0xFFCA8A04);
    const royalGoldLight = Color(0xFFFEF08A);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF041E17),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: royalGold, width: 4),
        boxShadow: [
          BoxShadow(
            color: royalGold.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(10),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: royalGold.withValues(alpha: 0.6), width: 1.5),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
        child: Stack(
          children: [
            // Watermark
            if (cert.showWatermark)
              Positioned.fill(
                child: Center(
                  child: Opacity(
                    opacity: 0.06,
                    child: Icon(Icons.workspace_premium_rounded, size: 260, color: royalGoldLight),
                  ),
                ),
              ),

            // Content
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top Royal Crest
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.shield_rounded, color: royalGold, size: 18),
                        const SizedBox(width: 6),
                        Text('وسام الامتياز الملكي', style: GoogleFonts.changa(fontSize: 11.5, fontWeight: FontWeight.bold, color: royalGoldLight)),
                      ],
                    ),
                    if (cert.showQrCode)
                      _buildQrWidget(cert, royalGold, 44)
                    else
                      Text(cert.serialNumber, style: GoogleFonts.changa(fontSize: 10, color: royalGoldLight)),
                  ],
                ),

                // Quran
                if (cert.quranVerse.isNotEmpty)
                  Center(
                    child: Text(
                      cert.quranVerse,
                      style: GoogleFonts.alexandria(fontSize: 12.5, fontWeight: FontWeight.bold, color: royalGoldLight),
                      textAlign: TextAlign.center,
                    ),
                  ),

                // Title
                Center(
                  child: Column(
                    children: [
                      Text(
                        cert.certificateTitle,
                        style: GoogleFonts.alexandria(
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                          color: royalGoldLight,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'وثيقة تقدير ملكية صادرة بكل اعتزاز للطالب المتميز:',
                        style: GoogleFonts.alexandria(fontSize: 11.5, color: const Color(0xFFD1D5DB)),
                      ),
                    ],
                  ),
                ),

                // Student Name in Royal Golden Badge
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 6),
                    decoration: BoxDecoration(
                      color: royalEmerald,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: royalGold, width: 1.5),
                    ),
                    child: Text(
                      cert.studentName,
                      style: GoogleFonts.alexandria(
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),

                // Reason
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    cert.reason,
                    style: GoogleFonts.alexandria(fontSize: 12, height: 1.35, color: const Color(0xFFE2E8F0)),
                    textAlign: TextAlign.center,
                  ),
                ),

                // Footer
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('أستاذ المادة:', style: GoogleFonts.alexandria(fontSize: 10, color: royalGoldLight)),
                        Text('أ. ${cert.teacherName}', style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white)),
                        const SizedBox(height: 4),
                        Container(width: 70, height: 1, color: royalGold),
                      ],
                    ),
                    _buildSealWidget(cert.sealType, royalEmerald, royalGold),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('التاريخ والاعتماد:', style: GoogleFonts.alexandria(fontSize: 10, color: royalGoldLight)),
                        Text(cert.dateStr, style: GoogleFonts.changa(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.white)),
                        const SizedBox(height: 4),
                        Container(width: 70, height: 1, color: royalGold),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  // 🥇 5. CLASSIC GOLD ARABIC DESIGN — إطار عربي مذهب بخلفية كريمية
  // تحاكي: شهادة شكر وتقدير بإطار عربي كلاسيك ذهبي داكن على خلفية بيج
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildClassicGoldDesign(BuildContext context, bool isPortrait) {
    const creamBg    = Color(0xFFF5EDD8);
    const goldDark   = Color(0xFF7B5A1E);
    const goldMid    = Color(0xFFC49A2A);
    const goldLight  = Color(0xFFE8C96E);
    const inkDark    = Color(0xFF2C1A08);

    return Container(
      decoration: BoxDecoration(
        color: creamBg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Stack(
        children: [
          // ── الإطار الخارجي: أربعة أضلاع مزدوجة ───────────────────────────
          Positioned.fill(
            child: CustomPaint(painter: _ClassicGoldBorderPainter()),
          ),

          // ── زخارف الزوايا ─────────────────────────────────────────────────
          Positioned(top: 6,    left: 6,    child: _cornerOrnament(goldDark, 32)),
          Positioned(top: 6,    right: 6,   child: _cornerOrnament(goldDark, 32)),
          Positioned(bottom: 6, left: 6,    child: _cornerOrnament(goldDark, 32)),
          Positioned(bottom: 6, right: 6,   child: _cornerOrnament(goldDark, 32)),

          // ── المحتوى الداخلي ────────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isPortrait ? 36 : 54,
              vertical:   isPortrait ? 44 : 30,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // العنوان بالخط العربي الكلاسيكي
                Column(
                  children: [
                    // خط فاصل مذهب
                    _goldDivider(goldMid, goldLight),
                    const SizedBox(height: 8),
                    Text(
                      cert.certificateTitle,
                      style: GoogleFonts.alexandria(
                        fontSize: isPortrait ? 26 : 28,
                        fontWeight: FontWeight.w900,
                        color: goldDark,
                        letterSpacing: 1.2,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    _goldDivider(goldMid, goldLight),
                  ],
                ),

                // الآية القرآنية
                if (cert.quranVerse.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: goldMid.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: goldMid.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      cert.quranVerse,
                      style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: goldDark),
                      textAlign: TextAlign.center,
                    ),
                  ),

                // نص المنح
                Text(
                  'يُشرفنا أن نُقدم هذه الشهادة تقديراً وعرفاناً للطالب المتفوق:',
                  style: GoogleFonts.alexandria(fontSize: 12.5, color: inkDark),
                  textAlign: TextAlign.center,
                ),

                // اسم الطالب مع تسطير ذهبي
                Center(
                  child: Column(
                    children: [
                      Text(
                        cert.studentName,
                        style: GoogleFonts.alexandria(
                          fontSize: isPortrait ? 28 : 30,
                          fontWeight: FontWeight.w900,
                          color: goldDark,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 220,
                        height: 2.5,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [creamBg, goldMid, goldLight, goldMid, creamBg],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // سبب المنح
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    cert.reason,
                    style: GoogleFonts.alexandria(fontSize: 12, height: 1.5, color: inkDark),
                    textAlign: TextAlign.center,
                  ),
                ),

                // الشريط الذهبي + التقدير
                if (cert.rankOrGrade.isNotEmpty)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 5),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [goldDark, goldMid, goldDark],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        cert.rankOrGrade,
                        style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: creamBg),
                      ),
                    ),
                  ),

                // التوقيعات والتاريخ
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('أستاذ المادة:', style: GoogleFonts.alexandria(fontSize: 10, color: goldDark)),
                        Text('أ. ${cert.teacherName}', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: inkDark)),
                        const SizedBox(height: 4),
                        Container(width: 80, height: 1, color: goldMid),
                      ],
                    ),
                    _buildSealWidget(cert.sealType, goldDark, goldMid),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('التاريخ:', style: GoogleFonts.alexandria(fontSize: 10, color: goldDark)),
                        Text(cert.dateStr, style: GoogleFonts.changa(fontSize: 11, fontWeight: FontWeight.bold, color: inkDark)),
                        const SizedBox(height: 4),
                        Container(width: 80, height: 1, color: goldMid),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // QR في الزاوية السفلى اليسرى
          if (cert.showQrCode)
            Positioned(
              bottom: 18,
              left: 18,
              child: _buildQrWidget(cert, goldDark, 40),
            ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  // 🏅 6. WHITE & GOLD RIBBON DESIGN — أبيض وذهبي مع شريط وختم
  // تحاكي: شهادة بيضاء بنقش خلفي وشريط أزرق/ذهبي في الزوايا
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildWhiteGoldDesign(BuildContext context, bool isPortrait) {
    const white    = Color(0xFFFFFFFF);
    const navyBlue = Color(0xFF1A2744);
    const gold     = Color(0xFFD4A017);
    const darkText = Color(0xFF1E293B);
    const mutedText= Color(0xFF64748B);

    return Container(
      decoration: BoxDecoration(
        color: white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: gold, width: 1.5),
      ),
      child: Stack(
        children: [
          // ── نقش خلفي خفيف ─────────────────────────────────────────────────
          Positioned.fill(
            child: CustomPaint(painter: _CrosshatchPatternPainter(color: const Color(0x0A1A2744))),
          ),

          // ── إطار ذهبي داخلي ───────────────────────────────────────────────
          Positioned(
            top: 14, left: 14, right: 14, bottom: 14,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: gold, width: 1.2),
              ),
            ),
          ),

          // ── شريط كحلي/ذهبي — الزاوية العلوية اليسرى ──────────────────────
          Positioned(
            top: 0, left: 0,
            child: CustomPaint(
              painter: _RibbonCornerPainter(primary: navyBlue, accent: gold, corner: 'topLeft'),
              size: Size(isPortrait ? 90 : 130, isPortrait ? 100 : 130),
            ),
          ),

          // ── شريط كحلي/ذهبي — الزاوية السفلية اليمنى ─────────────────────
          Positioned(
            bottom: 0, right: 0,
            child: CustomPaint(
              painter: _RibbonCornerPainter(primary: navyBlue, accent: gold, corner: 'bottomRight'),
              size: Size(isPortrait ? 90 : 130, isPortrait ? 100 : 130),
            ),
          ),

          // ── الختم (badge) في الزاوية العلوية اليسرى فوق الشريط ───────────
          Positioned(
            top: isPortrait ? 10 : 14,
            left: isPortrait ? 10 : 14,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: navyBlue,
                border: Border.all(color: gold, width: 2.5),
                boxShadow: [BoxShadow(color: gold.withValues(alpha: 0.3), blurRadius: 6)],
              ),
              child: const Icon(Icons.menu_book_rounded, color: Colors.white, size: 22),
            ),
          ),

          // ── المحتوى ────────────────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(
              isPortrait ? 28 : 44,
              isPortrait ? 34 : 28,
              isPortrait ? 28 : 44,
              isPortrait ? 28 : 22,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // العنوان
                Center(
                  child: Column(
                    children: [
                      Text(
                        cert.certificateTitle,
                        style: GoogleFonts.alexandria(
                          fontSize: isPortrait ? 24 : 26,
                          fontWeight: FontWeight.w900,
                          color: gold,
                          letterSpacing: 0.8,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        height: 1.5,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.transparent, gold, gold, Colors.transparent],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // الآية
                if (cert.quranVerse.isNotEmpty)
                  Text(
                    cert.quranVerse,
                    style: GoogleFonts.alexandria(fontSize: 11.5, fontWeight: FontWeight.bold, color: navyBlue),
                    textAlign: TextAlign.center,
                  ),

                // نص المنح
                Text(
                  'يُسعدنا تكريم الطالب المتميز:',
                  style: GoogleFonts.alexandria(fontSize: 12, color: mutedText),
                  textAlign: TextAlign.center,
                ),

                // الاسم
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 6),
                    decoration: BoxDecoration(
                      color: navyBlue.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: gold.withValues(alpha: 0.6), width: 1.2),
                    ),
                    child: Text(
                      cert.studentName,
                      style: GoogleFonts.alexandria(
                        fontSize: isPortrait ? 26 : 28,
                        fontWeight: FontWeight.w900,
                        color: navyBlue,
                      ),
                    ),
                  ),
                ),

                // السبب
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    cert.reason,
                    style: GoogleFonts.alexandria(fontSize: 11.5, height: 1.4, color: darkText),
                    textAlign: TextAlign.center,
                  ),
                ),

                // التقدير
                if (cert.rankOrGrade.isNotEmpty)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                      decoration: BoxDecoration(
                        color: gold.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: gold, width: 1),
                      ),
                      child: Text(
                        cert.rankOrGrade,
                        style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: navyBlue),
                      ),
                    ),
                  ),

                // التوقيعات
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('أستاذ المادة:', style: GoogleFonts.alexandria(fontSize: 10, color: mutedText)),
                        Text('أ. ${cert.teacherName}', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: navyBlue)),
                        Container(width: 75, height: 1, color: gold),
                      ],
                    ),
                    _buildSealWidget(cert.sealType, navyBlue, gold),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('بتاريخ:', style: GoogleFonts.alexandria(fontSize: 10, color: mutedText)),
                        Text(cert.dateStr, style: GoogleFonts.changa(fontSize: 11, fontWeight: FontWeight.bold, color: navyBlue)),
                        Container(width: 75, height: 1, color: gold),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (cert.showQrCode)
            Positioned(
              bottom: 18,
              right: 18,
              child: _buildQrWidget(cert, navyBlue, 40),
            ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  // 🌊 7. NAVY WAVE DESIGN — أمواج ذهبية وكحلية مع ميدالية
  // تحاكي: إطار أمواج نيفي بلو وذهبي في الزوايا مع ميدالية زرقاء
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildNavyWaveDesign(BuildContext context, bool isPortrait) {
    const creamBg  = Color(0xFFFBF8EE);
    const navy     = Color(0xFF1B2B6B);
    const gold     = Color(0xFFC8960C);
    const goldLight= Color(0xFFE8C040);
    const darkText = Color(0xFF0F172A);

    return Container(
      decoration: BoxDecoration(
        color: creamBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: gold, width: 1),
      ),
      child: Stack(
        children: [
          // ── موجات نيفي/ذهبية في الزوايا ───────────────────────────────────
          Positioned(
            top: 0, right: 0,
            child: CustomPaint(
              painter: _WaveCornerPainter(navyColor: navy, goldColor: gold, corner: 'topRight'),
              size: Size(isPortrait ? 160 : 220, isPortrait ? 140 : 170),
            ),
          ),
          Positioned(
            bottom: 0, left: 0,
            child: CustomPaint(
              painter: _WaveCornerPainter(navyColor: navy, goldColor: gold, corner: 'bottomLeft'),
              size: Size(isPortrait ? 160 : 220, isPortrait ? 140 : 170),
            ),
          ),

          // ── إطار ذهبي ─────────────────────────────────────────────────────
          Positioned(
            top: 12, left: 12, right: 12, bottom: 12,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: gold.withValues(alpha: 0.7), width: 1),
              ),
            ),
          ),

          // ── الميدالية (ribbon medal) في الزاوية العلوية ────────────────────
          Positioned(
            top: isPortrait ? 16 : 20,
            right: isPortrait ? 16 : 20,
            child: Column(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: navy,
                    border: Border.all(color: gold, width: 2.5),
                    boxShadow: [BoxShadow(color: gold.withValues(alpha: 0.35), blurRadius: 8)],
                  ),
                  child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 22),
                ),
                const SizedBox(height: 2),
                Container(
                  width: 18,
                  height: 20,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [gold, goldLight],
                    ),
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(4),
                      bottomRight: Radius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── المحتوى ────────────────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(
              isPortrait ? 30 : 46,
              isPortrait ? 32 : 26,
              isPortrait ? 30 : 46,
              isPortrait ? 26 : 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // الرأس: اسم المؤسسة
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        cert.institutionName.isNotEmpty ? cert.institutionName : 'جمهورية مصر العربية',
                        style: GoogleFonts.alexandria(fontSize: 11, fontWeight: FontWeight.bold, color: navy),
                      ),
                    ),
                    Text(
                      'رقم: ${cert.serialNumber}',
                      style: GoogleFonts.changa(fontSize: 9.5, color: navy.withValues(alpha: 0.6)),
                    ),
                  ],
                ),

                // العنوان
                Center(
                  child: Text(
                    cert.certificateTitle,
                    style: GoogleFonts.alexandria(
                      fontSize: isPortrait ? 25 : 27,
                      fontWeight: FontWeight.w900,
                      color: gold,
                      letterSpacing: 0.6,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),

                // الآية
                if (cert.quranVerse.isNotEmpty)
                  Center(
                    child: Text(
                      cert.quranVerse,
                      style: GoogleFonts.alexandria(fontSize: 11.5, fontWeight: FontWeight.bold, color: navy),
                      textAlign: TextAlign.center,
                    ),
                  ),

                // نص المنح
                Text(
                  'تُمنح هذه الشهادة للطالب المجتهد:',
                  style: GoogleFonts.alexandria(fontSize: 12, color: darkText.withValues(alpha: 0.7)),
                  textAlign: TextAlign.center,
                ),

                // الاسم
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: navy, width: 1.8),
                      boxShadow: [BoxShadow(color: navy.withValues(alpha: 0.1), blurRadius: 10)],
                    ),
                    child: Text(
                      cert.studentName,
                      style: GoogleFonts.alexandria(
                        fontSize: isPortrait ? 26 : 28,
                        fontWeight: FontWeight.w900,
                        color: navy,
                      ),
                    ),
                  ),
                ),

                // السبب
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    cert.reason,
                    style: GoogleFonts.alexandria(fontSize: 11.5, height: 1.4, color: darkText),
                    textAlign: TextAlign.center,
                  ),
                ),

                // التقدير
                if (cert.rankOrGrade.isNotEmpty)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      decoration: BoxDecoration(
                        color: navy.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: navy.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        cert.rankOrGrade,
                        style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: navy),
                      ),
                    ),
                  ),

                // التوقيعات
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('أستاذ المادة:', style: GoogleFonts.alexandria(fontSize: 10, color: navy.withValues(alpha: 0.6))),
                        Text('أ. ${cert.teacherName}', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: navy)),
                        Container(width: 80, height: 1, color: gold),
                      ],
                    ),
                    if (cert.showQrCode) _buildQrWidget(cert, navy, 40),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('بتاريخ:', style: GoogleFonts.alexandria(fontSize: 10, color: navy.withValues(alpha: 0.6))),
                        Text(cert.dateStr, style: GoogleFonts.changa(fontSize: 11, fontWeight: FontWeight.bold, color: navy)),
                        Container(width: 80, height: 1, color: gold),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  // 🌿 8. FLORAL TEAL DESIGN — إطار ورود ذهبية مع شريط أخضر مزجج
  // تحاكي: إطار نباتي/ورود بيج-ذهبي مع شريط مربع أخضر/تيل على الحافة
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildFloralTealDesign(BuildContext context, bool isPortrait) {
    const whiteBg  = Color(0xFFFFFFFF);
    const teal     = Color(0xFF2D7D72);
    const tealDark = Color(0xFF1A5C52);
    const gold     = Color(0xFFB8934A);
    const goldLight= Color(0xFFD4AF37);
    const darkText = Color(0xFF1E293B);

    return Container(
      decoration: BoxDecoration(
        color: whiteBg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: gold, width: 1),
      ),
      child: Stack(
        children: [
          // ── إطار الورود الذهبي المزخرف ────────────────────────────────────
          Positioned.fill(
            child: CustomPaint(painter: _FloralBorderPainter(goldColor: gold, goldLight: goldLight)),
          ),

          // ── الشريط الأخضر العلوي (مربع بشكل bookmark) ─────────────────────
          Positioned(
            top: 0,
            left: isPortrait ? 50 : 80,
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 50,
                  decoration: BoxDecoration(
                    color: teal,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(8),
                      bottomRight: Radius.circular(8),
                    ),
                    boxShadow: [BoxShadow(color: tealDark.withValues(alpha: 0.3), blurRadius: 6)],
                  ),
                ),
                // Gap then second ribbon segment
                const SizedBox(height: 4),
                Container(
                  width: 32,
                  height: 30,
                  decoration: BoxDecoration(
                    color: tealDark,
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(6),
                      bottomRight: Radius.circular(6),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── المحتوى ────────────────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(
              isPortrait ? 36 : 54,
              isPortrait ? 38 : 28,
              isPortrait ? 36 : 54,
              isPortrait ? 28 : 22,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // العنوان
                Center(
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      Text(
                        cert.certificateTitle,
                        style: GoogleFonts.alexandria(
                          fontSize: isPortrait ? 24 : 26,
                          fontWeight: FontWeight.w900,
                          color: tealDark,
                          letterSpacing: 0.6,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(width: 60, height: 1.5, color: gold),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(Icons.local_florist_rounded, color: gold, size: 14),
                          ),
                          Container(width: 60, height: 1.5, color: gold),
                        ],
                      ),
                    ],
                  ),
                ),

                // الآية
                if (cert.quranVerse.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: teal.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      cert.quranVerse,
                      style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: tealDark),
                      textAlign: TextAlign.center,
                    ),
                  ),

                // نص المنح
                Text(
                  'يتشرف بمنح هذه الشهادة للطالب / الطالبة:',
                  style: GoogleFonts.alexandria(fontSize: 12, color: darkText.withValues(alpha: 0.65)),
                  textAlign: TextAlign.center,
                ),

                // الاسم
                Center(
                  child: Text(
                    cert.studentName,
                    style: GoogleFonts.alexandria(
                      fontSize: isPortrait ? 28 : 30,
                      fontWeight: FontWeight.w900,
                      color: tealDark,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),

                // السبب
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Text(
                    cert.reason,
                    style: GoogleFonts.alexandria(fontSize: 11.5, height: 1.45, color: darkText),
                    textAlign: TextAlign.center,
                  ),
                ),

                // التقدير
                if (cert.rankOrGrade.isNotEmpty)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      decoration: BoxDecoration(
                        color: teal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: teal.withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        cert.rankOrGrade,
                        style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: tealDark),
                      ),
                    ),
                  ),

                // التوقيعات
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('أستاذ المادة:', style: GoogleFonts.alexandria(fontSize: 10, color: teal.withValues(alpha: 0.7))),
                        Text('أ. ${cert.teacherName}', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: tealDark)),
                        Container(width: 76, height: 1, color: gold),
                      ],
                    ),
                    _buildSealWidget(cert.sealType, tealDark, gold),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('بتاريخ:', style: GoogleFonts.alexandria(fontSize: 10, color: teal.withValues(alpha: 0.7))),
                        Text(cert.dateStr, style: GoogleFonts.changa(fontSize: 11, fontWeight: FontWeight.bold, color: tealDark)),
                        Container(width: 76, height: 1, color: gold),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (cert.showQrCode)
            Positioned(
              bottom: 18,
              left: 18,
              child: _buildQrWidget(cert, tealDark, 38),
            ),
        ],
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════════
  // 🔵 9. OFFICIAL BLUE GUILLOCHE DESIGN — إطار guilloche فضي/أزرق رأسي
  // تحاكي: شهادة رسمية A4 رأسي بإطار guilloche أزرق مع نقش رمزي مركزي
  // ═════════════════════════════════════════════════════════════════════════════
  Widget _buildOfficialBlueDesign(BuildContext context, bool isPortrait) {
    const paperWhite = Color(0xFFF5F6F9);
    const blueFrame  = Color(0xFF3A5080);
    const blueDark   = Color(0xFF1E3460);
    const blueLight  = Color(0xFF7B9CC8);
    const darkText   = Color(0xFF0F172A);

    return Container(
      decoration: BoxDecoration(
        color: paperWhite,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Stack(
        children: [
          // ── إطار Guilloche أزرق ──────────────────────────────────────────
          Positioned.fill(
            child: CustomPaint(
              painter: _GuillocheFramePainter(color: blueFrame, lightColor: blueLight),
            ),
          ),

          // ── النقش الدائري المركزي (watermark rosette) ─────────────────────
          if (cert.showWatermark)
            Positioned.fill(
              child: Center(
                child: Opacity(
                  opacity: 0.06,
                  child: CustomPaint(
                    painter: _RosetteWatermarkPainter(color: blueFrame),
                    size: const Size(200, 200),
                  ),
                ),
              ),
            ),

          // ── المحتوى ────────────────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isPortrait ? 44 : 60,
              vertical:   isPortrait ? 52 : 36,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // الترويسة الرسمية
                Column(
                  children: [
                    Text(
                      cert.institutionName.isNotEmpty ? cert.institutionName : 'جمهورية مصر العربية',
                      style: GoogleFonts.alexandria(fontSize: 13, fontWeight: FontWeight.bold, color: blueDark),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 2,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.transparent, blueFrame, blueFrame, Colors.transparent],
                        ),
                      ),
                    ),
                  ],
                ),

                // الآية
                if (cert.quranVerse.isNotEmpty)
                  Center(
                    child: Text(
                      cert.quranVerse,
                      style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: blueFrame),
                      textAlign: TextAlign.center,
                    ),
                  ),

                // العنوان
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
                    decoration: BoxDecoration(
                      color: blueFrame.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: blueFrame.withValues(alpha: 0.4), width: 1.2),
                    ),
                    child: Text(
                      cert.certificateTitle,
                      style: GoogleFonts.alexandria(
                        fontSize: isPortrait ? 24 : 22,
                        fontWeight: FontWeight.w900,
                        color: blueDark,
                        letterSpacing: 0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),

                // نص المنح
                Text(
                  'تُسلَّم هذه الشهادة الرسمية المعتمدة إلى الطالب:',
                  style: GoogleFonts.alexandria(fontSize: 12, color: darkText.withValues(alpha: 0.6)),
                  textAlign: TextAlign.center,
                ),

                // الاسم
                Center(
                  child: Column(
                    children: [
                      Text(
                        cert.studentName,
                        style: GoogleFonts.alexandria(
                          fontSize: isPortrait ? 28 : 26,
                          fontWeight: FontWeight.w900,
                          color: blueDark,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 180,
                        height: 2,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.transparent, blueFrame, blueFrame, Colors.transparent],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // السبب
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    cert.reason,
                    style: GoogleFonts.alexandria(fontSize: 12, height: 1.45, color: darkText),
                    textAlign: TextAlign.center,
                  ),
                ),

                // التقدير
                if (cert.rankOrGrade.isNotEmpty)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: blueFrame.withValues(alpha: 0.5)),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        cert.rankOrGrade,
                        style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: blueFrame),
                      ),
                    ),
                  ),

                // التوقيعات
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('أستاذ المادة:', style: GoogleFonts.alexandria(fontSize: 10, color: blueFrame)),
                        Text('أ. ${cert.teacherName}', style: GoogleFonts.alexandria(fontSize: 12, fontWeight: FontWeight.bold, color: blueDark)),
                        Container(width: 80, height: 1, color: blueFrame),
                      ],
                    ),
                    Column(
                      children: [
                        _buildSealWidget(cert.sealType, blueDark, blueFrame),
                        if (cert.showQrCode) ...[
                          const SizedBox(height: 6),
                          _buildQrWidget(cert, blueDark, 36),
                        ],
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('بتاريخ:', style: GoogleFonts.alexandria(fontSize: 10, color: blueFrame)),
                        Text(cert.dateStr, style: GoogleFonts.changa(fontSize: 11, fontWeight: FontWeight.bold, color: blueDark)),
                        Container(width: 80, height: 1, color: blueFrame),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── مساعدات الرسم ──────────────────────────────────────────────────────────
  Widget _cornerOrnament(Color color, double size) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CornerOrnamentPainter(color: color)),
    );
  }

  Widget _goldDivider(Color mid, Color light) {
    return Container(
      height: 2,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.transparent, mid, light, mid, Colors.transparent],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // HELPER WIDGETS (SEALS & QR)
  // ---------------------------------------------------------------------------
  Widget _buildSealWidget(CertificateSealType type, Color primary, Color secondary) {
    IconData icon;
    String label;

    switch (type) {
      case CertificateSealType.eagleStamp:
        icon = Icons.account_balance_rounded;
        label = 'الختم الرسمي';
        break;
      case CertificateSealType.academicShield:
        icon = Icons.verified_user_rounded;
        label = 'درع الأكاديمية';
        break;
      case CertificateSealType.starRibbon:
        icon = Icons.military_tech_rounded;
        label = 'نجم الشرف';
        break;
      case CertificateSealType.goldenMedal:
        icon = Icons.workspace_premium_rounded;
        label = 'وسام التميز';
        break;
    }

    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: secondary.withValues(alpha: 0.14),
        border: Border.all(color: secondary, width: 2),
        boxShadow: [
          BoxShadow(
            color: secondary.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: secondary, size: 24),
          const SizedBox(height: 1),
          Text(
            label,
            style: GoogleFonts.alexandria(fontSize: 7.5, fontWeight: FontWeight.bold, color: secondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildQrWidget(CertificateData cert, Color primary, double size) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          QrImageView(
            data: cert.qrVerificationData,
            version: QrVersions.auto,
            size: size,
            eyeStyle: QrEyeStyle(
              eyeShape: QrEyeShape.square,
              color: primary,
            ),
            dataModuleStyle: QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'تحقق رسمي',
            style: GoogleFonts.alexandria(fontSize: 6.5, fontWeight: FontWeight.bold, color: primary),
          ),
        ],
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// 🎨 CUSTOM PAINTERS للتصاميم الجديدة
// ═════════════════════════════════════════════════════════════════════════════

/// رسام الإطار الذهبي الكلاسيكي المزدوج (للتصميم classicGold)
class _ClassicGoldBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const goldDark  = Color(0xFF7B5A1E);
    const goldMid   = Color(0xFFC49A2A);
    const goldLight = Color(0xFFE8C96E);

    // إطار خارجي سميك
    final outerPaint = Paint()
      ..color = goldDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    final outerRect = Rect.fromLTRB(4, 4, size.width - 4, size.height - 4);
    canvas.drawRect(outerRect, outerPaint);

    // إطار وسط ذهبي
    final midPaint = Paint()
      ..color = goldMid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final midRect = Rect.fromLTRB(10, 10, size.width - 10, size.height - 10);
    canvas.drawRect(midRect, midPaint);

    // إطار داخلي خفيف
    final innerPaint = Paint()
      ..color = goldLight
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final innerRect = Rect.fromLTRB(14, 14, size.width - 14, size.height - 14);
    canvas.drawRect(innerRect, innerPaint);

    // خطوط زخرفية في المنتصف على الأضلاع
    final accentPaint = Paint()
      ..color = goldMid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    // الضلع العلوي — زخرفة مركزية
    final topMidX = size.width / 2;
    canvas.drawLine(Offset(topMidX - 30, 7), Offset(topMidX + 30, 7), accentPaint);
    // الضلع السفلي
    canvas.drawLine(Offset(topMidX - 30, size.height - 7), Offset(topMidX + 30, size.height - 7), accentPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// رسام زاوية الزخرفة الكلاسيكية (للتصميم classicGold)
class _CornerOrnamentPainter extends CustomPainter {
  final Color color;
  const _CornerOrnamentPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    // مربع صغير + خطوط قطرية
    canvas.drawRect(Rect.fromLTRB(2, 2, size.width - 2, size.height - 2), paint);

    final paintFill = Paint()
      ..color = color.withValues(alpha: 0.3)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), size.width * 0.25, paintFill);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// رسام نقش الـ crosshatch الخلفي (للتصميم whiteGold)
class _CrosshatchPatternPainter extends CustomPainter {
  final Color color;
  const _CrosshatchPatternPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;

    const spacing = 18.0;
    // خطوط قطرية يمين
    for (double i = -size.height; i < size.width + size.height; i += spacing) {
      canvas.drawLine(Offset(i, 0), Offset(i + size.height, size.height), paint);
    }
    // خطوط قطرية يسار
    for (double i = -size.height; i < size.width + size.height; i += spacing) {
      canvas.drawLine(Offset(i + size.height, 0), Offset(i, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// رسام شريط الزاوية الكحلي/الذهبي (للتصميم whiteGold)
class _RibbonCornerPainter extends CustomPainter {
  final Color primary;
  final Color accent;
  final String corner; // 'topLeft' | 'bottomRight'

  const _RibbonCornerPainter({
    required this.primary,
    required this.accent,
    required this.corner,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final primaryPaint = Paint()..color = primary;
    final accentPaint  = Paint()..color = accent;

    if (corner == 'topLeft') {
      // شريط أول — كحلي
      final path1 = Path()
        ..moveTo(0, 0)
        ..lineTo(w * 0.55, 0)
        ..lineTo(0, h * 0.6)
        ..close();
      canvas.drawPath(path1, primaryPaint);

      // شريط ذهبي فوقه
      final path2 = Path()
        ..moveTo(0, 0)
        ..lineTo(w * 0.35, 0)
        ..lineTo(0, h * 0.38)
        ..close();
      canvas.drawPath(path2, accentPaint);
    } else {
      // bottomRight
      final path1 = Path()
        ..moveTo(w, h)
        ..lineTo(w * 0.45, h)
        ..lineTo(w, h * 0.4)
        ..close();
      canvas.drawPath(path1, primaryPaint);

      final path2 = Path()
        ..moveTo(w, h)
        ..lineTo(w * 0.65, h)
        ..lineTo(w, h * 0.62)
        ..close();
      canvas.drawPath(path2, accentPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// رسام موجات الزاوية (للتصميم navyWave)
class _WaveCornerPainter extends CustomPainter {
  final Color navyColor;
  final Color goldColor;
  final String corner; // 'topRight' | 'bottomLeft'

  const _WaveCornerPainter({
    required this.navyColor,
    required this.goldColor,
    required this.corner,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final navyPaint = Paint()..color = navyColor;
    final goldPaint = Paint()..color = goldColor;
    final navyPaint2 = Paint()..color = navyColor.withValues(alpha: 0.6);

    if (corner == 'topRight') {
      // موجة كحلية كبيرة
      final path1 = Path()
        ..moveTo(w, 0)
        ..quadraticBezierTo(w * 0.6, h * 0.4, w * 0.2, 0)
        ..close();
      canvas.drawPath(path1, navyPaint);

      // موجة ذهبية رفيعة
      final path2 = Path()
        ..moveTo(w, 0)
        ..quadraticBezierTo(w * 0.75, h * 0.25, w * 0.45, 0)
        ..lineTo(w * 0.55, 0)
        ..quadraticBezierTo(w * 0.8, h * 0.18, w, h * 0.05)
        ..close();
      canvas.drawPath(path2, goldPaint);

      // موجة كحلية ثانية خفيفة
      final path3 = Path()
        ..moveTo(w, h * 0.15)
        ..quadraticBezierTo(w * 0.85, h * 0.5, w * 0.55, h * 0.2)
        ..lineTo(w * 0.65, h * 0.1)
        ..quadraticBezierTo(w * 0.9, h * 0.35, w, h * 0.3)
        ..close();
      canvas.drawPath(path3, navyPaint2);
    } else {
      // bottomLeft
      final path1 = Path()
        ..moveTo(0, h)
        ..quadraticBezierTo(w * 0.4, h * 0.6, w * 0.8, h)
        ..close();
      canvas.drawPath(path1, navyPaint);

      final path2 = Path()
        ..moveTo(0, h)
        ..quadraticBezierTo(w * 0.25, h * 0.75, w * 0.55, h)
        ..lineTo(w * 0.45, h)
        ..quadraticBezierTo(w * 0.2, h * 0.82, 0, h * 0.95)
        ..close();
      canvas.drawPath(path2, goldPaint);

      final path3 = Path()
        ..moveTo(0, h * 0.85)
        ..quadraticBezierTo(w * 0.15, h * 0.5, w * 0.45, h * 0.8)
        ..lineTo(w * 0.35, h * 0.9)
        ..quadraticBezierTo(w * 0.1, h * 0.65, 0, h * 0.7)
        ..close();
      canvas.drawPath(path3, navyPaint2);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// رسام إطار الورود الذهبي (للتصميم floralTeal)
class _FloralBorderPainter extends CustomPainter {
  final Color goldColor;
  final Color goldLight;

  const _FloralBorderPainter({required this.goldColor, required this.goldLight});

  @override
  void paint(Canvas canvas, Size size) {
    final paintOuter = Paint()
      ..color = goldColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;

    final paintInner = Paint()
      ..color = goldLight.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;

    final outerRect = Rect.fromLTRB(0, 0, size.width, size.height);
    canvas.drawRect(outerRect, paintOuter);

    final innerRect = Rect.fromLTRB(14, 14, size.width - 14, size.height - 14);
    canvas.drawRect(innerRect, paintInner);

    // نقاط الزهور على الإطار
    final dotPaint = Paint()
      ..color = goldColor
      ..style = PaintingStyle.fill;

    const spacing = 28.0;
    // الأضلاع الأفقية
    for (double x = spacing; x < size.width - spacing; x += spacing) {
      canvas.drawCircle(Offset(x, 6), 2.5, dotPaint);
      canvas.drawCircle(Offset(x, size.height - 6), 2.5, dotPaint);
    }
    // الأضلاع الرأسية
    for (double y = spacing; y < size.height - spacing; y += spacing) {
      canvas.drawCircle(Offset(6, y), 2.5, dotPaint);
      canvas.drawCircle(Offset(size.width - 6, y), 2.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// رسام إطار الـ Guilloche الأزرق (للتصميم officialBlue)
class _GuillocheFramePainter extends CustomPainter {
  final Color color;
  final Color lightColor;

  const _GuillocheFramePainter({required this.color, required this.lightColor});

  @override
  void paint(Canvas canvas, Size size) {
    final thickPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14;

    final thinPaint = Paint()
      ..color = lightColor.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final innerThin = Paint()
      ..color = color.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // الإطار الخارجي السميك
    canvas.drawRect(Rect.fromLTRB(0, 0, size.width, size.height), thickPaint);
    // خط رفيع فاتح
    canvas.drawRect(Rect.fromLTRB(16, 16, size.width - 16, size.height - 16), thinPaint);
    // خط داخلي
    canvas.drawRect(Rect.fromLTRB(20, 20, size.width - 20, size.height - 20), innerThin);

    // دوائر متكررة على الإطار (نقش guilloche)
    final circlePaint = Paint()
      ..color = lightColor.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    const spacing = 22.0;
    // الضلع العلوي
    for (double x = spacing; x < size.width - spacing; x += spacing) {
      canvas.drawCircle(Offset(x, 7), 4, circlePaint);
    }
    // الضلع السفلي
    for (double x = spacing; x < size.width - spacing; x += spacing) {
      canvas.drawCircle(Offset(x, size.height - 7), 4, circlePaint);
    }
    // الضلع الأيمن
    for (double y = spacing; y < size.height - spacing; y += spacing) {
      canvas.drawCircle(Offset(7, y), 4, circlePaint);
    }
    // الضلع الأيسر
    for (double y = spacing; y < size.height - spacing; y += spacing) {
      canvas.drawCircle(Offset(size.width - 7, y), 4, circlePaint);
    }

    // زوايا مربعة مزخرفة
    final cornerPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    const cs = 14.0;
    canvas.drawRect(Rect.fromLTRB(0, 0, cs, cs), cornerPaint);
    canvas.drawRect(Rect.fromLTRB(size.width - cs, 0, size.width, cs), cornerPaint);
    canvas.drawRect(Rect.fromLTRB(0, size.height - cs, cs, size.height), cornerPaint);
    canvas.drawRect(Rect.fromLTRB(size.width - cs, size.height - cs, size.width, size.height), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// رسام العلامة المائية (rosette) للتصميم officialBlue
class _RosetteWatermarkPainter extends CustomPainter {
  final Color color;
  const _RosetteWatermarkPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final center = Offset(size.width / 2, size.height / 2);
    // دوائر متحدة المركز
    for (double r = 20; r <= size.width / 2; r += 14) {
      canvas.drawCircle(center, r, paint);
    }
    // خطوط شعاعية
    for (int i = 0; i < 16; i++) {
      final angle = (i * 3.14159 * 2) / 16;
      final dx = (size.width / 2) * 0.9;
      canvas.drawLine(
        center,
        Offset(center.dx + dx * (angle > 0 ? 1 : -1) * 0, center.dy),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
