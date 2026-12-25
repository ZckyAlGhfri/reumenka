import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';

/// Gambar Vektor Monogram S-2 Khas Hearts2Hearts (Simetris S & 2 Membentuk Hati)
class H2HEmblemPainter extends CustomPainter {
  final Color strokeColor;
  final Color? fillColor;
  final double strokeWidth;
  final bool hasGlow;

  H2HEmblemPainter({
    required this.strokeColor,
    this.fillColor,
    this.strokeWidth = 2.5,
    this.hasGlow = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // JALUR MONOGRAM S-2 HEARTS2HEARTS
    final path = Path();

    // 1. SISI KIRI (HURUF 'S' YANG MEMBENTUK KELOPAK HATI KIRI)
    path.moveTo(w * 0.5, h * 0.28); // Celah tengah atas hati
    // Lengkungan atas kiri
    path.cubicTo(w * 0.42, h * 0.08, w * 0.16, h * 0.08, w * 0.10, h * 0.28);
    // Badan huruf S
    path.cubicTo(w * 0.06, h * 0.45, w * 0.35, h * 0.52, w * 0.38, h * 0.68);
    // Lengkungan bawah huruf S (Ikal bawah kiri)
    path.cubicTo(w * 0.40, h * 0.85, w * 0.15, h * 0.88, w * 0.12, h * 0.76);
    path.cubicTo(w * 0.10, h * 0.68, w * 0.22, h * 0.64, w * 0.26, h * 0.72);

    // 2. SISI KANAN (ANGKA '2' CERMINAN SIMETRIS YANG MEMBENTUK KELOPAK KANAN)
    final rightPath = Path();
    rightPath.moveTo(w * 0.5, h * 0.28);
    // Lengkungan atas kanan
    rightPath.cubicTo(w * 0.58, h * 0.08, w * 0.84, h * 0.08, w * 0.90, h * 0.28);
    // Badan angka 2
    rightPath.cubicTo(w * 0.94, h * 0.45, w * 0.65, h * 0.52, w * 0.62, h * 0.68);
    // Lengkungan bawah angka 2 (Ikal bawah kanan)
    rightPath.cubicTo(w * 0.60, h * 0.85, w * 0.85, h * 0.88, w * 0.88, h * 0.76);
    rightPath.cubicTo(w * 0.90, h * 0.68, w * 0.78, h * 0.64, w * 0.74, h * 0.72);

    // Efek Pendaran Neon
    if (hasGlow) {
      final glowPaint = Paint()
        ..color = AppTheme.primaryBlue.withAlpha(120)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth + 4.0
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawPath(path, glowPaint);
      canvas.drawPath(rightPath, glowPaint);
    }

    final strokePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = strokeWidth;

    canvas.drawPath(path, strokePaint);
    canvas.drawPath(rightPath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}