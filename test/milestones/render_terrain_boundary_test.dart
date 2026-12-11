import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('prepared coast and preview share one geometry cache owner', () {
    final source = File(
      'lib/features/milestones/presentation/water_board_view.dart',
    ).readAsStringSync();
    expect(source, contains('if (widget.usePreparedTerrain)'));
    expect(source, contains('_coastGeometry = resolve(null)'));
    expect(source, contains('persistent_scene; nested in geometry_cache'));
    expect(source, contains('if (!hit && !widget.usePreparedTerrain)'));
  });

  test('preview promotion stays with the existing ordered source owners', () {
    final terrain = File(
      'lib/features/milestones/presentation/forest_terrain.dart',
    ).readAsStringSync();
    expect(terrain, contains('_coastTerrain = _previewTerrain'));
    expect(terrain, contains('_preparedSources.resolve(scene)'));
    expect(terrain, isNot(contains('TerrainArtifactKey')));
    final components = File(
      'lib/features/milestones/presentation/prepared_terrain_components.dart',
    ).readAsStringSync();
    expect(
      components,
      contains('identical(prior.sources[i].path, group[i].path)'),
    );
    expect(components, isNot(contains('WaterController')));
  });

  test('water control cannot become world, storage or hit-test input', () {
    for (final name in [
      'world_scene',
      'forest_world_preparation_session',
      'forest_world_preparer',
      'prepared_terrain',
      'forest_geometry',
    ]) {
      final source = File(
        'lib/features/milestones/presentation/$name.dart',
      ).readAsStringSync();
      expect(source, isNot(contains('decorativeWaterEnabled')), reason: name);
    }
    final controller = File(
      'lib/features/milestones/application/water_controller.dart',
    ).readAsStringSync();
    expect(controller, isNot(contains('decorativeWaterEnabled')));
    final page = File(
      'lib/features/milestones/presentation/water_page.dart',
    ).readAsStringSync();
    expect(page, contains('_worldPreparer.matches('));
    expect(page, isNot(contains('_worldPreparer.publish(')));
    expect(page, isNot(contains('TerrainArtifactKey')));
  });

  test('terrain and shore use the same immutable world bounds index', () {
    final helper = File('lib/core/world_bounds_index.dart');
    expect(helper.existsSync(), isTrue);
    for (final name in ['forest_terrain', 'prepared_terrain_components']) {
      final source = File(
        'lib/features/milestones/presentation/$name.dart',
      ).readAsStringSync();
      expect(
        source,
        contains("import '../../../core/world_bounds_index.dart'"),
      );
      expect(source, contains('WorldBoundsIndex'));
      expect(source, isNot(contains('Map<(int, int), List<int>> _')));
    }
  });
  test('terrain preparation owns boolean and contour work outside paint', () {
    final file = File(
      'lib/features/milestones/presentation/prepared_terrain.dart',
    );
    expect(
      file.existsSync(),
      isTrue,
      reason: 'prepared terrain owner is required',
    );
    final source = file.readAsStringSync();
    for (final forbidden in [
      'package:flutter/widgets.dart',
      'package:flutter/material.dart',
      'dart:io',
      'CustomPainter',
      'BuildContext',
      'Repository',
    ]) {
      expect(source.contains(forbidden), isFalse, reason: forbidden);
    }
    expect(source.contains('class PreparedTerrainCache'), isTrue);
  });

  test('prepared paint consumes precomputed visibility, ports and shore', () {
    final source = File(
      'lib/features/milestones/presentation/forest_terrain.dart',
    ).readAsStringSync();
    expect(source, contains('class _ForestPaintFrame'));
    final painter = source.substring(source.indexOf('class _ForestPainter'));
    final paint = painter.substring(painter.indexOf('void paint(Canvas'));
    expect(paint.contains('Path.combine('), isFalse);
    expect(paint.contains('.computeMetrics('), isFalse);
    for (final forbidden in [
      'visiblePieces.resolve(',
      '_preparePortOverlay(',
      'geometry.marks.where(',
      'geometry.fragments.where(',
    ]) {
      expect(paint.contains(forbidden), isFalse, reason: forbidden);
    }
    expect(paint, contains('final frame = _preparedFrame ?? _prepareFrame()'));
    expect(paint, contains('frame.walls ?? _prepareWalls('));
    expect(paint, contains('if (usePreparedFrame)'));
    expect(paint, contains('frame.ports!.clips['));
    expect(paint, contains('frame.marks'));
    expect(paint, contains('preparedShoreMesh!.paint('));
    expect(paint, contains('preparedGround!.coverage'));
    final constructor = painter.substring(
      0,
      painter.indexOf('void paint(Canvas'),
    );
    expect(
      constructor,
      contains('if (usePreparedFrame) _preparedFrame = _prepareFrame()'),
    );
    expect(constructor, contains('visiblePieces.resolve('));
    expect(constructor, contains('_preparePortOverlay('));
    expect(constructor, contains('buildClips: usePreparedFrame'));
    expect(constructor, contains('_prepareWalls('));
  });
}
