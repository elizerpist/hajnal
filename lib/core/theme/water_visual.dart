import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'hajnal_theme.dart';
import 'domain/style_roles.dart';

const _previewRadius = 9.0;

abstract final class WaterVisual {
  static const shoreSide = Color(0xffc6ad7c);
  static const rewardBackdrop = Colors.black54;
  static const rewardIcon = Colors.white;
  static ButtonStyle cameraButton(HajnalStyle style) => IconButton.styleFrom(
    foregroundColor: style.color('accent'),
    side: BorderSide(color: style.color('border')),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    minimumSize: const Size(48, 48),
  );
  static BorderRadius border(double side) =>
      BorderRadius.circular(math.min(20, side / 10));
  static const background = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xffc7e6d9), Color(0xff9ed5cf)],
    ),
  );
  static BoxDecoration lookoutLabel(HajnalStyle style) => BoxDecoration(
    color: style.color('surface'),
    borderRadius: BorderRadius.circular(12),
  );
  static TextStyle lookoutText(HajnalStyle style, double unit) => style
      .text(TextRole.helper)
      .copyWith(fontSize: unit * .16, fontWeight: FontWeight.bold);
  static BoxDecoration targetMarker(HajnalStyle style) => BoxDecoration(
    color: style.color('surface'),
    shape: BoxShape.circle,
    border: Border.all(color: style.color('accent')),
  );
  static BoxDecoration previewFill(HajnalStyle style) => BoxDecoration(
    color: style.color('selected').withValues(alpha: .95),
    borderRadius: BorderRadius.circular(_previewRadius),
  );
  static double sandOpacity(bool preview) => preview ? .12 : 1;
  static double roadOpacity(bool preview) => preview ? .85 : 1;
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

class WaterPreviewBorder extends CustomPainter {
  WaterPreviewBorder(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(_previewRadius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 8) {
        canvas.drawPath(
          metric.extractPath(d, (d + 5).clamp(0, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(WaterPreviewBorder oldDelegate) =>
      oldDelegate.color != color;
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
