// Run only from the original aa10bb3 checkout, with HAJNAL_V18_FIXTURE_PATH
// pointing to a fresh synthetic destination. This is not a user database.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  test('generate populated synthetic save with original v18 application', () async {
    final path = Platform.environment['HAJNAL_V18_FIXTURE_PATH'];
    expect(path, isNotNull);
    final file = File(path!);
    expect(await file.exists(), isFalse, reason: 'never overwrite a save');
    final db = HajnalDatabase(NativeDatabase(file));
    expect(db.schemaVersion, 18);
    var pick = PathRules.rootCandidates([]).indexOf(const Cell(4, 6));
    expect(pick, greaterThanOrEqualTo(0));
    final repo = WaterBoardRepository(db, choose: (_) => pick);
    expect(await repo.deployStation('lookout', null), const Cell(4, 6));
    pick = PathRules.cinemaCandidates(
      [],
      milestone: auroraWeaver,
      size: 2,
      stations: [const StationFootprint(Cell(4, 6), 1, key: 'lookout')],
    ).indexOf(const Cell(8, 5));
    expect(pick, greaterThanOrEqualTo(0));
    expect(
      await repo.deployStation('fenyszovo', null, size: 2),
      const Cell(8, 5),
    );
    for (final x in [5, 6, 7, 10]) {
      await repo.add(TileType.straight);
      expect(
        await repo.place(x, x == 10 ? 5 : 6, TileType.straight, 0),
        PlaceResult.placed,
      );
    }
    await repo.add(TileType.curve);
    await repo.add(TileType.tee);
    await repo.markNamedRewardShown('fenyszovo_aurora');
    await db.customStatement(
      "UPDATE water_game SET board_seed=466,show_station_cards=0,perspective=1 WHERE id=1",
    );
    await db.customStatement(
      "INSERT INTO recovery_periods (id,start_local_date,created_at_utc) VALUES (7,'2001-01-02',946684800)",
    );
    await db.customStatement(
      "INSERT INTO sponsor_topics (id,title,created_at_utc,updated_at_utc,discussed_at_utc,discussed_period_id) VALUES (9,'SYNTHETIC TEST ONLY',946684800,946684800,946684800,7)",
    );
    final state = await repo.load();
    expect(state.stations, hasLength(2));
    expect(state.stations['fenyszovo']!.reached, isTrue);
    expect(state.shownRewards, contains('fenyszovo_aurora'));
    expect(state.tiles, hasLength(4));
    expect(
      (await db.customSelect('PRAGMA user_version').getSingle())
          .data
          .values
          .single,
      18,
    );
    await db.close();
  });
}
