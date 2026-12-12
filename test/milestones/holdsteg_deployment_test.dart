import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart' hide WaterTile;
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/forest_choice.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  for (final revisioned in [false, true]) {
    test(
      'edge root zero-exact3 deploys without spending stock, revisioned=$revisioned',
      () async {
        final db = HajnalDatabase(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = WaterBoardRepository(
          db,
          choose: (_) => fail('fallback must be deterministic'),
        );
        await repo.load();
        await db.customStatement(
          'INSERT INTO water_milestones (key,"column","row",size,reached) VALUES (\'lookout\',12,7,1,1)',
        );
        for (var x = 13; x < WaterBoard.size; x++) {
          final choice = ForestChoice.legacy(x, 7, TileType.straight, 0);
          await db.customStatement(
            "INSERT INTO water_tiles (\"column\",\"row\",type,turns,variant_id,visual_seed,art_version) VALUES (?,7,'straight',0,?,?,?)",
            [x, choice.variantId, choice.seed, ForestChoice.artVersion],
          );
        }
        final before = await repo.load();
        final stations = [
          const StationFootprint(Cell(12, 7), 1, key: 'lookout'),
        ];
        expect(
          PathRules.geometryValid(before.tiles, stations: stations),
          isTrue,
        );
        expect(
          PathRules.network(before.tiles, stations: stations).frontier,
          isEmpty,
        );
        expect(
          PathRules.cinemaCandidates(
            before.tiles,
            stations: stations,
            milestone: moonDock,
            size: 3,
          ),
          isEmpty,
        );
        final cell = revisioned
            ? (await repo.deployRevisioned(
                'holdsteg',
                null,
                base: before,
                size: 3,
              )).cell
            : await repo.deployStation('holdsteg', null, size: 3);
        expect(cell, const Cell(0, 0));
        final after = await repo.load();
        expect(after.stations['holdsteg']!.size, 3);
        expect(after.stations['holdsteg']!.reached, isFalse);
        expect(after.earnedRewards, before.earnedRewards);
        expect(after.shownRewards, before.shownRewards);
        expect(after.counts, before.counts);
        List<(int, int, TileType, int, String, int, int)> roadValues(
          List<WaterTile> tiles,
        ) => [
          for (final tile in tiles)
            (
              tile.column,
              tile.row,
              tile.type,
              tile.turns,
              tile.variantId,
              tile.visualSeed,
              tile.artVersion,
            ),
        ]..sort((a, b) => a.$1.compareTo(b.$1));
        expect(before.tiles.map((tile) => tile.column), [13, 14, 15]);
        expect(roadValues(after.tiles), roadValues(before.tiles));
        expect(after.placementSerial, before.placementSerial);
        expect(after.boardSeed, before.boardSeed);
        expect(after.revision, before.revision + 1);
      },
    );
  }
}
