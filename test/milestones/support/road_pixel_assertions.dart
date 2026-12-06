import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reads the real board capture, with a one-pixel rasterisation allowance.
Future<bool> hasRoadPixel(
  WidgetTester tester,
  GlobalKey boundary,
  Offset point,
) async {
  return (await tester.runAsync(() async {
    final image =
        await (boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    var found = false;
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final x = point.dx.floor() + dx;
        final y = point.dy.floor() + dy;
        if (x < 0 || y < 0 || x >= image.width || y >= image.height) continue;
        final index = (y * image.width + x) * 4;
        for (final rgb in [(243, 223, 178), (249, 232, 191)]) {
          if ((bytes.getUint8(index) - rgb.$1).abs() <= 13 &&
              (bytes.getUint8(index + 1) - rgb.$2).abs() <= 13 &&
              (bytes.getUint8(index + 2) - rgb.$3).abs() <= 13 &&
              bytes.getUint8(index + 3) == 255) {
            found = true;
          }
        }
      }
    }
    image.dispose();
    return found;
  }))!;
}
