import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/artwork/reflection_dawn.dart';
import 'package:hajnal/core/theme/reflection_visual.dart';

void main() {
  test(
    'each SVG role can be recolored separately and equal palettes share a loader key',
    () {
      const palette = ReflectionDawnPalette(
        skyHaze: Colors.blue,
        ridgeFar: Colors.green,
        ridgeNear: Colors.yellow,
        dawnLight: Colors.orange,
      );
      const mapper = ReflectionDawnColorMapper(palette);
      for (final id in ['sky-haze', 'ridge-far', 'ridge-near', 'dawn-light']) {
        expect(
          mapper.substitute(
            id,
            'path',
            id == 'dawn-light' ? 'stroke' : 'fill',
            Colors.black,
          ),
          palette.role(id),
        );
      }
      expect(
        mapper.substitute(null, 'path', 'fill', Colors.black),
        Colors.black,
      );
      const equivalent = ReflectionDawnPalette(
        skyHaze: Colors.blue,
        ridgeFar: Colors.green,
        ridgeNear: Colors.yellow,
        dawnLight: Colors.orange,
      );
      expect(mapper, const ReflectionDawnColorMapper(equivalent));
      expect(
        mapper.hashCode,
        const ReflectionDawnColorMapper(equivalent).hashCode,
      );
      expect(
        mapper,
        isNot(const ReflectionDawnColorMapper(ReflectionVisual.dawnPalette)),
      );
    },
  );
  test(
    'approved transparent SVG geometry and all four role IDs remain vector-only',
    () {
      for (final name in ['mood', 'practice']) {
        final svg = File(
          'assets/artwork/reflection/reflection_${name}_dawn.svg',
        ).readAsStringSync();
        expect(svg, isNot(contains('<image')));
        expect(svg, isNot(contains('data:')));
        for (final id in [
          'sky-haze',
          'ridge-far',
          'ridge-near',
          'dawn-light',
        ]) {
          expect('id="$id"'.allMatches(svg), hasLength(1));
        }
        if (name == 'practice') expect(svg, contains('opacity="0.76"'));
      }
    },
  );
}
