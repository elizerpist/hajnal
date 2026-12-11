import 'historical_board_fixture.dart';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/forest_choice.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

// A connected snake fills the lower half of the world and ends at its edge.
List<WaterTile> denseClosedBoard() => [
  for (var x = 5; x < 13; x++) WaterTile(x, 6, TileType.straight, 0),
  const WaterTile(13, 6, TileType.curve, 3),
  for (var y = 7; y <= 13; y++) ...[
    if (y.isOdd) ...[
      WaterTile(13, y, TileType.curve, 0),
      for (var x = 12; x >= 1; x--) WaterTile(x, y, TileType.straight, 0),
      WaterTile(
        0,
        y,
        y == 13 ? TileType.straight : TileType.curve,
        y == 13 ? 0 : 2,
      ),
    ] else ...[
      WaterTile(0, y, TileType.curve, 1),
      for (var x = 1; x < 13; x++) WaterTile(x, y, TileType.straight, 0),
      WaterTile(13, y, TileType.curve, 3),
    ],
  ],
];

void main() {
  test(
    'closed but spacious board deploys a disconnected fallback without spending tiles',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(
        db,
        choose: (_) => fail('no candidates'),
      );
      await store.load();
      final roads = denseClosedBoard();
      expect(PathRules.compatible(roads, stations: [historicalRoot]), isTrue);
      expect(roads.length, greaterThan(100));
      expect(
        PathRules.cinemaCandidates(roads, size: 2, stations: [historicalRoot]),
        isEmpty,
      );
      for (final t in roads) {
        final choice = ForestChoice.legacy(t.column, t.row, t.type, t.turns);
        await db.customStatement(
          'INSERT INTO water_tiles ("column", "row", type, turns, variant_id, visual_seed) VALUES (?, ?, ?, ?, ?, ?)',
          [
            t.column,
            t.row,
            t.type.name,
            t.turns,
            choice.variantId,
            choice.seed,
          ],
        );
      }
      await store.add(TileType.curve);
      final before = await store.load();
      expect(
        await store.deploy(null, size: 2, expectedRevision: before.revision),
        isNotNull,
      );
      final after = await store.load();
      expect(after.cinema, isNotNull);
      expect(after.reached, isFalse);
      expect(after.tiles.length, before.tiles.length);
      expect(
        after.tiles
            .map((t) => '${t.column},${t.row},${t.type.name},${t.turns}')
            .toSet(),
        before.tiles
            .map((t) => '${t.column},${t.row},${t.type.name},${t.turns}')
            .toSet(),
      );
      expect(after.counts, before.counts);
      expect(after.revision, before.revision + 1);
      await db.close();
    },
  );

  test(
    'non-anchor collision, preview, and all open branches are protected',
    () {
      const anchor = Cell(8, 5);
      expect(
        PathRules.cinemaCandidates([], size: 2, stations: [historicalRoot]),
        contains(anchor),
      );
      final roads = [
        for (var x = 5; x <= 8; x++) WaterTile(x, 6, TileType.straight, 0),
      ];
      expect(PathRules.compatible(roads, stations: [historicalRoot]), isTrue);
      expect(CinemaFootprint(anchor, 2).cells, contains(const Cell(8, 6)));
      expect(roads.map((t) => Cell(t.column, t.row)), isNot(contains(anchor)));
      expect(
        PathRules.cinemaCandidates(roads, size: 2, stations: [historicalRoot]),
        isNot(contains(anchor)),
      );

      final branched = [
        const WaterTile(5, 6, TileType.straight, 0),
        const WaterTile(6, 6, TileType.tee, 0),
      ];
      expect(
        PathRules.compatible(branched, stations: [historicalRoot]),
        isTrue,
      );
      final endpoints = <Cell>{};
      for (final type in TileType.values) {
        endpoints.addAll(
          PathRules.targets(branched, type, stations: [historicalRoot]).keys,
        );
      }
      expect(endpoints.length, greaterThan(1));
      final withoutPreview = PathRules.cinemaCandidates(
        branched,
        size: 2,
        stations: [historicalRoot],
      );
      expect(withoutPreview, isNotEmpty);
      for (final candidate in withoutPreview) {
        expect(
          CinemaFootprint(candidate, 2).cells.intersection(endpoints),
          isEmpty,
        );
      }
      final preview = endpoints.first;
      final withPreview = PathRules.cinemaCandidates(
        branched,
        size: 2,
        preview: preview,
        stations: [historicalRoot],
      );
      for (final candidate in withPreview) {
        expect(CinemaFootprint(candidate, 2).cells, isNot(contains(preview)));
      }
    },
  );

  for (final reached in [false, true]) {
    for (final shown in [false, true]) {
      test(
        'v14 upgrade preserves reached=$reached shown=$shown on reopening',
        () async {
          final dir = await Directory.systemTemp.createTemp();
          final file = File('${dir.path}/old.db');
          final old = sqlite.sqlite3.open(file.path);
          final schema =
              jsonDecode(
                    File(
                      'drift_schemas/drift_schema_v14.json',
                    ).readAsStringSync(),
                  )
                  as Map<String, dynamic>;
          for (final entity in schema['fixed_sql'] as List<dynamic>) {
            for (final sql in entity['sql'] as List<dynamic>) {
              if (sql['dialect'] == 'sqlite') old.execute(sql['sql'] as String);
            }
          }
          old.execute('INSERT INTO lock_settings (id, mode) VALUES (1, 0)');
          old.execute('INSERT INTO water_game (id, revision) VALUES (1, 42)');
          old.execute(
            'INSERT INTO water_inventory (type, count) VALUES (?, ?)',
            ['curve', 7],
          );
          old.execute(
            'INSERT INTO water_milestones (key, "column", "row", reached) VALUES (?, ?, ?, ?)',
            ['garden_cinema', 8, 6, reached ? 1 : 0],
          );
          old.execute('INSERT INTO water_rewards (key, shown) VALUES (?, ?)', [
            'rambo_panda',
            shown ? 1 : 0,
          ]);
          for (final x in reached ? [5, 6, 7] : [5]) {
            old.execute(
              'INSERT INTO water_tiles ("column", "row", type, turns) VALUES (?, 6, ?, 0)',
              [x, 'straight'],
            );
          }
          old.execute('PRAGMA user_version=14');
          old.dispose();
          for (var pass = 0; pass < 2; pass++) {
            final db = HajnalDatabase(NativeDatabase(file));
            final state = await WaterBoardRepository(db).load();
            expect(state.cinema, const Cell(8, 6));
            expect(state.cinemaSize, 1);
            expect(state.reached, reached);
            expect(state.rewardEarned, isTrue);
            expect(state.rewardShown, shown);
            expect(state.tiles.length, reached ? 3 : 1);
            expect(state.counts[TileType.curve], 7);
            expect(state.revision, 42);
            expect(state.perspective, isFalse);
            expect(state.extended, isFalse);
            for (final tile in state.tiles) {
              final expected = ForestChoice.legacy(
                tile.column,
                tile.row,
                tile.type,
                tile.turns,
              );
              expect(
                (tile.variantId, tile.visualSeed, tile.artVersion),
                (expected.variantId, expected.seed, 1),
              );
            }
            await db.close();
          }
          await dir.delete(recursive: true);
        },
      );
    }
  }

  test('reset keeps historic reward while a new cinema is locked', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final index = PathRules.cinemaCandidates(
      [],
      stations: [historicalRoot],
    ).indexOf(const Cell(8, 6));
    expect(index, greaterThanOrEqualTo(0));
    final store = WaterBoardRepository(db, choose: (_) => index);
    expect(await store.deploy(null), const Cell(8, 6));
    for (final x in [5, 6, 7]) {
      await store.add(TileType.straight);
      expect(await store.place(x, 6, TileType.straight, 0), PlaceResult.placed);
    }
    await store.markRewardShown();
    final old = await store.load();
    expect(old.rewardEarned && old.rewardShown && old.reached, isTrue);
    expect(await store.reset(old.revision), isTrue);
    expect(await store.deploy(null), isNull);
    await installHistoricalRoot(db);
    expect(await store.deploy(null), const Cell(8, 6));
    final state = await store.load();
    expect(state.rewardEarned, isTrue);
    expect(state.rewardShown, isTrue);
    expect(state.reached, isFalse);
    expect(state.tiles, isEmpty);
    final controller = WaterController(store);
    await controller.refresh();
    expect(controller.state!.rewardEarned, isTrue);
    expect(controller.canOpenCinema, isFalse);
    controller.dispose();
    await db.close();
  });
}
