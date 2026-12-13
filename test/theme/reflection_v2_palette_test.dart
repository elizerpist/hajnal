import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/artwork/reflection_dawn.dart';
import 'package:hajnal/core/theme/reflection_visual.dart';

void main() {
  test('gradient stop IDs use the same semantic ridge color', () {
    const palette = ReflectionVisual.dawnPalette;
    const mapper = ReflectionDawnColorMapper(palette);
    for (final suffix in ['start', 'end']) {
      expect(
        mapper.substitute(
          'ridge-far-$suffix',
          'stop',
          'stop-color',
          Colors.black,
        ),
        palette.ridgeFar,
      );
    }
  });
  test('theme color substitution preserves source transparency', () {
    const mapper = ReflectionDawnColorMapper(ReflectionVisual.dawnPalette);
    final source = Colors.black.withValues(alpha: .25);
    expect(
      mapper.substitute('ridge-far', 'path', 'fill', source).a,
      closeTo(source.a, .001),
    );
  });
}
