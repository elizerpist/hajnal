import 'historical_board_fixture.dart';
import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test('offline database snapshot restores the full board', () async {
    final dir = await Directory.systemTemp.createTemp();
    final live = File('${dir.path}/live.db');
    final backup = File('${dir.path}/backup.db');
    var db = HajnalDatabase(NativeDatabase(live));
    await installHistoricalRoot(db);
    final anchor = const Cell(8, 5);
    final index = PathRules.cinemaCandidates(
      [],
      size: 2,
      stations: [historicalRoot],
    ).indexOf(anchor);
    final store = WaterBoardRepository(db, choose: (_) => index);
    expect(await store.deploy(null, size: 2), anchor);
    await store.setPerspective(true);
    for (final x in [5, 6, 7, 10]) {
      await store.add(TileType.straight);
      expect(
        await store.place(x, x == 10 ? 5 : 6, TileType.straight, 0),
        PlaceResult.placed,
      );
    }
    await store.markRewardShown();
    final original = await store.load();
    await db.close();
    await live.copy(backup.path);
    db = HajnalDatabase(NativeDatabase(live));
    final changed = WaterBoardRepository(db);
    expect(await changed.reset(original.revision), isTrue);
    await db.close();
    await backup.copy(live.path);
    db = HajnalDatabase(NativeDatabase(live));
    final restored = await WaterBoardRepository(db).load();
    expect(restored.cinema, anchor);
    expect(restored.cinemaSize, 2);
    expect(restored.tiles, hasLength(4));
    expect(restored.reached, isTrue);
    expect(restored.rewardEarned, isTrue);
    expect(restored.rewardShown, isTrue);
    expect(restored.perspective, isTrue);
    expect(restored.revision, original.revision);
    expect(restored.boardSeed, original.boardSeed);
    expect(restored.placementSerial, original.placementSerial);
    expect(restored.extended, original.extended);
    expect(
      restored.tiles
          .map(
            (t) => (
              t.column,
              t.row,
              t.type,
              t.turns,
              t.variantId,
              t.visualSeed,
              t.artVersion,
            ),
          )
          .toList(),
      original.tiles
          .map(
            (t) => (
              t.column,
              t.row,
              t.type,
              t.turns,
              t.variantId,
              t.visualSeed,
              t.artVersion,
            ),
          )
          .toList(),
    );
    await db.close();
    await dir.delete(recursive: true);
  });
  test(
    'large cinema opens four gates, persists through road and resets without losing camera or reward',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final index = PathRules.cinemaCandidates(
        [],
        size: 2,
        stations: [historicalRoot],
      ).indexOf(const Cell(8, 5));
      expect(index, greaterThanOrEqualTo(0));
      final store = WaterBoardRepository(db, choose: (_) => index);
      expect(await store.deploy(null, size: 2), const Cell(8, 5));
      await store.setPerspective(true);
      for (final x in [5, 6, 7]) {
        await store.add(TileType.straight);
        expect(
          await store.place(x, 6, TileType.straight, 0),
          PlaceResult.placed,
        );
      }
      var state = await store.load();
      expect(state.cinemaSize, 2);
      expect(state.reached, isTrue);
      expect(state.rewardEarned, isTrue);
      expect(state.rewardShown, isFalse);
      expect(state.perspective, isTrue);
      expect(
        await store.place(9, 6, TileType.straight, 0),
        PlaceResult.occupied,
      );
      await store.add(TileType.straight);
      expect(
        await store.place(10, 5, TileType.straight, 0),
        PlaceResult.placed,
      );
      state = await store.load();
      expect(
        PathRules.compatible(
          state.tiles,
          cinema: state.cinema,
          cinemaSize: state.cinemaSize,
          stations: [historicalRoot],
        ),
        isTrue,
      );
      await store.markRewardShown();
      expect(await store.reset(state.revision), isTrue);
      state = await store.load();
      expect(state.cinema, isNull);
      expect(state.tiles, isEmpty);
      expect(state.rewardEarned, isTrue);
      expect(state.rewardShown, isTrue);
      expect(state.perspective, isTrue);
      await db.close();
    },
  );
  test(
    'v14 upgrade preserves island, world coordinates, rewards and revision',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      final file = File('${dir.path}/old.db');
      final old = sqlite.sqlite3.open(file.path);
      final schema =
          jsonDecode(
                File('drift_schemas/drift_schema_v14.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
      for (final entity in schema['fixed_sql'] as List<dynamic>) {
        for (final sql in entity['sql'] as List<dynamic>) {
          if (sql['dialect'] == 'sqlite') old.execute(sql['sql'] as String);
        }
      }
      old.execute('INSERT INTO lock_settings (id, mode) VALUES (1, 0)');
      old.execute('INSERT INTO water_game (id, revision) VALUES (1, 7)');
      old.execute(
        'INSERT INTO water_milestones (key, "column", "row", reached) VALUES (\'garden_cinema\', 8, 6, 1)',
      );
      old.execute(
        'INSERT INTO water_rewards (key, shown) VALUES (\'rambo_panda\', 1)',
      );
      old.execute(
        'INSERT INTO water_tiles ("column", "row", type, turns) VALUES (5, 6, \'straight\', 0)',
      );
      old.execute('PRAGMA user_version=14');
      old.dispose();
      for (var i = 0; i < 2; i++) {
        final db = HajnalDatabase(NativeDatabase(file));
        final state = await WaterBoardRepository(db).load();
        expect(state.cinema, const Cell(8, 6));
        expect(state.cinemaSize, 1);
        expect(state.tiles.single.column, 5);
        expect(state.tiles.single.variantId, 'straight_meadow');
        expect(state.tiles.single.visualSeed, 4063738644);
        expect(state.tiles.single.artVersion, 1);
        expect(state.extended, isFalse);
        expect(state.reached, isTrue);
        expect(state.rewardShown, isTrue);
        expect(state.revision, 7);
        expect(state.perspective, isFalse);
        await db.close();
      }
      await dir.delete(recursive: true);
    },
  );
}
