import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('walk prototype has no persistence or old board dependencies', () {
    final files = Directory('lib/features/walkable_path')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final forbidden in [
        'milestones/',
        'database/',
        'package:drift/',
        'dart:io',
        'package:http/',
        'SharedPreferences',
        'MethodChannel',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: file.path);
      }
      if (file.path.contains('/domain/')) {
        expect(source, isNot(contains('package:flutter/')), reason: file.path);
      }
      if (file.path.contains('/presentation/')) {
        for (final forbidden in [
          '/data/',
          '/domain/',
          'rootBundle',
          'jsonDecode',
          'reachablePlans(',
          'instantiateImageCodec',
          'WalkSession(',
          'WalkController(',
        ]) {
          expect(source, isNot(contains(forbidden)), reason: file.path);
        }
      }
      if (file.path.contains('/application/')) {
        for (final forbidden in [
          'BuildContext',
          'package:flutter/widgets.dart',
          'package:flutter/material.dart',
          '/data/',
        ]) {
          expect(source, isNot(contains(forbidden)), reason: file.path);
        }
      }
    }
  });

  test('walk production path is vector only with no raster fallback', () {
    final files = Directory('lib/features/walkable_path')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final forbidden in [
        'raster_asset_cache.dart',
        'raster_image.dart',
        'drawImage',
        'toImage',
        'instantiateImageCodec',
        '.png',
        '.webp',
        '.jpg',
        'Image.asset',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: file.path);
      }
    }
    final painter = File(
      'lib/features/walkable_path/presentation/walk_painters.dart',
    ).readAsStringSync();
    expect(painter, contains('.draw(canvas)'));
    final page = File(
      'lib/features/walkable_path/presentation/walk_page.dart',
    ).readAsStringSync();
    expect(page, contains('willChange: true'));
  });

  test('one state write path, framework camera and isolated actor repaint', () {
    final controller = File(
      'lib/features/walkable_path/application/walk_controller.dart',
    ).readAsStringSync();
    final page = File(
      'lib/features/walkable_path/presentation/walk_page.dart',
    ).readAsStringSync();
    final painter = File(
      'lib/features/walkable_path/presentation/walk_painters.dart',
    ).readAsStringSync();
    expect(controller, contains('WalkSession('));
    expect(page, contains('InteractiveViewer('));
    expect(page, contains('TransformationController('));
    expect(page, contains('WalkActorPainter('));
    expect(painter, contains('super(repaint:'));
    for (final forbidden in [
      'loadImage(',
      'decode(',
      'reachablePlans(',
      'jsonDecode',
    ]) {
      expect(painter, isNot(contains(forbidden)));
    }
  });
}
