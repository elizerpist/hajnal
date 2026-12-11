import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/world_scene.dart';
import 'support/osveny_fixture.dart';

void main() {
  testWidgets(
    'world retains assets beyond the initial viewport and freezes resources',
    (tester) async {
      final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
      final state = osvenyFixture(50);
      final scene = WorldScene(
        state: state,
        catalog: catalog,
        preview: null,
        selection: null,
        selected: TileType.straight,
        initiallyVisible: {
          Cell(state.tiles.first.column, state.tiles.first.row),
        },
        cardAssets: const {},
      );
      final expected = <String>{
        for (final tile in state.tiles)
          if (state.extended && catalog.artworks.containsKey(tile.variantId))
            tile.variantId,
        for (final station in state.stations.values)
          if (catalog.artworks.containsKey(
            '${station.key}_${station.size}x${station.size}',
          ))
            '${station.key}_${station.size}x${station.size}',
      };
      expect(scene.resources.artworks, expected);
      expect(
        () => scene.resources.artworks.add('unexpected'),
        throwsUnsupportedError,
      );
      expect(scene.revision, state.revision);
      expect(
        scene.initialResources.artworks.length,
        lessThan(scene.resources.artworks.length),
      );
      expect(scene.initialResources.artworks, isNotEmpty);
      expect(
        scene.resources.artworks.containsAll(scene.initialResources.artworks),
        isTrue,
      );
    },
  );
}
