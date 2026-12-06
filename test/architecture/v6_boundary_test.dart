import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final feature = Directory('lib/features/milestones');
  final files = feature
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();
  final registry = File(
    'lib/features/milestones/domain/milestone_definition.dart',
  );
  final viewContract = File(
    'lib/features/milestones/domain/water_view_data.dart',
  );
  final repository = File(
    'lib/features/milestones/data/water_board_repository.dart',
  );

  test('ordered station media have one immutable view-contract owner', () {
    expect(files, isNotEmpty);
    expect(registry.existsSync(), isTrue);
    final owners = files
        .where(
          (file) => RegExp(
            r'\bclass\s+MilestoneMedia\b',
          ).hasMatch(file.readAsStringSync()),
        )
        .toList();
    expect(owners.map((file) => file.path), [viewContract.path]);
    expect(registry.readAsStringSync(), contains('rewardKeys'));
    expect(repository.readAsStringSync(), contains('.rewardKeys'));
  });

  test('station reward writes have one repository owner', () {
    final writers = files
        .where(
          (file) => RegExp(
            r'\.into\(\s*_db\.waterRewards\s*\)',
          ).hasMatch(file.readAsStringSync()),
        )
        .toList();
    expect(writers.map((file) => file.path), [repository.path]);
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

  test(
    'station photos use the single-photo route and central access state',
    () {
      final page = File(
        'lib/features/milestones/presentation/water_page.dart',
      ).readAsStringSync();
      expect(page, isNot(contains('RewardPage.gallery(')));
      expect(page, contains('controller.stationMedia('));
      expect(page, contains('controller.canOpenStation('));
      expect(page, contains('earnedRewards'));
    },
  );
}
