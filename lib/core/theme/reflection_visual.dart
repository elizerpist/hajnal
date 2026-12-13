import 'package:flutter/material.dart';
import 'domain/style_roles.dart';
import 'hajnal_theme.dart';

/// Mood identities correspond to the five faces in the reflection reference.
abstract final class ReflectionVisual {
  static const progressRadius = BorderRadius.all(Radius.circular(8));
  static const dawnPalette = ReflectionDawnPalette(
    skyHaze: Color(0xFFEED8E7),
    ridgeFar: Color(0xFFD9CCE9),
    ridgeNear: Color(0xFFE1D2E8),
    dawnLight: Color(0xFFECC2C2),
  );
  static ReflectionDawnPalette dawnFor(HajnalStyle style) {
    final accent = style.color('accent');
    // Tint all roles together; source SVG stop opacity remains intact.
    final shift = ((HSLColor.fromColor(accent).hue - 270).abs() / 120).clamp(
      0.0,
      .35,
    );
    Color tint(Color source) => Color.lerp(source, accent, shift)!;
    return ReflectionDawnPalette(
      skyHaze: tint(dawnPalette.skyHaze),
      dawnPeach: tint(dawnPalette.dawnPeach),
      ridgeFar: tint(dawnPalette.ridgeFar),
      ridgeNear: tint(dawnPalette.ridgeNear),
      dawnLight: tint(dawnPalette.dawnLight),
      contourLight: tint(dawnPalette.contourLight),
      contourSoft: tint(dawnPalette.contourSoft),
      waveAccent: accent,
      waveMuted: Color.lerp(style.color('background'), accent, .4)!,
    );
  }

  static LinearGradient accentGradient(Color accent) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accent, Color.lerp(accent, Colors.white, .4)!],
  );
  static BoxDecoration primaryButton(HajnalStyle style) => BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        style.color('accent'),
        Color.lerp(style.color('accent'), Colors.black, .15)!,
      ],
    ),
    borderRadius: BorderRadius.circular(
      style.definitions.buttons[ButtonRole.primary]!.radius,
    ),
  );
  static BoxDecoration dashboardIcon(Color accent) => BoxDecoration(
    shape: BoxShape.circle,
    gradient: accentGradient(accent),
    boxShadow: [
      BoxShadow(
        color: accent.withValues(alpha: .23),
        blurRadius: 20,
        offset: const Offset(0, 10),
      ),
    ],
  );
  static TextStyle moodLabel(HajnalStyle style, {required bool selected}) =>
      style
          .text(TextRole.body)
          .copyWith(fontWeight: selected ? FontWeight.w700 : null);
  static const moodColors = [
    Color(0xFFB18AAD),
    Color(0xFFC98E9C),
    Color(0xFFD3A15B),
    Color(0xFF7BA7C4),
    Color(0xFF7FB69A),
  ];
}

@immutable
class ReflectionDawnPalette {
  const ReflectionDawnPalette({
    required this.skyHaze,
    required this.ridgeFar,
    required this.ridgeNear,
    required this.dawnLight,
    this.dawnPeach = const Color(0xFFF4D6CF),
    this.contourLight = const Color(0xFFFCF3FA),
    this.contourSoft = const Color(0xFFF9EDF6),
    this.waveAccent = const Color(0xFFAF93D2),
    this.waveMuted = const Color(0xFFCDB9DF),
  });
  final Color skyHaze, ridgeFar, ridgeNear, dawnLight;
  final Color dawnPeach, contourLight, contourSoft, waveAccent, waveMuted;
  Color? role(String? id) =>
      switch (id?.replaceFirst(RegExp(r'-(start|end)$'), '')) {
        'sky-haze' || 'sky-rose' => skyHaze,
        'dawn-peach' => dawnPeach,
        'ridge-far' => ridgeFar,
        'ridge-near' => ridgeNear,
        'dawn-light' || 'horizon-light' => dawnLight,
        'contour-light' => contourLight,
        'contour-soft' => contourSoft,
        'wave-accent' => waveAccent,
        'wave-muted' => waveMuted,
        _ => null,
      };
  @override
  bool operator ==(Object other) =>
      other is ReflectionDawnPalette &&
      skyHaze == other.skyHaze &&
      ridgeFar == other.ridgeFar &&
      ridgeNear == other.ridgeNear &&
      dawnLight == other.dawnLight &&
      dawnPeach == other.dawnPeach &&
      contourLight == other.contourLight &&
      contourSoft == other.contourSoft &&
      waveAccent == other.waveAccent &&
      waveMuted == other.waveMuted;
  @override
  int get hashCode => Object.hash(
    skyHaze,
    ridgeFar,
    ridgeNear,
    dawnLight,
    dawnPeach,
    contourLight,
    contourSoft,
    waveAccent,
    waveMuted,
  );
}
