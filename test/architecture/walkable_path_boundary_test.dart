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

  test(
    'hybrid resources are prepared outside painters and share one cache',
    () {
      final adapter = File(
        'lib/features/walkable_path/data/bundle_walk_assets.dart',
      ).readAsStringSync();
      final controller = File(
        'lib/features/walkable_path/application/walk_controller.dart',
      ).readAsStringSync();
      final painter = File(
        'lib/features/walkable_path/presentation/walk_painters.dart',
      ).readAsStringSync();
      expect(controller, contains('RasterAssetCache('));
      expect(adapter, contains('RasterImage.decode('));
      expect(adapter, contains('catalog.json'));
      for (final forbidden in [
        'SvgPicture',
        'loadPicture',
        'loadString',
        'rootBundle',
        'jsonDecode',
        'toImage',
        'prepareSerially',
        'reachablePlans(',
      ]) {
        expect(painter, isNot(contains(forbidden)), reason: forbidden);
      }
      expect(painter, contains('drawImageRect('));
      expect(painter, isNot(contains('scene.map.draw')));
      final domain = Directory(
        'lib/features/walkable_path/domain',
      ).listSync().whereType<File>().map((f) => f.readAsStringSync()).join();
      expect(domain, isNot(contains('mapKey')));
      expect(domain, isNot(contains('Raster')));
    },
  );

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

  test(
    'quality observes rendered frames without creating an idle frame loop',
    () {
      final quality = File(
        'lib/features/walkable_path/application/walk_quality.dart',
      ).readAsStringSync();
      final controller = File(
        'lib/features/walkable_path/application/walk_controller.dart',
      ).readAsStringSync();
      expect(controller, contains('WalkQuality('));
      expect(quality, contains('addPostFrameCallback('));
      for (final forbidden in [
        'scheduleFrame(',
        'Ticker(',
        'Timer.periodic(',
      ]) {
        expect(quality, isNot(contains(forbidden)), reason: forbidden);
      }
    },
  );
  test('render preparation exposes only bounded UI geometry symbols', () {
    const root = 'lib/features/walkable_path/application/';
    final imports = RegExp(r"^import 'dart:ui'[^;]*;", multiLine: true);
    for (final entry in {
      'walk_catalog.dart': "import 'dart:ui' show Rect;",
      'walk_camera_view.dart': "import 'dart:ui' show Rect;",
      'walk_tiles.dart': "import 'dart:ui' show Rect;",
      'walk_view_data.dart': "import 'dart:ui' as ui show Offset, Path, Rect;",
    }.entries) {
      final source = File('$root${entry.key}').readAsStringSync();
      expect(imports.allMatches(source).map((m) => m.group(0)), [
        entry.value,
      ], reason: entry.key);
    }
    for (final file in Directory(
      'lib/features/walkable_path/domain',
    ).listSync().whereType<File>()) {
      expect(
        file.readAsStringSync(),
        isNot(contains("'dart:ui'")),
        reason: file.path,
      );
    }
  });
}
