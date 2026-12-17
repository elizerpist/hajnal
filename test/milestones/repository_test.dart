import 'historical_board_fixture.dart';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import '../helpers/daily_slots_fixture.dart';

void main() {
  test(
    'placement and inventory remain atomic under concurrent requests',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db);
      await store.add(TileType.straight);
      final result = await Future.wait([
        store.place(5, 6, TileType.straight, 0),
        store.place(5, 6, TileType.straight, 0),
      ]);
      expect(result.where((r) => r == PlaceResult.placed), hasLength(1));
      final state = await store.load();
      expect(state.tiles, hasLength(1));
      expect(state.counts[TileType.straight], 0);
      await db.close();
    },
  );
  test('two valid branches cannot consume the same last tile', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final store = WaterBoardRepository(db);
    await store.add(TileType.straight);
    await store.place(5, 6, TileType.straight, 0);
    await store.add(TileType.tee);
    await store.place(6, 6, TileType.tee, 0);
    await store.add(TileType.curve);
    final result = await Future.wait([
      store.place(7, 6, TileType.curve, 0),
      store.place(6, 7, TileType.curve, 0),
    ]);
    expect(result.where((r) => r == PlaceResult.placed), hasLength(1));
    expect((await store.load()).counts[TileType.curve], 0);
    await db.close();
  });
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
    removeV25FieldsForLegacyFixture(old);
    old.execute('DROP TABLE water_tiles');
    old.execute('DROP TABLE water_inventory');
    old.execute('DROP TABLE water_game');
    old.execute('DROP TABLE water_milestones');
    old.execute('DROP TABLE water_rewards');
    old.execute('DROP TABLE practice_entries');
    old.execute(
      'ALTER TABLE daily_reflections DROP COLUMN practice_selected_card_id',
    );
    old.execute('ALTER TABLE survival_notes DROP COLUMN title');
    old.execute('ALTER TABLE survival_notes DROP COLUMN published');
    old.execute('ALTER TABLE voice_memos DROP COLUMN display_title');
    old.execute('DROP TABLE reflection_practice_answers');
    old.execute('ALTER TABLE daily_reflections DROP COLUMN title');
    old.execute('PRAGMA user_version=12');
    old.dispose();
    db = HajnalDatabase(NativeDatabase(file));
    expect((await db.select(db.dailyReflections).getSingle()).body, 'régi');
    expect((await WaterBoardRepository(db).load()).tiles, isEmpty);
    await db.close();
    await dir.delete(recursive: true);
  });
  test(
    'invalid legacy layout is only reclaimed once, atomically, retaining reflection',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      final file = File('${dir.path}/data.db');
      var db = HajnalDatabase(NativeDatabase(file));
      var store = WaterBoardRepository(db);
      await db.customStatement(
        "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (1,'2026-01-01',1)",
      );
      await db.customStatement(
        "INSERT INTO daily_reflections (period_id,local_date,body) VALUES (1,'2026-01-02','régi')",
      );
      await db.customStatement(
        "INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed) VALUES (6,6,'curve',2,'curve_meadow',0)",
      );
      await db.customStatement(
        "INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed) VALUES (0,0,'straight',0,'straight_meadow',0), (5,5,'tee',1,'tee_glade',0)",
      );
      await store.add(TileType.curve);
      // Reopen the persisted historical save through the actual v16→17 migration.
      await db.close();
      final legacy = sqlite.sqlite3.open(file.path);
      removeV25FieldsForLegacyFixture(legacy);
      legacy.execute('DROP TABLE practice_entries');
      legacy.execute(
        'ALTER TABLE daily_reflections DROP COLUMN practice_selected_card_id',
      );
      legacy.execute('ALTER TABLE survival_notes DROP COLUMN title');
      legacy.execute('ALTER TABLE survival_notes DROP COLUMN published');
      legacy.execute('ALTER TABLE voice_memos DROP COLUMN display_title');
      legacy.execute('DROP TABLE reflection_practice_answers');
      legacy.execute('ALTER TABLE daily_reflections DROP COLUMN title');
      legacy.execute('PRAGMA user_version=16');
      legacy.dispose();
      db = HajnalDatabase(NativeDatabase(file));
      store = WaterBoardRepository(db);
      final old = await store.load();
      expect(old.legacyRecoveryRequired, isTrue);
      await db.customStatement(
        "CREATE TRIGGER reject_delete BEFORE DELETE ON water_tiles BEGIN SELECT RAISE(ABORT, 'rejected'); END",
      );
      await expectLater(store.reclaim(old.tiles), throwsA(anything));
      expect((await store.load()).counts[TileType.curve], 1);
      expect((await store.load()).tiles, hasLength(3));
      await db.customStatement('DROP TRIGGER reject_delete');
      expect(await store.reclaim(old.tiles), isTrue);
      expect(await store.reclaim(old.tiles), isFalse);
      await db.close();
      db = HajnalDatabase(NativeDatabase(file));
      store = WaterBoardRepository(db);
      expect((await store.load()).counts[TileType.curve], 2);
      expect((await store.load()).counts[TileType.straight], 1);
      expect((await store.load()).counts[TileType.tee], 1);
      expect((await store.load()).tiles, isEmpty);
      expect((await db.select(db.dailyReflections).getSingle()).body, 'régi');
      await db.close();
      await dir.delete(recursive: true);
    },
  );
  test(
    'invalid placement and failed inventory write do not consume stock',
    () async {
      final db = HajnalDatabase(NativeDatabase.memory());
      await installHistoricalRoot(db);
      final store = WaterBoardRepository(db);
      await store.add(TileType.straight);
      expect(
        await store.place(9, 9, TileType.straight, 0),
        PlaceResult.invalid,
      );
      await db.customStatement(
        "CREATE TRIGGER reject_update BEFORE UPDATE ON water_inventory BEGIN SELECT RAISE(ABORT, 'rejected'); END",
      );
      await expectLater(
        store.place(5, 6, TileType.straight, 0),
        throwsA(anything),
      );
      expect((await store.load()).tiles, isEmpty);
      expect((await store.load()).counts[TileType.straight], 1);
      await db.close();
    },
  );
}
