import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/colored_triangles.dart';
import '../../../core/theme/water_visual.dart';

/// Paints only the already-selected open shore faces in screen coordinates.
void paintDuskShore(
  Canvas canvas,
  Path walls,
  List<({Offset a, Offset b})> edges,
  Offset drop,
  Map<String, Color> palette,
) {
  final light = palette['bankLight']!;
  final shade = palette['bankShade']!;
  final cracks = Path();
  final points = <Offset>[];
  final colors = <Color>[];
  final middle = WaterVisual.duskCliffMiddle(light, shade);
  final base = WaterVisual.duskCliffBase(shade);
  void band(
    Offset a,
    Offset b,
    double from,
    double to,
    Color top,
    Color bottom,
  ) {
    final p = a + drop * from, q = b + drop * from;
    final r = a + drop * to, s = b + drop * to;
    points.addAll([p, q, r, q, s, r]);
    colors.addAll([top, top, bottom, top, bottom, bottom]);
  }

  canvas.drawPath(walls, Paint()..color = shade);
  for (final edge in edges) {
    final a = edge.a, b = edge.b;
    band(a, b, 0, .55, light, middle);
    band(a, b, .55, .82, middle, shade);
    band(a, b, .82, 1, base, base);
    final length = (b - a).distance;
    if (length > 2 && ((a.dx * .7 + a.dy * 1.3).floor().abs() % 11 == 0)) {
      final start = a + (b - a) * .52 + drop * .22;
      cracks
        ..moveTo(start.dx, start.dy)
        ..lineTo(
          start.dx + math.min(length * .65, 2.2),
          start.dy + drop.dy * .29,
        )
        ..lineTo(
          start.dx - math.min(length * .42, 1.5),
          start.dy + drop.dy * .58,
        );
    }
  }
  if (points.isNotEmpty) {
    drawColoredTriangles(canvas, points, colors);
  }
  canvas.save();
  canvas.clipPath(walls);
  canvas.drawPath(
    cracks,
    Paint()
      ..color = WaterVisual.duskCliffCrack(shade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7,
  );
  canvas.restore();
}
