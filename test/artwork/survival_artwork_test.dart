import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/artwork/role_svg_loader.dart';
import 'package:hajnal/core/artwork/survival_artwork.dart';
import 'package:hajnal/core/theme/domain/style_definitions.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/theme/survival_visual.dart';

class _ArtworkBundle extends CachingAssetBundle {
  int loads = 0;
  @override
  Future<ByteData> load(String key) {
    loads++;
    return SynchronousFuture(ByteData.sublistView(File(key).readAsBytesSync()));
  }
}

SurvivalArtworkPalette proofPalette(String name) {
  final palettes =
      jsonDecode(
            File('docs/prototypes/panik-v2/palettak.json').readAsStringSync(),
          )
          as Map;
  final colors = Map<String, String>.from(palettes[name] as Map);
  Color read(String role) =>
      Color(int.parse('ff${colors[role]!.substring(1)}', radix: 16));
  return SurvivalArtworkPalette(
    surface: read('surface'),
    mist: read('mist'),
    warm: read('warm'),
    ridge: read('ridge'),
    depth: read('depth'),
    water: read('water'),
    leaf: read('leaf'),
    light: read('light'),
  );
}

void main() {
  test('data-role produces unique valid IDs while retaining stop opacity', () {
    final mapper = SurvivalArtworkColorMapper(proofPalette('zsalyaproba'));
    final loader = SvgRoleAssetLoader('unused.svg', colorMapper: mapper);
    final source =
        '<svg><stop offset="0" stop-color="#F1DDE9" stop-opacity=".72" data-role="mist"/><stop data-role="mist" stop-color="#F1DDE9"/></svg>';
    final result = loader.provideSvg(
      ByteData.sublistView(Uint8List.fromList(utf8.encode(source))),
    );
    final ids = RegExp(
      'id="([^"]+)"',
    ).allMatches(result).map((m) => m[1]!).toList();
    expect(ids.length, 2);
    expect(ids.toSet().length, 2);
    expect(result, contains('stop-opacity=".72"'));
    expect(result, isNot(contains('var(')));
    expect(
      mapper.substitute(ids.first, 'stop', 'stop-color', Colors.red),
      proofPalette('zsalyaproba').mist,
    );
    expect(mapper.substitute(null, 'path', 'fill', Colors.red), Colors.red);
    final same = SvgRoleAssetLoader(
      'unused.svg',
      colorMapper: SurvivalArtworkColorMapper(proofPalette('zsalyaproba')),
    );
    expect(loader.cacheKey(null), same.cacheKey(null));
    expect(
      loader.cacheKey(null),
      isNot(
        SvgRoleAssetLoader(
          'unused.svg',
          colorMapper: SurvivalArtworkColorMapper(proofPalette('hajnal')),
        ).cacheKey(null),
      ),
    );
  });

  test(
    'global style maps the bottom surface to the actual page background',
    () {
      final definitions = StyleDefinitions.defaults();
      final custom = definitions.copyWith(
        palette: {
          ...definitions.palette,
          'background': 0xffe6f4eb,
          'accent': 0xff378968,
        },
      );
      final normal = SurvivalVisual.paletteFor(HajnalStyle(definitions));
      final changed = SurvivalVisual.paletteFor(HajnalStyle(custom));
      expect(normal.surface, HajnalStyle(definitions).color('background'));
      expect(changed.surface, const Color(0xffe6f4eb));
      expect(changed.ridge, isNot(normal.ridge));
      expect(changed, SurvivalVisual.paletteFor(HajnalStyle(custom)));
    },
  );

  for (final paletteName in ['hajnal', 'zsalyaproba']) {
    for (var stage = 0; stage < survivalV2Artworks.length; stage++) {
      testWidgets(
        'stage${stage + 1} $paletteName renders real Flutter SVG and fades to the surface',
        (tester) async {
          final palette = proofPalette(paletteName);
          tester.view.physicalSize = const Size(412, 884);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            MaterialApp(
              home: RepaintBoundary(
                key: const Key('survival-art-capture'),
                child: DefaultAssetBundle(
                  bundle: _ArtworkBundle(),
                  child: ColoredBox(
                    color: palette.surface,
                    child: SurvivalArtwork(stage: stage, palette: palette),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(SvgPicture), findsOneWidget);
          final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
          expect(svg.bytesLoader, isA<SvgRoleAssetLoader>());
          final loader = svg.bytesLoader as SvgRoleAssetLoader;
          expect(loader.assetName, survivalV2Artworks[stage]);
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('survival-art-capture')),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            final rgba = bytes!.buffer.asUint8List();
            int pixel(int x, int y) => (y * 412 + x) * 4;
            for (final x in [0, 100, 206, 411]) {
              final offset = pixel(x, 883);
              expect(
                rgba[offset],
                closeTo((palette.surface.toARGB32() >> 16) & 255, 1),
              );
              expect(
                rgba[offset + 1],
                closeTo((palette.surface.toARGB32() >> 8) & 255, 1),
              );
              expect(
                rgba[offset + 2],
                closeTo(palette.surface.toARGB32() & 255, 1),
              );
            }
            final top = pixel(206, 100);
            final motif = pixel(206, stage >= 4 ? 810 : 600);
            expect(
              rgba.sublist(motif, motif + 3),
              isNot(rgba.sublist(top, top + 3)),
            );
            if (Platform.environment['HAJNAL_P2_ARTWORK_CAPTURE'] == '1') {
              final png = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final directory = Directory('evidence/tulelocsomag-v2/artwork');
              await directory.create(recursive: true);
              await File(
                '${directory.path}/stage-${stage + 1}-$paletteName.png',
              ).writeAsBytes(png!.buffer.asUint8List());
            }
            image.dispose();
          });
        },
      );
    }
  }

  testWidgets(
    'resize and IME keep the cached SVG until its style palette changes',
    (tester) async {
      final bundle = _ArtworkBundle();
      final initial = proofPalette('hajnal');
      Future<void> render(
        Size size,
        double inset,
        SurvivalArtworkPalette palette,
      ) async {
        tester.view.physicalSize = size;
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pumpWidget(
          MaterialApp(
            home: DefaultAssetBundle(
              bundle: bundle,
              child: SurvivalArtwork(stage: 2, palette: palette),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await render(const Size(412, 884), 0, initial);
      expect(bundle.loads, 1);
      final key = tester
          .widget<SvgPicture>(find.byType(SvgPicture))
          .bytesLoader
          .cacheKey(tester.element(find.byType(SvgPicture)));
      for (final inset in [100.0, 280.0, 90.0, 0.0]) {
        await render(const Size(320, 740), inset, proofPalette('hajnal'));
        final next = tester
            .widget<SvgPicture>(find.byType(SvgPicture))
            .bytesLoader
            .cacheKey(tester.element(find.byType(SvgPicture)));
        expect(next, key);
        expect(bundle.loads, 1);
      }
      await render(const Size(320, 740), 0, proofPalette('zsalyaproba'));
      expect(bundle.loads, 2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'writing clips same03 at width scale with a continuous upper edge and no hit test',
    (tester) async {
      final palette = proofPalette('hajnal');
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: DefaultAssetBundle(
            bundle: _ArtworkBundle(),
            child: Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: RepaintBoundary(
                  key: const Key('writing-art-capture'),
                  child: SizedBox(
                    width: 412,
                    height: 312,
                    child: ColoredBox(
                      color: palette.surface,
                      child: SurvivalWritingArtwork(palette: palette),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final picture = tester.widget<SvgPicture>(find.byType(SvgPicture));
      expect(
        (picture.bytesLoader as SvgRoleAssetLoader).assetName,
        survivalV2Artworks[2],
      );
      expect(tester.getSize(find.byType(SvgPicture)), const Size(412, 884));
      await tester.tapAt(
        tester.getTopLeft(find.byKey(const Key('writing-art-capture'))) +
            const Offset(200, 80),
      );
      expect(taps, 1);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('writing-art-capture')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final rgba = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        for (final x in [0, 100, 206, 240, 316, 411]) {
          final at = x * 4;
          expect(
            rgba[at],
            closeTo((palette.surface.toARGB32() >> 16) & 255, 1),
          );
          expect(
            rgba[at + 1],
            closeTo((palette.surface.toARGB32() >> 8) & 255, 1),
          );
          expect(rgba[at + 2], closeTo(palette.surface.toARGB32() & 255, 1));
        }
        if (Platform.environment['HAJNAL_P2_ARTWORK_CAPTURE'] == '1') {
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'evidence/tulelocsomag-v2/artwork/writing-crop-hajnal.png',
          ).writeAsBytes(png!.buffer.asUint8List());
        }
        image.dispose();
      });
    },
  );
}
