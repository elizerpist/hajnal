import 'package:flutter/material.dart';
import 'domain/style_roles.dart';
import 'hajnal_theme.dart';

/// Mood identities correspond to the five faces in the reflection reference.
abstract final class ReflectionVisual {
  static const progressRadius = BorderRadius.all(Radius.circular(8));
  static const dawnPalette = ReflectionDawnPalette(
    skyHaze: Color(0xFFF3E2EC),
    ridgeFar: Color(0xFFEDE3F1),
    ridgeNear: Color(0xFFE9DFEF),
    dawnLight: Color(0xFFF6C6C3),
  );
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
  });
  final Color skyHaze, ridgeFar, ridgeNear, dawnLight;
  Color? role(String? id) => switch (id) {
    'sky-haze' => skyHaze,
    'ridge-far' => ridgeFar,
    'ridge-near' => ridgeNear,
    'dawn-light' => dawnLight,
    _ => null,
  };
  @override
  bool operator ==(Object other) =>
      other is ReflectionDawnPalette &&
      skyHaze == other.skyHaze &&
      ridgeFar == other.ridgeFar &&
      ridgeNear == other.ridgeNear &&
      dawnLight == other.dawnLight;
  @override
  int get hashCode => Object.hash(skyHaze, ridgeFar, ridgeNear, dawnLight);
}
