import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  test('station artwork gates and rewards agree with the domain registry', () {
    final catalog =
        jsonDecode(
              File(
                'assets/artwork/milestones/forest/catalog.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    final artworks = (catalog['stations'] as List).cast<Map<String, dynamic>>();
    final cards = catalog['stationCards'] as Map<String, dynamic>;
    for (final definition in stationDefinitions.values) {
      final card = cards[definition.key] as Map<String, dynamic>;
      expect(card['label'], definition.label);
      expect(card['fullArt'], definition.rewardAsset);
      expect(card['rewardKey'], definition.rewardKey);
      if (definition.key == 'garden_cinema') continue;
      for (final size in definition.allowedSizes) {
        final art = artworks.singleWhere(
          (entry) => entry['id'] == '${definition.key}_${size}x$size',
        );
        expect(art['size'], size);
        final artworkGates = (art['gates'] as List).map((value) {
          final gate = value as Map<String, dynamic>;
          final cell = gate['cell'] as List;
          return (cell[0], cell[1], 'NESW'.indexOf(gate['side'] as String));
        }).toSet();
        final domainGates =
            StationFootprint(const Cell(0, 0), size, key: definition.key).gates
                .map((gate) => (gate.cell.column, gate.cell.row, gate.side))
                .toSet();
        expect(artworkGates, domainGates, reason: '${definition.key} $size');
      }
    }
  });
  test('D1 root candidates cover both sizes and every legal edge', () {
    for (final size in [1, 2]) {
      final candidates = PathRules.rootCandidates([], size: size);
      expect(candidates.length, size == 1 ? 240 : 210);
      expect(candidates.first, const Cell(0, 0));
      expect(
        candidates.last,
        Cell(WaterBoard.size - 1 - size, WaterBoard.size - size),
      );
    }
    expect(PathRules.targets([], TileType.straight), isEmpty);
  });
  test('D3 graph keeps an alternate approach and all station gates', () {
    const root = StationFootprint(Cell(0, 2), 1, key: 'lookout');
    const cinema = StationFootprint(Cell(3, 2), 1);
    const roads = [
      WaterTile(1, 2, TileType.tee, 0),
      WaterTile(2, 2, TileType.straight, 0),
      WaterTile(1, 3, TileType.curve, 1),
      WaterTile(2, 3, TileType.straight, 0),
      WaterTile(3, 3, TileType.curve, 0),
    ];
    expect(PathRules.geometryValid(roads, stations: [root, cinema]), isTrue);
    final detached = roads.where((t) => t.column != 2 || t.row != 2).toList();
    expect(
      PathRules.network(detached, stations: [root, cinema]).reachedStationKeys,
      contains('garden_cinema'),
    );
    for (final definition in stationDefinitions.values) {
      for (final size in definition.allowedSizes) {
        final footprint = StationFootprint(
          const Cell(5, 5),
          size,
          key: definition.key,
        );
        expect(
          footprint.gates.length,
          definition.role == StationRole.root ? 1 : 4,
        );
        expect(footprint.cells.length, size * size);
      }
    }
  });

  test('D3 every reward station gate conducts for both footprints', () {
    for (final definition in stationDefinitions.values.where(
      (d) => d.role == StationRole.reward,
    )) {
      for (final size in [1, 2]) {
        final station = StationFootprint(
          const Cell(5, 5),
          size,
          key: definition.key,
        );
        for (final gate in station.gates) {
          final end = gate.neighbor;
          final cells = <Cell>[];
          if (gate.side == 2) {
            for (var x = 1; x <= 3; x++) {
              cells.add(Cell(x, 0));
            }
            for (var y = 1; y <= end.row; y++) {
              cells.add(Cell(3, y));
            }
            for (var x = 4; x <= end.column; x++) {
              cells.add(Cell(x, end.row));
            }
          } else {
            for (var x = 1; x <= end.column; x++) {
              cells.add(Cell(x, 0));
            }
            for (var y = 1; y <= end.row; y++) {
              cells.add(Cell(end.column, y));
            }
          }
          int direction(Cell from, Cell to) => to.row < from.row
              ? 0
              : to.column > from.column
              ? 1
              : to.row > from.row
              ? 2
              : 3;
          final roads = <WaterTile>[];
          for (var index = 0; index < cells.length; index++) {
            final cell = cells[index];
            final before = index == 0 ? const Cell(0, 0) : cells[index - 1];
            final after = index + 1 == cells.length
                ? gate.cell
                : cells[index + 1];
            final mask =
                (1 << direction(cell, before)) | (1 << direction(cell, after));
            final choices = [
              for (final type in TileType.values)
                for (var turn = 0; turn < 4; turn++)
                  if (PathRules.mask(type, turn) == mask)
                    WaterTile(cell.column, cell.row, type, turn),
            ];
            roads.add(choices.first);
          }
          final stations = [
            const StationFootprint(Cell(0, 0), 1, key: 'lookout'),
            station,
          ];
          expect(
            PathRules.geometryValid(roads, stations: stations),
            isTrue,
            reason: '${definition.key} $size gate ${gate.side}',
          );
          expect(
            PathRules.network(roads, stations: stations).reachedStationKeys,
            contains(definition.key),
          );
        }
      }
    }
  });

  test('D3 all four stations conduct in one network', () {
    const stations = [
      StationFootprint(Cell(0, 0), 1, key: 'lookout'),
      StationFootprint(Cell(4, 0), 1, key: 'garden_cinema'),
      StationFootprint(Cell(8, 0), 1, key: 'holdsteg'),
      StationFootprint(Cell(12, 0), 1, key: 'fenyszovo'),
    ];
    final roads = [
      for (final x in [1, 2, 3, 5, 6, 7, 9, 10, 11])
        WaterTile(x, 0, TileType.straight, 0),
    ];
    expect(PathRules.geometryValid(roads, stations: stations), isTrue);
    expect(PathRules.network(roads, stations: stations).reachedStationKeys, {
      'lookout',
      'garden_cinema',
      'holdsteg',
      'fenyszovo',
    });
  });

  test('D1 root reconnects only through reciprocal ports', () {
    const valid = [WaterTile(1, 0, TileType.straight, 0)];
    const invalid = [WaterTile(1, 0, TileType.straight, 1)];
    expect(PathRules.rootCandidates(valid), contains(const Cell(0, 0)));
    expect(
      PathRules.rootCandidates(invalid),
      isNot(contains(const Cell(0, 0))),
    );
    final occupied = [
      for (var y = 0; y < WaterBoard.size; y++)
        for (var x = 0; x < WaterBoard.size; x++)
          WaterTile(x, y, TileType.straight, 0),
    ];
    expect(PathRules.rootCandidates(occupied), isEmpty);
  });

  test(
    'D1 empty database requires one persisted root even concurrently',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      var calls = 0;
      final repo = WaterBoardRepository(
        db,
        choose: (count) {
          calls++;
          return count - 1;
        },
      );
      var state = await repo.load();
      expect(state.stations, isEmpty);
      await repo.add(TileType.straight);
      expect(await repo.place(5, 6, TileType.straight, 0), PlaceResult.invalid);
      expect(await repo.deployStation(gardenCinema.key, null), isNull);
      final roots = await Future.wait([
        repo.deployStation('lookout', null, size: 2),
        repo.deployStation('lookout', null, size: 2),
      ]);
      expect(roots, [const Cell(13, 14), const Cell(13, 14)]);
      expect(calls, 1);
      state = await repo.load();
      expect(state.lookout!.size, 2);
      expect(state.revision, 1);
      expect(state.earnedRewards, isEmpty);
    },
  );
  test(
    'D3 detached roads retain identity and reconnect without another reward',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      var pick = PathRules.rootCandidates([]).indexOf(const Cell(4, 6));
      final repo = WaterBoardRepository(db, choose: (_) => pick);
      await repo.deployStation('lookout', null);
      pick = PathRules.cinemaCandidates(
        [],
        milestone: auroraWeaver,
        size: 2,
        stations: [const StationFootprint(Cell(4, 6), 1, key: 'lookout')],
      ).indexOf(const Cell(8, 5));
      expect(pick, greaterThanOrEqualTo(0));
      await repo.deployStation('fenyszovo', null, size: 2);
      for (final x in [5, 6, 7, 10]) {
        await repo.add(TileType.straight);
        expect(
          await repo.place(x, x == 10 ? 5 : 6, TileType.straight, 0),
          PlaceResult.placed,
        );
      }
      await repo.markNamedRewardShown('fenyszovo_aurora');
      var state = await repo.load();
      final removed = state.tiles.singleWhere((t) => t.column == 6);
      final serial = state.placementSerial;
      expect(
        await repo.deletePlaced(
          PlacedSelection.road(removed),
          expectedRevision: state.revision,
        ),
        isTrue,
      );
      state = await repo.load();
      expect(state.tiles.map((t) => t.column), containsAll([5, 7, 10]));
      expect(state.stations['fenyszovo']!.reached, isFalse);
      expect(state.shownRewards, {'fenyszovo_aurora'});
      expect(state.placementSerial, serial);
      expect(await repo.place(6, 6, TileType.straight, 0), PlaceResult.placed);
      state = await repo.load();
      expect(state.stations['fenyszovo']!.reached, isTrue);
      expect(state.earnedRewards, auroraWeaver.rewardKeys.toSet());
      expect(state.shownRewards, {'fenyszovo_aurora'});
      final station = state.stations['fenyszovo']!;
      expect(station.size, 2);
      final removedStation = await Future.wait([
        repo.deletePlaced(
          PlacedSelection.station(station),
          expectedRevision: state.revision,
        ),
        repo.deletePlaced(
          PlacedSelection.station(station),
          expectedRevision: state.revision,
        ),
      ]);
      expect(removedStation.where((result) => result), hasLength(1));
      state = await repo.load();
      expect(state.stations.containsKey('fenyszovo'), isFalse);
      expect(state.earnedRewards, auroraWeaver.rewardKeys.toSet());
      expect(state.shownRewards, {'fenyszovo_aurora'});
      pick = 0;
      expect(await repo.deployStation('fenyszovo', null, size: 2), isNotNull);
      state = await repo.load();
      expect(state.stations['fenyszovo']!.reached, isFalse);
      expect(state.earnedRewards, auroraWeaver.rewardKeys.toSet());
      expect(await repo.reset(state.revision), isTrue);
      state = await repo.load();
      expect(state.stations, isEmpty);
      expect(state.tiles, isEmpty);
      expect(state.counts[TileType.straight], 4);
      expect(state.shownRewards, {'fenyszovo_aurora'});
    },
  );
  test(
    'D4 stale deletion cannot refund replacement and rollback is atomic',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = WaterBoardRepository(db, choose: (_) => 0);
      await repo.deployStation('lookout', null);
      await repo.add(TileType.straight);
      await repo.place(1, 0, TileType.straight, 0);
      var state = await repo.load();
      final old = PlacedSelection.road(state.tiles.single);
      final revision = state.revision;
      expect(await repo.deletePlaced(old, expectedRevision: revision), isTrue);
      expect(await repo.deletePlaced(old, expectedRevision: revision), isFalse);
      await repo.place(1, 0, TileType.straight, 0);
      expect(await repo.deletePlaced(old, expectedRevision: revision), isFalse);
      state = await repo.load();
      await db.customStatement(
        "CREATE TRIGGER reject_refund BEFORE UPDATE ON water_inventory BEGIN SELECT RAISE(ABORT, 'rejected'); END",
      );
      await expectLater(
        repo.deletePlaced(
          PlacedSelection.road(state.tiles.single),
          expectedRevision: state.revision,
        ),
        throwsA(anything),
      );
      expect((await repo.load()).tiles, hasLength(1));
      expect((await repo.load()).revision, state.revision);
      await db.customStatement('DROP TRIGGER reject_refund');
      await repo.setStationCardsVisible(false);
      expect(
        await repo.deletePlaced(
          PlacedSelection.station(state.lookout!),
          expectedRevision: state.revision,
        ),
        isTrue,
      );
      state = await repo.load();
      expect(state.lookout, isNull);
      expect(state.tiles, hasLength(1));
      expect(await repo.place(2, 0, TileType.straight, 0), PlaceResult.invalid);
      expect(await repo.reset(state.revision), isTrue);
      state = await repo.load();
      expect(state.tiles, isEmpty);
      expect(state.stations, isEmpty);
      expect(state.counts[TileType.straight], 1);
      expect(state.showStationCards, isFalse);
    },
  );
}
