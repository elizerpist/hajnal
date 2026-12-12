import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'support/osveny_fixture.dart';

// Expected additions beyond the original 14×14 footprint, in RNG order.
const _newEdgeCandidates = <String, List<Cell>>{
  '8/1': [Cell(14, 7)],
  '8/2': [Cell(13, 5), Cell(14, 6), Cell(13, 7), Cell(13, 8)],
  '8/3': [
    Cell(12, 3),
    Cell(13, 4),
    Cell(13, 6),
    Cell(12, 7),
    Cell(13, 8),
    Cell(12, 9),
  ],
  '50/1': [Cell(14, 7)],
  '50/2': [Cell(13, 5), Cell(14, 6), Cell(13, 7), Cell(13, 8)],
  '50/3': [Cell(12, 3), Cell(13, 4), Cell(13, 6), Cell(12, 7)],
};

void main() {
  test('ordered candidate parity and warm single-command CPU control', () {
    final directory = Directory('evidence/alkony-iii/lag')
      ..createSync(recursive: true);
    final actual = <String, Object>{};
    final timings = <String, List<int>>{};
    for (final roads in [8, 50]) {
      final state = osvenyStationFixture(roads);
      final stations = [
        for (final s in state.stations.values)
          StationFootprint(s.anchor, s.size, key: s.key),
      ];
      List<Cell> candidates(int size, Cell? preview, {bool reverse = false}) =>
          PathRules.cinemaCandidates(
            reverse ? state.tiles.reversed.toList() : state.tiles,
            stations: stations,
            milestone: auroraWeaver,
            size: size,
            preview: preview,
          );
      for (final size in [1, 2, 3]) {
        final normal = candidates(size, null);
        final preview = normal.firstOrNull;
        for (final blocked in [null, ?preview]) {
          final list = candidates(size, blocked);
          final historical = list.where(
            (c) => c.column + size <= 14 && c.row + size <= 14,
          );
          final newEdge = list.where(
            (c) => c.column + size > 14 || c.row + size > 14,
          );
          actual['$roads/$size/$blocked'] = [
            for (final c in historical) [c.column, c.row],
          ];
          expect(newEdge, orderedEquals(_newEdgeCandidates['$roads/$size']!));
          final order = [
            for (final c in list) c.row * WaterBoard.size + c.column,
          ];
          expect(
            order,
            orderedEquals([...order]..sort()),
            reason: 'complete RNG order',
          );
          expect(
            candidates(size, blocked, reverse: true),
            list,
            reason: 'road input order must not alter RNG candidate order',
          );
        }
      }
      candidates(3, null); // unmeasured warmup
      timings['$roads'] = [];
      for (var i = 0; i < 10; i++) {
        final clock = Stopwatch()..start();
        final result = candidates(3, null);
        timings['$roads']!.add(clock.elapsedMicroseconds);
        expect(result, isNotEmpty);
      }
    }
    final baseline = File('${directory.path}/candidate-parity.json');
    if (Platform.environment['RECORD_ALKONY_III_CANDIDATES'] == '1') {
      baseline.writeAsStringSync(jsonEncode(actual));
    } else {
      expect(
        actual,
        jsonDecode(baseline.readAsStringSync()),
        reason: 'ordered pre-change oracle',
      );
    }
    final label = Platform.environment['ALKONY_III_LABEL'] ?? 'ci-control';
    File('${directory.path}/candidate-$label.json').writeAsStringSync(
      jsonEncode({
        'environment':
            'Ubuntu proot ARM64 Flutter test debug JIT; pure rule CPU, no database/render',
        'samples_us': timings,
      }),
    );
  });
}
