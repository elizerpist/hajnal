import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cinema rules and persistence remain outside the screen', () {
    final ui = File(
      'lib/features/milestones/presentation/water_page.dart',
    ).readAsStringSync();
    final controller = File(
      'lib/features/milestones/application/water_controller.dart',
    ).readAsStringSync();
    expect(ui, isNot(contains('PathRules')));
    expect(ui, isNot(contains('WaterBoardRepository')));
    expect(ui, isNot(contains('customStatement')));
    expect(controller, isNot(contains('BuildContext')));
    expect(controller, isNot(contains('package:drift/')));
  });
  test('water board has one repository and one shared tile renderer', () {
    final directory = Directory('lib/features/milestones');
    expect(directory.existsSync(), isTrue);
    final files = directory
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      if (file.path.contains('/presentation/') ||
          file.path.contains('/application/')) {
        expect(source, isNot(contains('package:drift/')), reason: file.path);
        expect(source, isNot(contains('/data/')), reason: file.path);
        expect(source, isNot(contains('core/database/')), reason: file.path);
      }
      if (file.path.contains('/domain/')) {
        expect(source, isNot(contains('package:flutter/')), reason: file.path);
      }
    }
    expect(
      files.where(
        (f) => RegExp(
          r'implements\s+MultiStationWaterBoardStore\b',
        ).hasMatch(f.readAsStringSync()),
      ),
      hasLength(1),
    );
    expect(
      files.where((f) => f.readAsStringSync().contains('class WaterTileView')),
      hasLength(1),
    );
  });
  test(
    'water controller owns published state and does not expose a write path',
    () {
      final source = File(
        'lib/features/milestones/application/water_controller.dart',
      ).readAsStringSync();
      expect(source, contains('get state'));
      expect(source, contains('get message'));
      expect(
        RegExp(
          r'\b(?:WaterState\?|String\?)\s+(state|message)\s*[;=]',
        ).hasMatch(source),
        isFalse,
      );
    },
  );
  test(
    'one domain rule owns connectivity and placement is confirmed by controller',
    () {
      final rules = File('lib/features/milestones/domain/path_rules.dart');
      expect(rules.existsSync(), isTrue);
      final ruleSource = rules.readAsStringSync();
      expect(ruleSource, isNot(contains('package:flutter/')));
      final ui = File(
        'lib/features/milestones/presentation/water_page.dart',
      ).readAsStringSync();
      final controller = File(
        'lib/features/milestones/application/water_controller.dart',
      ).readAsStringSync();
      final repository = File(
        'lib/features/milestones/data/water_board_repository.dart',
      ).readAsStringSync();
      expect(ui, isNot(contains('.place(')));
      expect(ui, isNot(contains('path_rules.dart')));
      expect(controller, contains('PathRules'));
      expect(repository, contains('PathRules'));
    },
  );
  test('shared water view values contain no rules or dependencies', () {
    final values = File(
      'lib/features/milestones/domain/water_view_data.dart',
    ).readAsStringSync();
    expect(values, isNot(contains('import ')));
    expect(values, isNot(contains('PathRules')));
    expect(values, isNot(contains('WaterBoard')));
  });
  test('cinema projection and persistence have single owners', () {
    final feature = Directory('lib/features/milestones');
    final files = feature
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    expect(
      files.where(
        (file) => file.readAsStringSync().contains('class BoardProjection'),
      ),
      hasLength(1),
    );
    for (final file in files) {
      final source = file.readAsStringSync();
      if (file.path.contains('/presentation/')) {
        expect(source, isNot(contains('waterMilestones')), reason: file.path);
        expect(source, isNot(contains('PathRules')), reason: file.path);
      }
      if (file.path.contains('/domain/')) {
        expect(source, isNot(contains('package:flutter/')), reason: file.path);
        expect(source, isNot(contains('package:drift/')), reason: file.path);
      }
    }
  });
  test('forest choice and persistent board writes have one owner', () {
    final feature = Directory('lib/features/milestones');
    final files = feature
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    expect(
      files.where(
        (file) => file.readAsStringSync().contains('class ForestChoice'),
      ),
      hasLength(1),
    );
    expect(
      files.where(
        (file) => RegExp(
          r'implements\s+MultiStationWaterBoardStore\b',
        ).hasMatch(file.readAsStringSync()),
      ),
      hasLength(1),
    );
    for (final file in files.where((file) => file.path.contains('/domain/'))) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('package:flutter/')), reason: file.path);
      expect(source, isNot(contains('package:drift/')), reason: file.path);
    }
  });
  test('V5 station definitions and shared camera each have one owner', () {
    final feature = Directory('lib/features/milestones');
    final files = feature
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();
    expect(
      files.where(
        (file) => file.readAsStringSync().contains('class BoardCamera'),
      ),
      hasLength(1),
    );
    final registry = File(
      'lib/features/milestones/domain/milestone_definition.dart',
    ).readAsStringSync();
    expect(registry, contains('stationDefinitions'));
    for (final file in files.where(
      (file) => file.path.contains('/presentation/'),
    )) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('package:drift/')), reason: file.path);
      expect(
        source,
        isNot(contains('WaterBoardRepository')),
        reason: file.path,
      );
      expect(source, isNot(contains('customStatement')), reason: file.path);
    }
  });
  test('V8 diagnostics has one session owner and no persistence imports', () {
    final directory = Directory('lib/features/milestones');
    final files = directory
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(
      files.where(
        (f) => f.readAsStringSync().contains('class BoardDiagnostics'),
      ),
      hasLength(1),
    );
    final session = File(
      'lib/features/milestones/application/board_diagnostics.dart',
    ).readAsStringSync();
    expect(session, isNot(contains('package:drift/')));
    expect(session, isNot(contains('WaterBoardRepository')));
    expect(session, isNot(contains('BuildContext')));
  });
  test('R02 rendering and persistence keep distinct owners', () {
    final page = File(
      'lib/features/milestones/presentation/water_page.dart',
    ).readAsStringSync();
    final repository = File(
      'lib/features/milestones/data/water_board_repository.dart',
    ).readAsStringSync();
    final domain = File(
      'lib/features/milestones/domain/path_rules.dart',
    ).readAsStringSync();
    expect(page, contains("kind: 'world_boundary'"));
    expect(page, contains('BoardFrameGeometryCache'));
    expect(page, isNot(contains('waterInventory')));
    expect(repository, isNot(contains('dart:ui')));
    expect(repository, isNot(contains('package:flutter/')));
    expect(domain, isNot(contains('package:flutter/')));
    expect(domain, isNot(contains('package:drift/')));
  });
  test('R03 reward persistence and diagnostic export stay outside widgets', () {
    final reward = File(
      'lib/features/milestones/presentation/reward_page.dart',
    ).readAsStringSync();
    final controller = File(
      'lib/features/milestones/application/water_controller.dart',
    ).readAsStringSync();
    final session = File(
      'lib/features/milestones/application/board_diagnostics.dart',
    ).readAsStringSync();
    expect(reward, isNot(contains('markNamedRewardShown')));
    expect(reward, isNot(contains('WaterBoardRepository')));
    expect(controller, isNot(contains('BuildContext')));
    expect(controller, isNot(contains('package:drift/')));
    expect(session, isNot(contains('BuildContext')));
    expect(session, isNot(contains('WaterBoardRepository')));
  });
}
