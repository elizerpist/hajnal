// Futtatás a repó gyökeréből a Flutterhez mellékelt Darttal. A termékkód
// PathRules szabályait használja. A próba nem olvas és nem ír adatbázist.
import 'dart:io';

import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void check(bool value, String message) {
  if (!value) {
    throw StateError(message);
  }
}

void main() {
  const root = StationFootprint(Cell(2, 7), 1, key: 'lookout');
  const castle = StationFootprint(Cell(2, 9), 3, key: 'vampirkastely');
  const roads = [
    WaterTile(3, 7, TileType.straight, 0),
    WaterTile(4, 7, TileType.curve, 3),
  ];
  const stations = [root, castle];
  const end = Cell(4, 8);
  final sites = PathRules.cinemaCandidates(
    roads,
    stations: const [root],
    milestone: vampireCastle,
    size: 3,
  );
  check(sites.contains(castle.anchor), 'A kastély legyen szabályos D=3 cél.');
  final before = PathRules.network(roads, stations: stations);
  check(before.frontier.length == 1 && before.frontier.contains(end),
      'A hálózatnak van egy nyitott vége.');
  check(!before.reachedStationKeys.contains(castle.key), 'A kastély zárt.');
  final allowed = <int>{};
  for (final type in TileType.values) {
    final typed = PathRules.targets(roads, type, stations: stations);
    if (type == TileType.straight) {
      check(typed.isEmpty, 'Az egyenes nem fér a szabad mezőre.');
    }
    for (final entry in typed.entries) {
      check(entry.key == end, 'Minden lerakható irány ugyanarra a mezőre esik.');
      allowed.addAll(entry.value.map((t) => PathRules.mask(type, t)));
    }
  }
  check(allowed.length == 3 && allowed.containsAll([3, 9, 11]),
      'A kanyar két, a T egy tájolásban használható.');
  const extended = [
    ...roads,
    WaterTile(4, 8, TileType.curve, 0),
    WaterTile(3, 8, TileType.straight, 0),
    WaterTile(2, 8, TileType.curve, 2),
  ];
  final after = PathRules.network(extended, stations: stations);
  check(after.reachedStationKeys.contains(castle.key), 'A harmadik út beköti a kastélyt.');
  stdout.writeln('D=3, nyitott mező (4,8), maszkok 3/9/11, harmadik úttal elért kastély.');
}
