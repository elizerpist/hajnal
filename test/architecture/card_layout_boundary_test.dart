import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('card geometry and opt-in work metrics have one presentation owner', () {
    const owner = 'lib/features/milestones/presentation/station_card.dart';
    final source = File(owner).readAsStringSync();
    final imports = RegExp(
      r"import '([^']+)';",
    ).allMatches(source).map((match) => match[1]).toSet();
    expect(imports, {
      'package:flutter/foundation.dart',
      'package:flutter/material.dart',
      '../../../core/theme/hajnal_theme.dart',
      '../../../core/theme/water_visual.dart',
      'board_metrics.dart',
    });
    for (final declaration in [
      'class StationCardLayoutCache ',
      'class StationCardLayoutMetrics ',
      'List<StationCardPlacement> _placeStationCards(',
    ]) {
      final owners = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (file) =>
                file.path.endsWith('.dart') &&
                file.readAsStringSync().contains(declaration),
          )
          .map((file) => file.path)
          .toList();
      expect(owners, [owner], reason: declaration);
    }
    for (final forbidden in [
      'Timer(',
      'Future<',
      'BuildContext context,',
      'ValueNotifier<',
      'DateTime.now',
      'Stopwatch(',
    ]) {
      expect(source, isNot(contains(forbidden)));
    }
    final board = File(
      'lib/features/milestones/presentation/water_board_view.dart',
    ).readAsStringSync();
    expect(RegExp(r'StationCardLayoutCache\(').allMatches(board), hasLength(1));
    expect(
      board,
      contains('cardStart == null ? null : StationCardLayoutMetrics()'),
    );
    expect(board, contains('metrics: cardMetrics'));
  });
}
