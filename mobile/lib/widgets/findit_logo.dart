import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Konsep 1: Modern Monogram "F" + Search Lens
/// Menggabungkan huruf 'F' (FindIt) dengan lensa pencarian geometris modern.
/// Menggunakan Canvas SaveLayer dengan true alpha cutout untuk transparansi sempurna.
class FindItLogo extends StatelessWidget {
  final double size;
  final Color? color;
  final bool isLight;

  const FindItLogo({
    super.key,
    this.size = 80,
    this.color,
    this.isLight = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _FindItMonogramPainter(
          primaryColor: color ?? (isLight ? Colors.white : AppColors.primary),
        ),
      ),
    );
  }
}

class _FindItMonogramPainter extends CustomPainter {
  final Color primaryColor;

  _FindItMonogramPainter({required this.primaryColor});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Gunakan saveLayer agar cutout aperture benar-benar transparan (tembus background)
    canvas.saveLayer(Rect.fromLTWH(0, 0, w, h), Paint());

    final paintMain = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final paintHandle = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.085
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final stemWidth = w * 0.15;
    final cornerRadius = Radius.circular(stemWidth / 2);

    // 1. Batang Vertikal Huruf "F" (Vertical Spine)
    final spineRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.16, h * 0.14, stemWidth, h * 0.72),
      topLeft: cornerRadius,
      topRight: cornerRadius,
      bottomLeft: cornerRadius,
      bottomRight: cornerRadius,
    );
    canvas.drawRRect(spineRect, paintMain);

    // 2. Palang Atas Huruf "F" (Top Horizontal Arm)
    final topBarRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.16, h * 0.14, w * 0.64, stemWidth),
      topLeft: cornerRadius,
      topRight: cornerRadius,
      bottomLeft: cornerRadius,
      bottomRight: cornerRadius,
    );
    canvas.drawRRect(topBarRect, paintMain);

    // 3. Palang Tengah & Lensa Pencarian
    final lensCenter = Offset(w * 0.60, h * 0.50);
    final lensOuterRadius = w * 0.24;
    final lensInnerRadius = w * 0.13;

    // Penghubung dari batang vertikal ke lensa
    final connectorRect = Rect.fromLTWH(
      w * 0.16,
      h * 0.44,
      w * 0.38,
      stemWidth,
    );
    canvas.drawRect(connectorRect, paintMain);

    // Lingkaran Lensa Luar
    canvas.drawCircle(lensCenter, lensOuterRadius, paintMain);

    // 4. Gagang Lensa Pencarian (Diagonal Search Handle ke arah kanan bawah)
    final handleStart = Offset(
      lensCenter.dx + lensOuterRadius * 0.68,
      lensCenter.dy + lensOuterRadius * 0.68,
    );
    final handleEnd = Offset(w * 0.90, h * 0.86);
    canvas.drawLine(handleStart, handleEnd, paintHandle);

    // 5. True Alpha Cutout pada lubang lensa (tembus latar belakang apa pun)
    final paintHole = Paint()
      ..blendMode = BlendMode.clear
      ..isAntiAlias = true;
    canvas.drawCircle(lensCenter, lensInnerRadius, paintHole);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
