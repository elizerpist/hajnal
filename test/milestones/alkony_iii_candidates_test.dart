import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'support/osveny_fixture.dart';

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
          actual['$roads/$size/$blocked'] = [
            for (final c in list) [c.column, c.row],
          ];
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
