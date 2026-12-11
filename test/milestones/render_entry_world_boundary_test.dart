import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('prepared world keys are independent of camera in the new renderer', () {
    final source = File(
      'lib/features/milestones/presentation/water_board_view.dart',
    ).readAsStringSync();
    final sceneStart = source.indexOf('ForestPreparedScene _scene(');
    final sceneEnd = source.indexOf('void report(bool hit)', sceneStart);
    expect(sceneStart, greaterThan(0));
    expect(sceneEnd, greaterThan(sceneStart));
    final key = source.substring(sceneStart, sceneEnd);
    expect(
      RegExp(r'^\s*_latestFrame\?\.camera,', multiLine: true).hasMatch(key),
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
      'lib/features/milestones/presentation/water_board_view.dart',
    ).readAsStringSync();
    expect(
      source.contains('requestRevision == _latestFrame?.state.revision'),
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
}
