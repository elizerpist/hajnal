import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'cold preparation includes only the selected scene and its dependencies',
    () async {
      final catalog = await ForestCatalog.load();
      final lookout = catalog.artworks['lookout_1x1']!;
      final castle = catalog.artworks['vampirkastely_3x3']!;
      final assets = forestAssetsFor(catalog, {'lookout_1x1'});
      expect(assets.svg, contains(lookout.ground));
      expect(assets.svg, contains(lookout.actor!.sprite.asset));
      for (final prop in [...lookout.props, ...lookout.shoreSlots]) {
        expect(assets.svg, contains(catalog.sprites[prop.sprite]!.asset));
      }
      expect(assets.svg, isNot(contains(castle.ground)));
      expect(assets.images, isEmpty);

      final cinema = catalog.artworks['garden_cinema_3x3']!;
      final cinemaAssets = forestAssetsFor(catalog, {'garden_cinema_3x3'});
      expect(cinemaAssets.images, contains(cinema.screenSurface!.contentAsset));
      expect(cinemaAssets.svg, contains(cinema.ground));
      expect(cinemaAssets.svg, isNot(contains(castle.ground)));
    },
  );
}
