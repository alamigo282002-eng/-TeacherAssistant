import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// خلفية باترن الهوية الرسمية (قبعة تخرج / كتاب مفتوح / دائرة / نقطة / قلم)
/// تُستخدم في شاشة البداية والأونبوردينج بنفس ألوان التطبيق.
class BrandPatternBackground extends StatelessWidget {
  final bool isDark;
  final int offset;
  final Widget child;

  const BrandPatternBackground({
    super.key,
    this.isDark = false,
    this.offset = 0,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isDark ? AppColors.darkBg : AppColors.lightBg;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: double.infinity,
      height: double.infinity,
      color: bgColor,
      child: CustomPaint(
        painter: BrandPatternPainter(
          offset: offset,
          isDark: isDark,
        ),
        child: child,
      ),
    );
  }
}

class BrandPatternPainter extends CustomPainter {
  final int offset;
  final bool isDark;

  const BrandPatternPainter({
    this.offset = 0,
    this.isDark = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Color patternColor = isDark
        ? const Color(0xFF2F6B4D)
        : const Color(0xFF1A422F);

    final double strokeAlpha = isDark ? 0.20 : 0.10;
    final double fillAlpha = isDark ? 0.07 : 0.04;

    final strokePaint = Paint()
      ..color = patternColor.withValues(alpha: strokeAlpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = patternColor.withValues(alpha: fillAlpha)
      ..style = PaintingStyle.fill;

    const double stepX = 85.0;
    const double stepY = 90.0;

    final int cols = (size.width / stepX).ceil() + 1;
    final int rows = (size.height / stepY).ceil() + 1;

    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final double x = c * stepX + ((r % 2 == 1) ? stepX / 2 : 0);
        final double y = r * stepY + 15;

        canvas.save();
        canvas.translate(x, y);

        final int itemIndex = (r * 3 + c * 2 + offset) % 6;
        _drawBrandMotif(canvas, strokePaint, fillPaint, itemIndex);

        canvas.restore();
      }
    }
  }

  /// دورة باترن الهوية: كتاب – قبعة – دائرة – نقطة – قلم – كتاب
  void _drawBrandMotif(Canvas canvas, Paint stroke, Paint fill, int i) {
    switch (i) {
      case 0: // Open Book
      case 5:
        _drawOpenBook(canvas, stroke, fill);
        break;
      case 1: // Graduation Cap
        _drawCap(canvas, stroke, fill);
        break;
      case 2: // Circle
        canvas.drawCircle(Offset.zero, 8, stroke);
        break;
      case 3: // Dot
        canvas.drawCircle(Offset.zero, 2.2, stroke);
        break;
      case 4: // Pencil
        _drawPencil(canvas, stroke);
        break;
    }
  }

  void _drawCap(Canvas canvas, Paint stroke, Paint fill) {
    final path = Path()
      ..moveTo(0, -6)
      ..lineTo(14, 0)
      ..lineTo(0, 6)
      ..lineTo(-14, 0)
      ..close();
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
    canvas.drawLine(const Offset(10, 0), const Offset(12, 10), stroke);
    canvas.drawCircle(const Offset(12, 11), 1.6, fill);
    canvas.drawCircle(const Offset(12, 11), 1.6, stroke);
  }

  void _drawOpenBook(Canvas canvas, Paint stroke, Paint fill) {
    final path = Path()
      ..moveTo(0, -2)
      ..cubicTo(4, -6, 9, -5, 11, -4)
      ..lineTo(11, 6)
      ..cubicTo(9, 5, 4, 4, 0, 7)
      ..cubicTo(-4, 4, -9, 5, -11, 6)
      ..lineTo(-11, -4)
      ..cubicTo(-9, -5, -4, -6, 0, -2)
      ..close();
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
    canvas.drawLine(const Offset(0, -2), const Offset(0, 7), stroke);
  }

  void _drawPencil(Canvas canvas, Paint stroke) {
    final path = Path()
      ..moveTo(6, -8)
      ..lineTo(8, -6)
      ..lineTo(-3, 5)
      ..lineTo(-7, 7)
      ..lineTo(-5, 3)
      ..close();
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant BrandPatternPainter oldDelegate) {
    return oldDelegate.offset != offset || oldDelegate.isDark != isDark;
  }
}
