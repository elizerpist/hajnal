import 'historical_board_fixture.dart';
import 'dart:io';
import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test('v13 collision-safe coordinate migration runs exactly once', () async {
    final dir = await Directory.systemTemp.createTemp();
    final file = File('${dir.path}/old.db');
    final old = sqlite.sqlite3.open(file.path);
    final schema =
        jsonDecode(
              File('drift_schemas/drift_schema_v13.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    for (final entity in schema['fixed_sql'] as List<dynamic>) {
      for (final sql in entity['sql'] as List<dynamic>) {
        if (sql['dialect'] == 'sqlite') old.execute(sql['sql'] as String);
      }
    }
    old.execute("INSERT INTO lock_settings (id, mode) VALUES (1, 0)");
    old.execute(
      'INSERT INTO water_tiles ("column","row",type,turns) VALUES (1,3,\'curve\',2),(4,6,\'tee\',1)',
    );
    old.execute('PRAGMA user_version=13');
    old.dispose();
    late HajnalDatabase db;
    for (var attempt = 0; attempt < 2; attempt++) {
      db = HajnalDatabase(NativeDatabase(file));
      final state = await WaterBoardRepository(db).load();
      expect(state.tiles.map((t) => Cell(t.column, t.row)).toSet(), {
        const Cell(4, 6),
        const Cell(7, 9),
      });
      final curve = state.tiles.singleWhere((t) => t.type == TileType.curve);
      final tee = state.tiles.singleWhere((t) => t.type == TileType.tee);
      expect(
        (curve.variantId, curve.visualSeed, curve.artVersion),
        ('curve_meadow', 2643817260, 1),
      );
      expect(
        (tee.variantId, tee.visualSeed, tee.artVersion),
        ('tee_glade', 2168310984, 1),
      );
      expect(state.extended, isFalse);
      await db.close();
    }
    await dir.delete(recursive: true);
  });

  test('deploy and reset preserve inventory and earned rewards', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final store = WaterBoardRepository(db, choose: (_) => 0);
    await store.add(TileType.straight);
    expect(await store.place(5, 6, TileType.straight, 0), PlaceResult.placed);
    final before = await store.load();
    expect(await store.deploy(null), isNotNull);
    final deployed = await store.load();
    expect(deployed.cinema, isNotNull);
    expect(await store.deploy(null), deployed.cinema);
    expect(deployed.counts, before.counts);
    expect(await store.reset(deployed.revision), isTrue);
    expect(await store.reset(deployed.revision), isFalse);
    final after = await store.load();
    expect(after.cinema, isNull);
    expect(after.tiles, isEmpty);
    expect(after.counts[TileType.straight], 1);
    await db.close();
  });
  test(
    'arrival saves reward atomically and reset keeps the earned image',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final chosen = PathRules.cinemaCandidates(
        [],
        stations: [historicalRoot],
      ).indexOf(const Cell(8, 6));
      final store = WaterBoardRepository(db, choose: (_) => chosen);
      expect(await store.deploy(null), const Cell(8, 6));
      for (final x in [5, 6]) {
        await store.add(TileType.straight);
        expect(
          await store.place(x, 6, TileType.straight, 0),
          PlaceResult.placed,
        );
        expect((await store.load()).rewardEarned, isFalse);
      }
      await store.add(TileType.straight);
      expect(await store.place(7, 6, TileType.straight, 0), PlaceResult.placed);
      var state = await store.load();
      expect(state.reached, isTrue);
      expect(state.rewardEarned, isTrue);
      expect(state.rewardShown, isFalse);
      await store.markRewardShown();
      state = await store.load();
      expect(state.rewardShown, isTrue);
      expect(await store.reset(state.revision), isTrue);
      state = await store.load();
      expect(state.rewardEarned, isTrue);
      expect(state.rewardShown, isTrue);
      expect(state.cinema, isNull);
      await db.close();
    },
  );
  test('reset rolls back failed refunds and rejects stale placement', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final store = WaterBoardRepository(db, choose: (_) => 0);
    await store.add(TileType.straight);
    await store.place(5, 6, TileType.straight, 0);
    final state = await store.load();
    await db.customStatement(
      "CREATE TRIGGER reject_reset BEFORE DELETE ON water_tiles BEGIN SELECT RAISE(ABORT, 'rejected'); END",
    );
    await expectLater(store.reset(state.revision), throwsA(anything));
    expect((await store.load()).tiles, hasLength(1));
    expect((await store.load()).counts[TileType.straight], 0);
    await db.customStatement('DROP TRIGGER reject_reset');
    expect(await store.reset(state.revision), isTrue);
    expect(
      await store.place(
        5,
        6,
        TileType.straight,
        0,
        expectedRevision: state.revision,
      ),
      PlaceResult.invalid,
    );
    expect((await store.load()).counts[TileType.straight], 1);
    await db.close();
  });
  test(
    'failed reward insertion rolls back the connecting road and inventory',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final chosen = PathRules.cinemaCandidates(
        [],
        stations: [historicalRoot],
      ).indexOf(const Cell(8, 6));
      final store = WaterBoardRepository(db, choose: (_) => chosen);
      await store.deploy(null);
      for (final x in [5, 6]) {
        await store.add(TileType.straight);
        await store.place(x, 6, TileType.straight, 0);
      }
      await store.add(TileType.straight);
      await db.customStatement(
        "CREATE TRIGGER reject_reward BEFORE INSERT ON water_rewards BEGIN SELECT RAISE(ABORT, 'rejected'); END",
      );
      await expectLater(
        store.place(7, 6, TileType.straight, 0),
        throwsA(anything),
      );
      final state = await store.load();
      expect(state.tiles, hasLength(2));
      expect(state.counts[TileType.straight], 1);
      expect(state.reached, isFalse);
      expect(state.rewardEarned, isFalse);
      await db.close();
    },
  );
  test(
    'concurrent deployment creates one island without spending tiles',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db, choose: (_) => 0);
      await store.add(TileType.curve);
      final results = await Future.wait([
        store.deploy(null),
        store.deploy(null),
      ]);
      expect(results.first, isNotNull);
      expect(results.last, results.first);
      final state = await store.load();
      expect(state.cinema, results.first);
      expect(state.counts[TileType.curve], 1);
      expect(
        (await db
                .customSelect(
                  "SELECT COUNT(*) AS n FROM water_milestones WHERE key='garden_cinema'",
                )
                .getSingle())
            .read<int>('n'),
        1,
      );
      await db.close();
    },
  );
  test(
    'every sorted candidate is selectable with an injected choice',
    () async {
      final candidates = PathRules.cinemaCandidates(
        [],
        stations: [historicalRoot],
      );
      for (var index = 0; index < candidates.length; index++) {
        final db = HajnalDatabase(NativeDatabase.memory());
        await installHistoricalRoot(db);
        final store = WaterBoardRepository(db, choose: (_) => index);
        expect(await store.deploy(null), candidates[index]);
        await db.close();
      }
    },
  );
  test(
    'a deployment from a board before reset cannot land afterwards',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db, choose: (_) => 0);
      final original = await store.load();
      expect(await store.reset(original.revision), isTrue);
      expect(
        await store.deploy(null, expectedRevision: original.revision),
        isNull,
      );
      expect((await store.load()).stations, isEmpty);
      expect((await store.load()).cinema, isNull);
      await db.close();
    },
  );
  test('reference reset refunds the two roads by type', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final store = WaterBoardRepository(db, choose: (_) => 0);
    await store.add(TileType.straight);
    await store.add(TileType.straight);
    expect(await store.place(5, 6, TileType.straight, 0), PlaceResult.placed);
    await store.add(TileType.tee);
    expect(await store.place(6, 6, TileType.tee, 0), PlaceResult.placed);
    await store.add(TileType.curve);
    await store.add(TileType.curve);
    final before = await store.load();
    expect(before.counts, {
      TileType.straight: 1,
      TileType.curve: 2,
      TileType.tee: 0,
    });
    expect(await store.reset(before.revision), isTrue);
    expect((await store.load()).counts, {
      TileType.straight: 2,
      TileType.curve: 2,
      TileType.tee: 1,
    });
    await db.close();
  });
}
