import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const forest = 'assets/artwork/milestones/forest/';
  const sea = 'assets/artwork/milestones/sea/';
  const dusk = 'assets/artwork/milestones/dusk/';
  final index =
      jsonDecode(
            File(
              'docs/implementation/merfoldkovek/HAJNAL_ALKONY_V4_ASSET_INDEX.json',
            ).readAsStringSync(),
          )
          as Map;
  final catalog =
      jsonDecode(File('${forest}catalog.json').readAsStringSync()) as Map;

  test(
    'all indexed surfaces resolve from the real original asset path',
    () async {
      final entries = index['paintedSurfaces'] as List;
      expect(entries, hasLength(42));
      final manifest =
          jsonDecode(
                File(
                  '${dusk}materials/composition_map.json',
                ).readAsStringSync(),
              )
              as Map;
      final overlays = manifest['overlays'] as List;
      for (final entry in entries) {
        final source = entry['source'] as String;
        final replacement = entry['replacement'] as String;
        final original = source.startsWith('composition/legacy/')
            ? '$sea${source.substring('composition/legacy/'.length)}'
            : source.startsWith('composition/')
            ? '$forest${source.substring('composition/'.length)}'
            : '$sea${source.substring('legacy/'.length)}';
        final expected = '$dusk$replacement';
        expect(
          MapArtworkTheme.dusk.groundAsset(original),
          expected,
          reason: source,
        );
        if (source.startsWith('composition/')) {
          final relative = source.substring('composition/'.length);
          final overlay = overlays.singleWhere((e) => e['source'] == relative);
          expect(overlay['art'], replacement, reason: source);
        } else {
          expect(
            MapArtworkTheme.dusk.asset(original),
            expected,
            reason: source,
          );
        }
        await rootBundle.load(expected);
      }
    },
  );

  test(
    'both themes resolve station props and previews; dusk resolves nine road previews',
    () async {
      for (final pair in [
        (MapArtworkTheme.classic, 'forest'),
        (MapArtworkTheme.dusk, 'dusk'),
      ]) {
        final theme = pair.$1;
        final root = 'assets/artwork/milestones/${pair.$2}/';
        final overrides = (index['stationOverrides'] as Map)[pair.$2] as Map;
        for (final entry in (overrides['spriteFileById'] as Map).entries) {
          final original =
              (catalog['sprites'] as Map)[entry.key]['file'] as String;
          final actual = theme.asset('$forest$original');
          expect(
            actual,
            '$root${entry.value}',
            reason: '${pair.$2} ${entry.key}',
          );
          await rootBundle.load(actual);
        }
        for (final entry in (overrides['previewById'] as Map).entries) {
          final item = (catalog['stations'] as List).singleWhere(
            (e) => e['id'] == entry.key,
          );
          final id = entry.key as String;
          final size = int.parse(id.substring(id.length - 1));
          final station = id.substring(0, id.length - 4);
          final actual = theme.stationPreview(
            station,
            size,
            '$forest${item['preview']}',
          );
          expect(actual, '$root${entry.value}', reason: '${pair.$2} $id');
          await rootBundle.load(actual!);
        }
      }
      for (final entry in (index['roadPreviewById'] as Map).entries) {
        final item = (catalog['tiles'] as List).singleWhere(
          (e) => e['id'] == entry.key,
        );
        final actual = MapArtworkTheme.dusk.asset('$forest${item['preview']}');
        expect(actual, '$dusk${entry.value}', reason: '${entry.key}');
        await rootBundle.load(actual);
      }
    },
  );

  test(
    'V4 texture and SVGs decode with Flutter and retain artwork dimensions',
    () async {
      final pictures = ForestPictureCatalog(maximumPictures: 64);
      addTearDown(pictures.dispose);
      await pictures.prepareDuskMaterials();
      expect(pictures.duskMaterials!.grass.width, 512);
      expect(pictures.duskMaterials!.grass.height, 512);
      expect(pictures.duskMaterials!.meadowPeriod, const ui.Size(768, 768));
      for (final entry in index['paintedSurfaces'] as List) {
        final path = '$dusk${entry['replacement']}';
        final info = await vg.loadPicture(
          SvgStringLoader(await rootBundle.loadString(path)),
          null,
        );
        final dimensions = (entry['viewBox'] as String)
            .split(' ')
            .map(double.parse)
            .toList();
        expect(info.size, ui.Size(dimensions[2], dimensions[3]), reason: path);
        info.picture.dispose();
      }
      for (final theme in ['forest', 'dusk']) {
        for (final asset
            in ((index['stationOverrides'] as Map)[theme]['spriteFileById']
                    as Map)
                .values) {
          final path = 'assets/artwork/milestones/$theme/$asset';
          final info = await vg.loadPicture(
            SvgStringLoader(await rootBundle.loadString(path)),
            null,
          );
          expect(info.size, const ui.Size(160, 144), reason: path);
          info.picture.dispose();
        }
      }
    },
  );
}
