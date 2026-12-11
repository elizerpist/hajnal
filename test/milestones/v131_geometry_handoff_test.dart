import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/presentation/forest_geometry.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';

void main() {
  final catalog = ForestCatalog.fromJson(
    jsonDecode(
          File(
            'assets/artwork/milestones/forest/catalog.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>,
  );
  for (final change in ['target', 'rotation', 'revision', 'catalog']) {
    test('promotion rejects superseded $change', () {
      final state = WaterState(
        {},
        const [
          WaterTile(
            3,
            2,
            TileType.straight,
            0,
            variantId: 'straight_meadow',
            visualSeed: 1,
          ),
        ],
        extended: true,
        boardSeed: 466,
        revision: 42,
      );
      final cache = ForestBlockCache();
      final pieces = [
        const ForestPiece(Cell(3, 2), 'straight_meadow', seed: 1),
      ];
      final occupied = {const Cell(3, 2)};
      cache.resolve(
        catalog,
        pieces,
        occupied: occupied,
        persistentIdentity: state,
      );
      final first = cache.resolve(
        catalog,
        pieces,
        occupied: occupied,
        persistentIdentity: state,
        preview: const ForestPiece(Cell(4, 2), 'straight_meadow', seed: 9),
      );
      final latest = change == 'target' || change == 'rotation'
          ? cache.resolve(
              catalog,
              pieces,
              occupied: occupied,
              persistentIdentity: state,
              preview: ForestPiece(
                change == 'target' ? const Cell(3, 3) : const Cell(4, 2),
                'straight_meadow',
                turns: change == 'rotation' ? 1 : 0,
                seed: 9,
              ),
            )
          : first;
      final committed = state.copyWith(
        tiles: [
          ...state.tiles,
          const WaterTile(
            4,
            2,
            TileType.straight,
            0,
            variantId: 'straight_meadow',
            visualSeed: 9,
          ),
        ],
        revision: change == 'revision' ? 44 : 43,
      );
      final nextCatalog = change == 'catalog'
          ? ForestCatalog.fromJson(
              jsonDecode(
                    File(
                      'assets/artwork/milestones/forest/catalog.json',
                    ).readAsStringSync(),
                  )
                  as Map<String, dynamic>,
            )
          : catalog;
      final next = cache.resolve(
        nextCatalog,
        [...pieces, const ForestPiece(Cell(4, 2), 'straight_meadow', seed: 9)],
        occupied: {...occupied, const Cell(4, 2)},
        persistentIdentity: committed,
      );
      expect(
        identical(next.fragmentSceneIdentity, latest.fragmentSceneIdentity),
        isFalse,
      );
      expect(
        next.pieces.any((p) => p.cell == const Cell(4, 2) && p.turns == 0),
        isTrue,
      );
      expect(next.pieces.any((p) => p.cell == const Cell(3, 3)), isFalse);
    });
  }
}
