import 'package:flutter/material.dart';

import 'hajnal_theme.dart';

abstract final class SurvivalVisual {
  static const artworkPalette = SurvivalArtworkPalette(
    surface: Color(0xfff8f1f7),
    mist: Color(0xfff1dde9),
    warm: Color(0xfff6cfbf),
    ridge: Color(0xffc7afd9),
    depth: Color(0xffaa96c8),
    water: Color(0xffc2bedf),
    leaf: Color(0xff91a39a),
    light: Color(0xfffff7ef),
  );

  static SurvivalArtworkPalette paletteFor(HajnalStyle style) {
    Color tint(Color source) => style.artworkColor(source);
    return SurvivalArtworkPalette(
      surface: style.color('background'),
      mist: tint(artworkPalette.mist),
      warm: tint(artworkPalette.warm),
      ridge: tint(artworkPalette.ridge),
      depth: tint(artworkPalette.depth),
      water: tint(artworkPalette.water),
      leaf: tint(artworkPalette.leaf),
      light: tint(artworkPalette.light),
    );
  }
}

@immutable
class SurvivalArtworkPalette {
  const SurvivalArtworkPalette({
    required this.surface,
    required this.mist,
    required this.warm,
    required this.ridge,
    required this.depth,
    required this.water,
    required this.leaf,
    required this.light,
  });

  final Color surface, mist, warm, ridge, depth, water, leaf, light;

  Color role(String role) => switch (role) {
    'surface' => surface,
    'mist' => mist,
    'warm' => warm,
    'ridge' => ridge,
    'depth' => depth,
    'water' => water,
    'leaf' => leaf,
    'light' => light,
    _ => throw FormatException('Unknown survival artwork role: $role'),
  };

  @override
  bool operator ==(Object other) =>
      other is SurvivalArtworkPalette &&
      surface == other.surface &&
      mist == other.mist &&
      warm == other.warm &&
      ridge == other.ridge &&
      depth == other.depth &&
      water == other.water &&
      leaf == other.leaf &&
      light == other.light;

  @override
  int get hashCode =>
      Object.hash(surface, mist, warm, ridge, depth, water, leaf, light);
}
