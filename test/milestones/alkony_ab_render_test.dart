import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _ArtworkStore implements WaterBoardStore {
  _ArtworkStore(this.perspective);
  bool perspective;
  @override
  Future<void> setPerspective(bool value) async => perspective = value;
  @override
  Future<WaterState> load() async => WaterState(
    {for (final type in TileType.values) type: 4},
    const [
      WaterTile(4, 6, TileType.straight, 0, variantId: 'straight_meadow'),
      WaterTile(5, 6, TileType.straight, 0, variantId: 'straight_meadow'),
    ],
    stations: const {
      'lookout': StationState('lookout', Cell(3, 6), 1, true),
      'leghajokikoto': StationState('leghajokikoto', Cell(6, 4), 3, true),
    },
    perspective: perspective,
    extended: true,
    showStationCards: false,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DelayedWaterBundle extends CachingAssetBundle {
  final pending = Completer<ByteData>();
  bool requested = false;
  @override
  Future<ByteData> load(String key) {
    if (key == MapArtworkTheme.dusk.waterAsset) {
      requested = true;
      return pending.future;
    }
    return rootBundle.load(key);
  }
}

void main() {
  // Production image/template futures outlive a board. Keep their callbacks in
  // one FakeAsync zone across these scenarios, as in the Alkony III app matrix.
  final cases = <(String, WidgetTesterCallback)>[];
  void scenario(String name, WidgetTesterCallback body) =>
      cases.add((name, body));
  for (final perspective in [false, true]) {
    scenario(
      'same fullscreen camera and state for both artwork sets 3D=$perspective',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.runAsync(() async {
          await (FontLoader(
            'Roboto',
          )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
          await (FontLoader('MaterialIcons')
                ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
              .load();
        });
        final controller = WaterController(_ArtworkStore(perspective));
        await controller.refresh();
        final screenBoundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: screenBoundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              home: WaterPage(controller: controller),
            ),
          ),
        );
        await waitForWaterBoard(tester);
        await tester.tap(find.byTooltip('Teljes képernyős térkép'));
        await tester.pump();
        await waitForWaterBoard(tester);
        await tester.pump();
        final original = controller.state;
        final camera = tester
            .widget<WaterBoardView>(find.byType(WaterBoardView))
            .frame!
            .camera;
        Future<void> save(String name) async {
          final evidenceDirectory =
              Platform.environment['ALKONY_EVIDENCE_DIR'] ??
              'evidence/alkony-ab';
          for (var i = 0; i < 400; i++) {
            final images = tester.widgetList<RawImage>(find.byType(RawImage));
            if (images.isNotEmpty &&
                images.every((image) => image.image != null)) {
              break;
            }
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 25)),
            );
            await tester.pump();
          }
          final images = tester.widgetList<RawImage>(find.byType(RawImage));
          expect(images, isNotEmpty);
          expect(
            images.every((image) => image.image != null),
            isTrue,
            reason: 'all visible thumbnail images must finish before capture',
          );
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(screenBoundary),
          );
          if (name == 'alkony') {
            var waterReady = false;
            for (var i = 0; i < 120; i++) {
              final ready = await tester.runAsync(() async {
                final image = await boundary.toImage(pixelRatio: 1);
                final pixels = (await image.toByteData(
                  format: ui.ImageByteFormat.rawRgba,
                ))!;
                final index = (150 * image.width + 290) * 4;
                final result =
                    pixels.getUint8(index) < 100 &&
                    pixels.getUint8(index + 2) > pixels.getUint8(index) + 20;
                image.dispose();
                return result;
              });
              if (ready == true) {
                waterReady = true;
                break;
              }
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 100)),
              );
              await tester.pump();
            }
            expect(
              waterReady,
              isTrue,
              reason:
                  'embedded Alkony water must actually paint before capture',
            );
          }
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await Directory(evidenceDirectory).create(recursive: true);
            await File(
              '$evidenceDirectory/${perspective ? '3d' : '2d'}-$name.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        await save('regi');
        await tester.tap(find.text('Alkony'));
        for (var i = 0; i < 1200; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
          final board = tester.widget<WaterBoardView>(
            find.byType(WaterBoardView),
          );
          if (board.theme == MapArtworkTheme.dusk) break;
        }
        final board = tester.widget<WaterBoardView>(
          find.byType(WaterBoardView),
        );
        expect(
          board.theme,
          MapArtworkTheme.dusk,
          reason:
              'requested=${board.requestedTheme}; texts=${tester.widgetList<Text>(find.byType(Text)).map((w) => w.data).join(' | ')}',
        );
        expect(board.frame!.camera, camera);
        expect(controller.state, same(original));
        await tester.pump();
        await save('alkony');
        await tester.tap(find.text('Régi'));
        for (var i = 0; i < 1200; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
          if (tester
                  .widget<WaterBoardView>(find.byType(WaterBoardView))
                  .theme ==
              MapArtworkTheme.classic) {
            break;
          }
        }
        expect(
          tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme,
          MapArtworkTheme.classic,
        );
        expect(controller.state, same(original));
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
  scenario('a cancelled slow theme request keeps the old visible board', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bundle = _DelayedWaterBundle();
    final controller = WaterController(_ArtworkStore(false));
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        home: DefaultAssetBundle(
          bundle: bundle,
          child: WaterPage(controller: controller),
        ),
      ),
    );
    await waitForWaterBoard(tester);
    await tester.ensureVisible(find.text('Alkony'));
    await tester.tap(find.text('Alkony'));
    for (var i = 0; i < 400 && !bundle.requested; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(bundle.requested, isTrue);
    expect(
      tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme,
      MapArtworkTheme.classic,
    );
    await tester.tap(find.text('Régi'));
    await tester.pump();
    bundle.pending.complete(
      (await tester.runAsync(
        () => rootBundle.load(MapArtworkTheme.dusk.waterAsset!),
      ))!,
    );
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    final board = tester.widget<WaterBoardView>(find.byType(WaterBoardView));
    expect(board.theme, MapArtworkTheme.classic);
    expect(board.requestedTheme, MapArtworkTheme.classic);
    expect(find.byKey(const Key('water-board')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
  scenario('a missing theme asset leaves the old board visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bundle = _DelayedWaterBundle();
    final controller = WaterController(_ArtworkStore(false));
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        home: DefaultAssetBundle(
          bundle: bundle,
          child: WaterPage(controller: controller),
        ),
      ),
    );
    await waitForWaterBoard(tester);
    await tester.ensureVisible(find.text('Alkony'));
    await tester.tap(find.text('Alkony'));
    for (var i = 0; i < 400 && !bundle.requested; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(bundle.requested, isTrue);
    bundle.pending.completeError(StateError('missing water asset'));
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (find
          .textContaining('térképgrafika nem tölthető be')
          .evaluate()
          .isNotEmpty) {
        break;
      }
    }
    final board = tester.widget<WaterBoardView>(find.byType(WaterBoardView));
    expect(board.theme, MapArtworkTheme.classic);
    expect(board.requestedTheme, MapArtworkTheme.classic);
    expect(find.byKey(const Key('water-board')), findsOneWidget);
    expect(
      find.textContaining('térképgrafika nem tölthető be'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
  scenario('dusk survives changing shell and projection', (tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = WaterController(_ArtworkStore(false));
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await waitForWaterBoard(tester);
    await tester.ensureVisible(find.text('Alkony'));
    await tester.tap(find.text('Alkony'));
    for (var i = 0; i < 1200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
      if (tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme ==
          MapArtworkTheme.dusk) {
        break;
      }
    }
    expect(
      tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme,
      MapArtworkTheme.dusk,
    );
    await controller.togglePerspective();
    await tester.pump();
    expect(controller.state!.perspective, isTrue);
    expect(
      tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme,
      MapArtworkTheme.dusk,
    );
    await tester.ensureVisible(find.text('Víztábla  14 × 14'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pump();
    await waitForWaterBoard(tester);
    expect(
      tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme,
      MapArtworkTheme.dusk,
    );
    await tester.ensureVisible(find.byTooltip('Kompakt térkép'));
    await tester.tap(find.byTooltip('Kompakt térkép'));
    await tester.pump();
    await waitForWaterBoard(tester);
    expect(
      tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme,
      MapArtworkTheme.dusk,
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
  testWidgets('Alkony A/B and theme lifecycle: shared async resource zone', (
    tester,
  ) async {
    for (final (name, body) in cases) {
      debugPrint('ALKONY_AB $name');
      await body(tester);
    }
  });
}
