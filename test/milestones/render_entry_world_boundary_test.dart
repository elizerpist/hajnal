import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('prepared world keys are independent of camera in the new renderer', () {
    final source = File(
      'lib/features/milestones/presentation/forest_world_preparation_session.dart',
    ).readAsStringSync();
    final sceneStart = source.indexOf('ForestPreparedScene _scene(');
    final sceneEnd = source.indexOf('void report(bool hit)', sceneStart);
    expect(sceneStart, greaterThan(0));
    expect(sceneEnd, greaterThan(sceneStart));
    final key = source.substring(sceneStart, sceneEnd);
    expect(
      RegExp(r'^\s*_input\?\.frame\.camera,', multiLine: true).hasMatch(key),
      isFalse,
    );
    expect(
      source.contains(
        'final persistentForestInput = (state, catalog, camera);',
      ),
      isFalse,
    );
    expect(source.contains('coverage: camera,'), isFalse);
  });
  test('asset publication checks the requested world revision', () {
    final source = File(
      'lib/features/milestones/presentation/forest_world_preparation_session.dart',
    ).readAsStringSync();
    expect(
      source.contains('requestRevision == _input?.frame.state.revision'),
      isTrue,
    );
  });
  test('world lifecycle is a single UI-independent owner', () {
    final lifecycle = File(
      'lib/features/milestones/application/world_preparation_coordinator.dart',
    ).readAsStringSync();
    final imports = RegExp(
      r"""(?:import|export)\s+['"]([^'"]+)['"]""",
    ).allMatches(lifecycle).map((match) => match.group(1)!).toList();
    expect(imports, everyElement(startsWith('dart:')));
    expect(lifecycle, isNot(contains('BuildContext')));
    expect(lifecycle, isNot(contains('Widget')));
    final compatibility = File(
      'lib/features/milestones/application/serial_preparation.dart',
    ).readAsStringSync();
    expect(
      compatibility,
      contains("export '../../../core/async/serial_preparation.dart';"),
    );
    final scheduling = File(
      'lib/core/async/serial_preparation.dart',
    ).readAsStringSync();
    final schedulingImports = RegExp(
      r"""(?:import|export)\s+['"]([^'"]+)['"]""",
    ).allMatches(scheduling).map((match) => match.group(1)!).toList();
    expect(schedulingImports, everyElement(startsWith('dart:')));
    for (final forbidden in ['BuildContext', 'Widget', 'Repository']) {
      expect(scheduling, isNot(contains(forbidden)));
    }
    final screen = File(
      'lib/features/milestones/presentation/water_board_view.dart',
    ).readAsStringSync();
    expect(
      RegExp(r'class\s+WorldPreparationCoordinator').hasMatch(screen),
      isFalse,
    );
    final preparer = File(
      'lib/features/milestones/presentation/forest_world_preparer.dart',
    ).readAsStringSync();
    expect(
      RegExp(r'WorldPreparationCoordinator<').allMatches(preparer).length,
      1,
    );
  });
  test('the board widget does not own the preparation lifecycle', () {
    final screen = File(
      'lib/features/milestones/presentation/water_board_view.dart',
    ).readAsStringSync();
    for (final forbidden in [
      '_catalogLoading',
      '_assetsReady',
      '_forestError',
      '_partialState',
      '_completeState',
      '_worldResourcesComplete',
      '_preparingScene',
      '_preparingState',
      '_themeLoading',
      '_themeRevision',
      '_themeGeneration',
      '_extrasRevision',
      'Future<void> _loadForest(',
      'Future<void> _prepareTheme(',
      'forestAssetsFor(',
      'prepareTemplates(',
      'prepareExtras(',
      'WorldScene(',
    ]) {
      expect(
        screen.contains(forbidden),
        isFalse,
        reason: '$forbidden belongs to the preparation session',
      );
    }
    expect(screen, contains('_session.update('));
    final session = File(
      'lib/features/milestones/presentation/forest_world_preparation_session.dart',
    ).readAsStringSync();
    expect(session, contains('class ForestWorldPreparationView'));
    expect(
      session,
      contains('class ForestWorldPreparationSession extends ChangeNotifier'),
    );
    for (final forbidden in [
      'BuildContext',
      'package:flutter/material.dart',
      'package:flutter/widgets.dart',
      "import 'forest_terrain.dart'",
      'WidgetsBinding',
      'setState(',
    ]) {
      expect(
        session,
        isNot(contains(forbidden)),
        reason: 'session is independently testable',
      );
    }
  });
  test('publication owns matching state but never controller intent or UI', () {
    final source = File(
      'lib/features/milestones/presentation/forest_world_preparer.dart',
    ).readAsStringSync();
    for (final forbidden in [
      'BuildContext',
      'package:flutter/widgets.dart',
      'package:flutter/material.dart',
      'controller.select(',
      'controller.place(',
      'setState(',
    ]) {
      expect(source, isNot(contains(forbidden)));
    }
    final page = File(
      'lib/features/milestones/presentation/water_page.dart',
    ).readAsStringSync();
    expect(page, contains('_worldPreparer.matches('));
    expect(page, isNot(matches(RegExp(r'WorldPreparationStatus\s+_'))));
  });
  test(
    'readiness render selector cannot become a second preparation owner',
    () {
      final selector = File(
        'lib/features/milestones/presentation/world_readiness_builder.dart',
      ).readAsStringSync();
      final imports = RegExp(
        r"""import\s+['"]([^'"]+)['"]""",
      ).allMatches(selector).map((match) => match.group(1)).toList();
      expect(imports, ['package:flutter/widgets.dart']);
      for (final forbidden in [
        'ForestCatalog',
        'WaterController',
        'WorldPreparationStatus',
        'Repository',
        'Future<',
        'publish(',
      ]) {
        expect(selector, isNot(contains(forbidden)));
      }
      final page = File(
        'lib/features/milestones/presentation/water_page.dart',
      ).readAsStringSync();
      expect(page, contains('WorldReadinessBuilder('));
      expect(page, isNot(contains('_onWorldPublication')));
    },
  );
}
