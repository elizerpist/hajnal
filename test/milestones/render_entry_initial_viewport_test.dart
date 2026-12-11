import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_world_preparer.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/world_scene.dart';
import 'support/osveny_fixture.dart';

class GatedBundle extends CachingAssetBundle {
  GatedBundle(this.blocked);
  final String blocked;
  final started = Completer<void>();
  final release = Completer<void>();
  @override
  Future<ByteData> load(String key) async {
    if (key == blocked) {
      started.complete();
      await release.future;
    }
    return rootBundle.load(key);
  }
}

void main() {
  testWidgets(
    'initial viewport is usable while a remote world asset is pending',
    (tester) async {
      await tester.runAsync(() async {
        final catalog = await ForestCatalog.load();
        final state = osvenyFixture(50);
        final world = WorldScene(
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
        final initial = {
          for (final id in world.initialResources.artworks)
            catalog.artworks[id]!.ground,
        };
        final remote = world.resources.artworks
            .map((id) => catalog.artworks[id]!.ground)
            .firstWhere((asset) => !initial.contains(asset));
        final bundle = GatedBundle(remote);
        final pictures = ForestPictureCatalog(
          bundle: bundle,
          maximumPictures: 128,
        );
        final owner = ForestWorldPreparer();
        final usable = Completer<void>();
        final result = owner.prepare(
          key: 'revision',
          catalog: catalog,
          scene: world.resources,
          initialScene: world.initialResources,
          pictures: pictures,
          theme: MapArtworkTheme.classic,
          scheduled: true,
          current: () => true,
          onUsable: (_) async {
            usable.complete();
          },
        );
        await usable.future;
        await bundle.started.future;
        expect(bundle.release.isCompleted, isFalse);
        expect(world.initialResources.artworks, isNotEmpty);
        bundle.release.complete();
        expect(await result, isNotNull);
        pictures.dispose();
      });
    },
  );
}
