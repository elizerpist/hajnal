import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../hajnal_theme.dart';

/// The painted viewport and older system-bar fallback share the same surface.
class HajnalSystemSurface extends StatelessWidget {
  const HajnalSystemSurface({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final background = HajnalStyle.of(context).color('background');
    final brightness = ThemeData.estimateBrightnessForColor(background);
    final icons = brightness == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: icons,
        statusBarBrightness: brightness,
        systemStatusBarContrastEnforced: false,
        systemNavigationBarColor: background,
        systemNavigationBarDividerColor: background,
        systemNavigationBarIconBrightness: icons,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ColoredBox(color: background, child: child),
    );
  }
}
