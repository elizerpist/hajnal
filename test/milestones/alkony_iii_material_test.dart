import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

class _BrokenMaterialBundle extends CachingAssetBundle {
  bool fail = true;
  @override
  Future<ByteData> load(String key) {
    if (fail && key.endsWith('coast_rock_v3.webp')) {
      return Future.error(StateError('rock unavailable'));
    }
    return rootBundle.load(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'material failure never publishes a partial layer and can retry',
    () async {
      final bundle = _BrokenMaterialBundle();
      final catalog = ForestPictureCatalog(bundle: bundle);
      addTearDown(catalog.dispose);
      await expectLater(catalog.prepareDuskMaterials(), throwsStateError);
      expect(catalog.duskMaterials, isNull);
      bundle.fail = false;
      await catalog.prepareDuskMaterials();
      expect(catalog.duskMaterials, isNotNull);
    },
  );
  test(
    'all 39 supplied overlays and materials load through the production bundle',
    () async {
      final manifest =
          jsonDecode(
                File(
                  'assets/artwork/milestones/dusk/materials/composition_map.json',
                ).readAsStringSync(),
              )
              as Map;
      final catalog = ForestPictureCatalog(maximumPictures: 64);
      addTearDown(catalog.dispose);
      await catalog.prepareDuskMaterials();
      final material = catalog.duskMaterials!;
      expect(material.grass.width, 512);
      expect(material.meadowPeriod, const Size(768, 768));
      expect(material.rock.width, 576);
      expect(material.basicLand.contains(const Offset(64, 64)), isTrue);
      final overlays = manifest['overlays'] as List;
      expect(overlays, hasLength(39));
      final assets = <String>[];
      for (final entry in overlays) {
        final source = 'assets/artwork/milestones/dusk/${entry['source']}';
        final overlay = 'assets/artwork/milestones/dusk/${entry['art']}';
        expect(MapArtworkTheme.dusk.groundAsset(source), overlay);
        expect(MapArtworkTheme.classic.groundAsset(source), source);
        assets.add(overlay);
        await rootBundle.load(overlay);
      }
      expect(await catalog.prepare(assets), isTrue);
      expect(
        MapArtworkTheme.dusk.stationPreview(
          'lookout',
          1,
          'assets/artwork/milestones/forest/previews/lookout.png',
        ),
        'assets/artwork/milestones/dusk/previews/lookout.png',
      );
    },
  );
}
