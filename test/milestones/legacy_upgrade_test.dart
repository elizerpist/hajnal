import 'historical_board_fixture.dart';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  test(
    'explicit historical root and compatible layout reopen unchanged, including reflection',
    () async {
      final dir = await Directory.systemTemp.createTemp();
      final file = File('${dir.path}/data.db');
      var db = HajnalDatabase(NativeDatabase(file));
      await installHistoricalRoot(db);
      var store = WaterBoardRepository(db);
      await db.customStatement(
        "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (1,'2026-01-01',1)",
      );
      await db.customStatement(
        "INSERT INTO daily_reflections (period_id,local_date,body) VALUES (1,'2026-01-02','régi reflexió')",
      );
      await store.add(TileType.straight);
      await db.close();
      db = HajnalDatabase(NativeDatabase(file));
      store = WaterBoardRepository(db);
      expect(PathRules.compatible((await store.load()).tiles), isTrue);
      expect(await store.place(5, 6, TileType.straight, 2), PlaceResult.placed);
      await store.add(TileType.curve);
      await db.close();
      db = HajnalDatabase(NativeDatabase(file));
      store = WaterBoardRepository(db);
      final state = await store.load();
      expect(PathRules.compatible(state.tiles), isTrue);
      expect(state.tiles.single.turns, 2);
      expect(state.counts[TileType.curve], 1);
      expect(await store.reclaim(state.tiles), isFalse);
      expect(
        (await db.select(db.dailyReflections).getSingle()).body,
        'régi reflexió',
      );
      await db.close();
      await dir.delete(recursive: true);
    },
  );
  test('changed layout cannot be reclaimed from a stale decision', () async {
    final db = HajnalDatabase(NativeDatabase.memory());
    final store = WaterBoardRepository(db);
    await db.customStatement(
      "INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed) VALUES (6,6,'curve',2,'curve_meadow',0)",
    );
    // This isolated stale-decision test starts from the migration's recovery state.
    await db.customStatement(
      'UPDATE water_game SET legacy_recovery_required=1 WHERE id=1',
    );
    final old = (await store.load()).tiles;
    await db.customStatement(
      "INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed) VALUES (5,6,'tee',1,'tee_glade',0)",
    );
    expect(await store.reclaim(old), isFalse);
    final actual = await store.load();
    expect(actual.tiles, hasLength(2));
    expect(actual.counts.values.every((n) => n == 0), isTrue);
    await db.close();
  });
}
