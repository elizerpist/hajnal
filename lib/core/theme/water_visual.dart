import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'hajnal_theme.dart';

abstract final class WaterVisual {
  static BorderRadius border(double side) =>
      BorderRadius.circular(math.min(20, side / 10));
  static const background = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xffc7e6d9), Color(0xff9ed5cf)],
    ),
  );
  static ButtonStyle tileButton(HajnalStyle style, bool selected) =>
      OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        backgroundColor: style.color(selected ? 'selected' : 'surface'),
        side: BorderSide(
          color: style.color(selected ? 'accent' : 'border'),
          width: selected ? 2 : 1,
        ),
      );
}

class WaterWaves extends CustomPainter {
  const WaterWaves();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x55ffffff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final p in const [
      Offset(.1, .12),
      Offset(.3, .25),
      Offset(.7, .19),
      Offset(.15, .43),
      Offset(.48, .52),
      Offset(.8, .68),
      Offset(.28, .77),
      Offset(.65, .9),
    ]) {
      final x = p.dx * size.width, y = p.dy * size.height;
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + 8, y - 2, x + 16, y)
          ..quadraticBezierTo(x + 22, y + 2, x + 28, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(WaterWaves oldDelegate) => false;
}
