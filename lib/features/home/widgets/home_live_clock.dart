import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/utils/arabic_numbers.dart';
import '../../../core/utils/date_helper.dart';

/// ويدجت الساعة الحية والتاريخ في الترويسة الرئيسية
/// يعرض التاريخ كاملاً بالأرقام العربية الشرقية (صفر أرقام غربية)
class HomeLiveClockWidget extends StatefulWidget {
  const HomeLiveClockWidget({super.key});

  @override
  State<HomeLiveClockWidget> createState() => _HomeLiveClockWidgetState();
}

class _HomeLiveClockWidgetState extends State<HomeLiveClockWidget> {
  Timer? _timer;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _now = DateTime.now();
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Zero Western digits: full Eastern Arabic numerals (٢٣ نوفمبر ٢٠٢٦)
    final fullDate = ArabicNumbers.convert(AppDateUtils.formatArabicDate(_now));

    return Text(
      fullDate,
      style: GoogleFonts.alexandria(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: const Color(0xFFF3EBD6).withValues(alpha: 0.95),
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
