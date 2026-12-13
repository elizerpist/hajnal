import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'hajnal_theme.dart';
import 'domain/style_roles.dart';

const _previewRadius = 9.0;

abstract final class WaterVisual {
  // Matches the walkable centre in the Alkony Basic road SVGs.
  static const walkableWater = Color(0xff101c58);
  static const walkableTrailFill = Color(0xddeee9fc);
  static const walkableTrailEdge = Color(0xff53426f);
  static const duskBasicTrail = Color(0xffffdc9a);
  static Color duskJoinedTrail(Color first, Color second) =>
      Color.lerp(first, second, .5)!;
  static Color duskCliffMiddle(Color light, Color shade) =>
      Color.lerp(light, shade, .55)!;
  static Color duskCliffBase(Color shade) =>
      Color.lerp(shade, Colors.black, .16)!;
  static Color duskCliffCrack(Color shade) => shade.withValues(alpha: .7);
  static const diagnosticBackground = Color(0xff1e1e2e);
  static const diagnosticText = Color(0xffcdd6f4);
  static const diagnosticAccent = Color(0xff06b6d4);
  static const diagnosticRecording = Colors.red;
  static const diagnosticBodyStyle = TextStyle(
    color: diagnosticText,
    fontSize: 13,
  );
  static const diagnosticTitleStyle = TextStyle(
    color: diagnosticText,
    fontWeight: FontWeight.bold,
    fontSize: 16,
  );
  static const diagnosticDropdownStyle = TextStyle(color: diagnosticText);
  static const diagnosticLogStyle = TextStyle(
    color: diagnosticText,
    fontFamily: 'monospace',
    fontSize: 11,
  );
  static final diagnosticButtonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );
  static final diagnosticCopyButtonStyle = FilledButton.styleFrom(
    backgroundColor: diagnosticAccent,
    foregroundColor: diagnosticBackground,
    shape: diagnosticButtonShape,
  );
  static const shoreSide = Color(0xffc6ad7c);
  static const rewardBackdrop = Colors.black54;
  static const rewardIcon = Colors.white;
  static const rewardOverlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemStatusBarContrastEnforced: false,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarContrastEnforced: false,
  );
  static const targetCorner = Radius.circular(_previewRadius);
  static Radius targetCornerInWorld(double unit) =>
      Radius.circular(targetCorner.x / unit);
  static const forestDryCorner = Radius.circular(9);
  static const stationCardFrameWidth = 1.5;
  static final stationCardBorder = BorderRadius.circular(7);
  static final stationCardImageBorder = BorderRadius.circular(4);
  static final rewardTitleDecoration = BoxDecoration(
    color: rewardBackdrop,
    borderRadius: BorderRadius.circular(12),
  );
  static final rewardPageIndicatorDecoration = BoxDecoration(
    color: rewardBackdrop,
    borderRadius: BorderRadius.circular(20),
  );
  static const rewardTitleText = TextStyle(color: rewardIcon);
  static Color forestPaletteColor(String value) =>
      Color(int.parse('ff${value.substring(1)}', radix: 16));
  static ButtonStyle cameraButton(HajnalStyle style) => IconButton.styleFrom(
    foregroundColor: style.color('accent'),
    backgroundColor: style.color('surface'),
    side: BorderSide(color: style.color('border')),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    minimumSize: const Size(48, 48),
  );
  static final miniMapShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(14),
  );
  static RoundedRectangleBorder panelShape(HajnalStyle style) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: style.color('border')),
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
  static BoxDecoration forestPreviewFill(HajnalStyle style) => BoxDecoration(
    color: style.color('selected').withValues(alpha: .28),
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
