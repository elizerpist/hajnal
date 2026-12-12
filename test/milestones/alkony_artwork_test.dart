import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hajnal/core/theme/water_visual.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Basic port color matches each Alkony Basic road asset', () async {
    final rgb = WaterVisual.duskBasicTrail
        .toARGB32()
        .toRadixString(16)
        .substring(2);
    for (final name in ['straight', 'curve', 'tee']) {
      final svg = await rootBundle.loadString(
        'assets/artwork/milestones/dusk/legacy/road_$name.svg',
      );
      expect(svg, contains('#$rgb'), reason: name);
    }
  });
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
    expect(old['stations'], hasLength(28));
    expect(old['sprites'], hasLength(41));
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
        final isDetailedStation =
            (path.contains('/props/') || path.contains('/previews/')) &&
            (path.contains('forditott_obszervatorium_') ||
                path.contains('csillagvonat_'));
        final dot = path.lastIndexOf('.');
        final classicExpected = isDetailedStation
            ? '${path.substring(0, dot)}_detail_v4${path.substring(dot)}'
            : path;
        expect(MapArtworkTheme.classic.asset(path), classicExpected);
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
    expect(vectors, hasLength(180));
    expect(
      vectors.where(
        (path) =>
            !path.contains('/composition/') && !path.contains('/materials/'),
      ),
      hasLength(101),
    );
    expect(
      vectors.where((path) => path.contains('/composition/')),
      hasLength(78),
    );
    expect(vectors.where((path) => path.contains('/materials/')), hasLength(1));
    for (final path in vectors) {
      final picture = await vg.loadPicture(
        SvgStringLoader(await rootBundle.loadString(path)),
        null,
      );
      expect(picture.size.isEmpty, isFalse, reason: path);
      picture.picture.dispose();
    }
  });
  test(
    'embedded SVG images contribute painted pixels across the pack',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final vectors = manifest.listAssets().where(
        (path) =>
            path.startsWith('assets/artwork/milestones/dusk/') &&
            path.endsWith('.svg'),
      );
      var tested = 0;
      var original = 0;
      for (final path in vectors) {
        final source = await rootBundle.loadString(path);
        final withoutImages = source.replaceAll(
          RegExp(r'<image\b[^>]*/>', dotAll: true),
          '',
        );
        if (source == withoutImages) continue;
        Future<List<int>> pixels(String svg) async {
          final info = await vg.loadPicture(SvgStringLoader(svg), null);
          final scale =
              160.0 /
              (info.size.width > info.size.height
                  ? info.size.width
                  : info.size.height);
          final width = (info.size.width * scale).ceil();
          final height = (info.size.height * scale).ceil();
          final recorder = ui.PictureRecorder();
          final canvas = ui.Canvas(recorder)..scale(scale);
          canvas.drawPicture(info.picture);
          final picture = recorder.endRecording();
          final image = await picture.toImage(width, height);
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          final result = List<int>.of(bytes);
          image.dispose();
          picture.dispose();
          info.picture.dispose();
          return result;
        }

        final full = await pixels(source);
        final vectorsOnly = await pixels(withoutImages);
        expect(
          full,
          isNot(vectorsOnly),
          reason: 'embedded image must change the rendered pixels: $path',
        );
        tested++;
        if (!path.contains('/composition/')) original++;
      }
      expect(original, 90);
      expect(tested - original, 43);
      expect(tested, 133);
    },
  );
  test('all 54 dusk chooser previews contain visible pixels', () async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final previews = manifest.listAssets().where(
      (path) =>
          path.startsWith('assets/artwork/milestones/dusk/previews/') &&
          path.endsWith('.png'),
    );
    expect(previews, hasLength(54));
    for (final path in previews) {
      final bytes = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      final pixels = (await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!.buffer.asUint8List();
      var visible = false;
      for (var i = 3; i < pixels.length; i += 4) {
        if (pixels[i] != 0) {
          visible = true;
          break;
        }
      }
      expect(visible, isTrue, reason: path);
      frame.image.dispose();
      codec.dispose();
    }
  });
  test(
    'station SVG alpha has no isolated transparent row at internal cell edges',
    () async {
      for (final name in ['holdsteg', 'lookout', 'leghajokikoto']) {
        for (final size in [2, 3]) {
          final path =
              'assets/artwork/milestones/dusk/stations/${name}_${size}x${size}_ground.svg';
          final info = await vg.loadPicture(
            SvgStringLoader(await rootBundle.loadString(path)),
            null,
          );
          final extent = 128 * size;
          final image = await info.picture.toImage(extent, extent);
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          int alpha(int x, int y) => data.getUint8((y * extent + x) * 4 + 3);
          var checked = 0;
          for (var edge = 128; edge < extent; edge += 128) {
            for (var along = 8; along < extent - 8; along++) {
              for (final vertical in [true, false]) {
                int sample(int across) =>
                    vertical ? alpha(across, along) : alpha(along, across);
                if (sample(edge - 1) == 255 && sample(edge + 1) == 255) {
                  expect(
                    sample(edge),
                    255,
                    reason:
                        '$path internal edge=$edge along=$along vertical=$vertical',
                  );
                  checked++;
                }
              }
            }
          }
          expect(checked, greaterThan(50), reason: path);
          image.dispose();
          info.picture.dispose();
        }
      }
    },
  );
  test(
    'embedded painting contributes pixels to the decoded Holdsteg SVG',
    () async {
      final svg = await rootBundle.loadString(
        'assets/artwork/milestones/dusk/stations/holdsteg_3x3_ground.svg',
      );
      final vectorOnly = svg.replaceAll(
        RegExp(r'<image\b[^>]*/>', dotAll: true),
        '',
      );
      expect(vectorOnly, isNot(svg));
      Future<ui.Image> render(String source) async {
        final info = await vg.loadPicture(SvgStringLoader(source), null);
        final image = await info.picture.toImage(384, 384);
        info.picture.dispose();
        return image;
      }

      final full = await render(svg);
      final base = await render(vectorOnly);
      final pixels = (await full.toByteData())!.buffer.asUint8List();
      final withoutImage = (await base.toByteData())!.buffer.asUint8List();
      var changed = 0;
      for (var i = 0; i < pixels.length; i += 4) {
        if (pixels[i] != withoutImage[i] ||
            pixels[i + 1] != withoutImage[i + 1] ||
            pixels[i + 2] != withoutImage[i + 2] ||
            pixels[i + 3] != withoutImage[i + 3]) {
          changed++;
        }
      }
      await Directory('evidence/alkony-ii').create(recursive: true);
      await File('evidence/alkony-ii/holdsteg-svg.png').writeAsBytes(
        (await full.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List(),
      );
      full.dispose();
      base.dispose();
      expect(
        changed,
        greaterThan(1000),
        reason: 'embedded WebP must really render',
      );
    },
  );
}
