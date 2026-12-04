import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test(
    'placement and inventory remain atomic under concurrent requests',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final store = WaterBoardRepository(db);
      expect((await store.load()).tiles, isEmpty);
      await store.add(TileType.straight);
      final results = await Future.wait([
        store.place(0, 0, TileType.straight, 1),
        store.place(6, 6, TileType.straight, 1),
      ]);
      expect(results.where((x) => x == PlaceResult.placed), hasLength(1));
      expect((await store.load()).counts[TileType.straight], 0);
      await store.add(TileType.curve);
      final second = await Future.wait([
        store.place(6, 0, TileType.curve, 2),
        store.place(6, 0, TileType.curve, 2),
      ]);
      expect(second.where((x) => x == PlaceResult.placed), hasLength(1));
      expect((await store.load()).tiles, hasLength(2));
      await db.close();
    },
  );
  test('v12 migration preserves reflection and starts the board empty', () async {
    final dir = await Directory.systemTemp.createTemp();
    final file = File('${dir.path}/data.db');
    var db = HajnalDatabase(NativeDatabase(file));
    await db.customStatement(
      "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (1,'2026-01-01',1)",
    );
    await db.customStatement(
      "INSERT INTO daily_reflections (period_id,local_date,body) VALUES (1,'2026-01-02','régi')",
    );
    await db.close();
    final old = sqlite.sqlite3.open(file.path);
    old.execute('DROP TABLE water_tiles');
    old.execute('DROP TABLE water_inventory');
    old.execute('PRAGMA user_version=12');
    old.dispose();
    db = HajnalDatabase(NativeDatabase(file));
    expect((await db.select(db.dailyReflections).getSingle()).body, 'régi');
    expect((await WaterBoardRepository(db).load()).tiles, isEmpty);
    await db.close();
    await dir.delete(recursive: true);
  });
  test(
    'saved type, direction and inventory survive reopening; failures do not consume stock',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      final file = File('${dir.path}/data.db');
      var db = HajnalDatabase(NativeDatabase(file));
      var store = WaterBoardRepository(db);
      await store.add(TileType.tee);
      await store.add(TileType.curve);
      expect(await store.place(6, 6, TileType.tee, 3), PlaceResult.placed);
      expect(await store.place(6, 6, TileType.curve, 0), PlaceResult.occupied);
      await db.customStatement(
        "CREATE TRIGGER reject_tile BEFORE UPDATE ON water_inventory WHEN OLD.type = 'curve' BEGIN SELECT RAISE(ABORT, 'rejected'); END",
      );
      await expectLater(
        store.place(0, 0, TileType.curve, 2),
        throwsA(anything),
      );
      await db.close();
      db = HajnalDatabase(NativeDatabase(file));
      store = WaterBoardRepository(db);
      final loaded = await store.load();
      expect(loaded.counts[TileType.curve], 1);
      expect(loaded.tiles.single.column, 6);
      expect(loaded.tiles.single.row, 6);
      expect(loaded.tiles.single.type, TileType.tee);
      expect(loaded.tiles.single.turns, 3);
      await db.close();
      await dir.delete(recursive: true);
    },
  );
  test(
    'full board and out-of-range coordinates cannot consume stock',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      final store = WaterBoardRepository(db);
      for (var row = 0; row < 7; row++) {
        for (var col = 0; col < 7; col++) {
          await store.add(TileType.straight);
          expect(
            await store.place(col, row, TileType.straight, 0),
            PlaceResult.placed,
          );
        }
      }
      await store.add(TileType.straight);
      expect(
        await store.place(0, 0, TileType.straight, 0),
        PlaceResult.occupied,
      );
      await expectLater(
        store.place(7, 0, TileType.straight, 0),
        throwsArgumentError,
      );
      final state = await store.load();
      expect(state.tiles, hasLength(49));
      expect(state.counts[TileType.straight], 1);
      await db.close();
    },
  );
}
