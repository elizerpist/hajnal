import 'package:flutter/painting.dart';

Path basicShoreOutline() {
  final outline = Path()
    ..moveTo(23, 0)
    ..lineTo(105, 0)
    ..quadraticBezierTo(124, 0, 128, 20)
    ..lineTo(128, 103)
    ..quadraticBezierTo(128, 121, 106, 124)
    ..lineTo(23, 124)
    ..quadraticBezierTo(4, 124, 0, 105)
    ..lineTo(0, 23)
    ..quadraticBezierTo(0, 3, 23, 0)
    ..close();
  return outline;
}

Path legacyCinemaOutline(bool twoCells) {
  final outline = twoCells
      ? (Path()
          ..moveTo(14, 128)
          ..cubicTo(12, 100, 23, 71, 42, 50)
          ..cubicTo(64, 26, 86, 15, 117, 16)
          ..cubicTo(147, 7, 172, 14, 196, 28)
          ..cubicTo(223, 42, 237, 65, 235, 90)
          ..cubicTo(247, 119, 238, 153, 221, 177)
          ..cubicTo(210, 207, 183, 222, 153, 226)
          ..cubicTo(124, 237, 93, 227, 70, 219)
          ..cubicTo(40, 208, 19, 183, 16, 160)
          ..close())
      : (Path()
          ..moveTo(6, 58)
          ..cubicTo(8, 36, 24, 20, 40, 14)
          ..cubicTo(58, 6, 80, 9, 93, 14)
          ..cubicTo(110, 19, 120, 31, 121, 46)
          ..cubicTo(129, 64, 122, 88, 108, 101)
          ..cubicTo(95, 114, 80, 118, 62, 116)
          ..cubicTo(44, 120, 26, 110, 16, 99)
          ..cubicTo(7, 88, 2, 72, 6, 58)
          ..close());
  return outline;
}
