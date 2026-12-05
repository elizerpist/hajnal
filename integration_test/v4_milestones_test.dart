import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final size in [1, 2]) {
    testWidgets('V4 $size×$size two stations survive file restore and reset', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final base = await getTemporaryDirectory();
        final dir = await base.createTemp('hajnal-v4-integration-');
        final file = File('${dir.path}/board.sqlite');
        var db = HajnalDatabase(NativeDatabase(file));
        const root = StationFootprint(Cell(4, 6), 1, key: 'lookout');
        var pick = PathRules.rootCandidates([]).indexOf(root.anchor);
        var store = WaterBoardRepository(db, choose: (_) => pick);
        expect(await store.deployStation('lookout', null), root.anchor);
        pick = PathRules.cinemaCandidates(
          [],
          size: 2,
          stations: [root],
        ).indexOf(const Cell(8, 5));
        expect(pick, greaterThanOrEqualTo(0));
        try {
          expect(
            await store.deployStation(gardenCinema.key, null, size: 2),
            const Cell(8, 5),
          );
          for (var x = 5; x <= 7; x++) {
            await store.add(TileType.straight);
            expect(
              await store.place(x, 6, TileType.straight, 0),
              PlaceResult.placed,
            );
          }
          var state = await store.load();
          expect(state.stations[gardenCinema.key]!.reached, isTrue);
          pick = PathRules.cinemaCandidates(
            state.tiles,
            size: size,
            stations: [root, const CinemaFootprint(Cell(8, 5), 2)],
            milestone: moonDock,
          ).indexOf(const Cell(9, 10));
          expect(pick, greaterThanOrEqualTo(0));
          expect(
            await store.deployStation(moonDock.key, null, size: size),
            const Cell(9, 10),
          );
          debugPrint(
            'V4_D3_PROOF size=$size cinema=(8,5) dock=(9,10) chosen-from-valid-candidates',
          );
          for (var y = 7; y <= 9; y++) {
            await store.add(TileType.straight);
            expect(
              await store.place(9, y, TileType.straight, 1),
              PlaceResult.placed,
            );
          }
          state = await store.load();
          expect(state.stations[moonDock.key]!.reached, isTrue);
          expect(
            state.earnedRewards,
            containsAll([gardenCinema.rewardKey, moonDock.rewardKey]),
          );
          await store.markNamedRewardShown(moonDock.rewardKey);
          await store.setTileEngine(true);
          final visual = state.tiles
              .map(
                (t) =>
                    (t.column, t.row, t.variantId, t.visualSeed, t.artVersion),
              )
              .toList();
          await db.close();
          final backup = await file.copy('${dir.path}/restored.sqlite');
          db = HajnalDatabase(NativeDatabase(backup));
          store = WaterBoardRepository(db, choose: (_) => 0);
          state = await store.load();
          expect(
            state.tiles
                .map(
                  (t) => (
                    t.column,
                    t.row,
                    t.variantId,
                    t.visualSeed,
                    t.artVersion,
                  ),
                )
                .toList(),
            visual,
          );
          expect(state.stations.keys.toSet(), {
            'lookout',
            gardenCinema.key,
            moonDock.key,
          });
          expect(state.extended, isTrue);
          expect(state.shownRewards, contains(moonDock.rewardKey));
          final roadCount = state.tiles.length;
          expect(await store.reset(state.revision), isTrue);
          state = await store.load();
          expect(state.tiles, isEmpty);
          expect(state.stations, isEmpty);
          expect(state.counts[TileType.straight], roadCount);
          expect(
            state.earnedRewards,
            containsAll([gardenCinema.rewardKey, moonDock.rewardKey]),
          );
          expect(
            await store.deployStation(moonDock.key, null, size: size),
            isNull,
          );
          expect(await store.deployStation('lookout', null), isNotNull);
          expect(
            await store.deployStation(moonDock.key, null, size: size),
            isNotNull,
          );
          state = await store.load();
          expect(state.stations[moonDock.key]!.reached, isFalse);
        } finally {
          await db.close();
          await dir.delete(recursive: true);
        }
      });
    });
  }
}
