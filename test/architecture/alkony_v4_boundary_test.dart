import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const root = 'lib/features/milestones';

  test('one view contract extent feeds domain and every world boundary', () {
    final domain = File('$root/domain/water_board.dart').readAsStringSync();
    final values = File('$root/domain/water_view_data.dart').readAsStringSync();
    expect(values, contains('const waterBoardSize = 16;'));
    expect(domain, contains('static const size = waterBoardSize;'));
    final declarations = Directory(root)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .where(
          (file) => RegExp(
            r'\bconst\s+waterBoardSize\s*=',
          ).hasMatch(file.readAsStringSync()),
        );
    expect(declarations, hasLength(1));
    for (final name in [
      'board_camera.dart',
      'board_frame.dart',
      'water_page.dart',
      'forest_terrain.dart',
    ]) {
      final source = File('$root/presentation/$name').readAsStringSync();
      expect(source, contains('waterBoardSize'), reason: name);
      expect(
        source,
        isNot(contains("../domain/water_board.dart")),
        reason: name,
      );
      expect(source, isNot(contains('package:drift/')), reason: name);
      expect(source, isNot(contains('WaterBoardRepository')), reason: name);
    }
  });

  test('station schema upgrade remains owned by the core database', () {
    final database = File('lib/core/database/hajnal_database.dart');
    final source = database.readAsStringSync();
    expect(source, contains('schemaVersion => hajnalDatabaseSchemaVersion'));
    final featureFiles = Directory(root)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    for (final file in featureFiles) {
      final content = file.readAsStringSync().toUpperCase();
      expect(
        content,
        isNot(contains('ALTER TABLE WATER_MILESTONES')),
        reason: file.path,
      );
      expect(
        content,
        isNot(contains('PRAGMA USER_VERSION')),
        reason: file.path,
      );
    }
  });

  test('board persistence and presentation artwork each have one owner', () {
    final files = Directory(root)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    expect(
      files.where(
        (file) => RegExp(
          r'implements\s+MultiStationWaterBoardStore\b',
        ).hasMatch(file.readAsStringSync()),
      ),
      hasLength(1),
    );
    expect(
      files.where(
        (file) => file.readAsStringSync().contains('enum MapArtworkTheme'),
      ),
      hasLength(1),
    );
    for (final file in files.where((file) => file.path.contains('/domain/'))) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('package:flutter/')), reason: file.path);
      expect(source, isNot(contains('package:drift/')), reason: file.path);
      expect(source, isNot(contains('milestones/dusk')), reason: file.path);
    }
  });
}
