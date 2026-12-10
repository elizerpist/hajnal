import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('both packs have identical identities and geometry', () async {
    final old =
        jsonDecode(
              await rootBundle.loadString(
                'assets/artwork/milestones/forest/catalog.json',
              ),
            )
            as Map<String, dynamic>;
    final dusk =
        jsonDecode(
              await rootBundle.loadString(
                'assets/artwork/milestones/dusk/catalog.json',
              ),
            )
            as Map<String, dynamic>;
    for (final key in old.keys.where(
      (key) => key != 'assetsRoot' && key != 'palette',
    )) {
      expect(dusk[key], old[key], reason: key);
    }
    expect(old['tiles'], hasLength(9));
    expect(old['stations'], hasLength(22));
    expect(old['sprites'], hasLength(37));
  });
  test(
    'dusk resolves all mounted artwork without changing classic paths',
    () async {
      final dusk =
          jsonDecode(
                await rootBundle.loadString(
                  'assets/artwork/milestones/dusk/catalog.json',
                ),
              )
              as Map<String, dynamic>;
      final paths = <String>{
        for (final item in [
          ...dusk['tiles'] as List,
          ...dusk['stations'] as List,
        ])
          for (final field in ['ground', 'preview'])
            'assets/artwork/milestones/forest/${item[field]}',
        for (final sprite in (dusk['sprites'] as Map).values)
          'assets/artwork/milestones/forest/${sprite['file']}',
        'assets/artwork/milestones/sea/panda.svg',
        'assets/artwork/milestones/sea/garden_cinema_1x1_ground.svg',
        'assets/artwork/milestones/sea/garden_cinema_2x2_ground.svg',
      };
      for (final path in paths) {
        expect(MapArtworkTheme.classic.asset(path), path);
        expect(
          await rootBundle.load(MapArtworkTheme.dusk.asset(path)),
          isNotNull,
          reason: path,
        );
      }
      expect(
        await rootBundle.load(MapArtworkTheme.dusk.waterAsset!),
        isNotNull,
      );
      for (final size in [1, 2]) {
        final path = MapArtworkTheme.dusk.stationPreview(
          'garden_cinema',
          size,
          null,
        );
        expect(path, isNotNull);
        expect(await rootBundle.load(path!), isNotNull);
        expect(
          MapArtworkTheme.classic.stationPreview('garden_cinema', size, null),
          isNull,
        );
      }
    },
  );
  test('dusk vector pack decodes through the production SVG loader', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final vectors = manifest.listAssets().where(
      (path) =>
          path.startsWith('assets/artwork/milestones/dusk/') &&
          path.endsWith('.svg'),
    );
    expect(vectors, hasLength(84));
    for (final path in vectors) {
      final picture = await vg.loadPicture(
        SvgStringLoader(await rootBundle.loadString(path)),
        null,
      );
      expect(picture.size.isEmpty, isFalse, reason: path);
      picture.picture.dispose();
    }
  });
}
