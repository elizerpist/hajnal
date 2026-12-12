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
import 'support/osveny_fixture.dart';

void main() {
  testWidgets('fullscreen station panel and road rail show V4 thumbnails', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await (FontLoader(
        'Roboto',
      )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    final controller = WaterController(
      OsvenyMemoryStore(
        WaterState(
          {for (final type in TileType.values) type: 4},
          const [
            WaterTile(4, 6, TileType.straight, 0, variantId: 'straight_meadow'),
          ],
          stations: const {
            'lookout': StationState('lookout', Cell(3, 6), 1, true),
          },
          extended: true,
          showStationCards: false,
        ),
      ),
    );
    await controller.refresh();
    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: WaterPage(controller: controller),
        ),
      ),
    );
    await waitForWaterBoard(tester);
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pump();
    await waitForWaterBoard(tester, complete: true);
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

    Set<String> visibleAssets() => tester
        .widgetList<Image>(find.byType(Image))
        .map((image) => image.image)
        .whereType<AssetImage>()
        .map((asset) => asset.assetName)
        .toSet();
    Future<void> waitAssets(Set<String> names) async {
      for (var i = 0; i < 200; i++) {
        final raw = tester.widgetList<RawImage>(find.byType(RawImage));
        if (visibleAssets().containsAll(names) &&
            raw.isNotEmpty &&
            raw.every((r) => r.image != null)) {
          break;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      expect(visibleAssets(), containsAll(names));
      expect(
        tester
            .widgetList<RawImage>(find.byType(RawImage))
            .every((r) => r.image != null),
        isTrue,
      );
    }

    for (final theme in [MapArtworkTheme.dusk, MapArtworkTheme.classic]) {
      if (theme == MapArtworkTheme.classic) {
        await tester.tap(find.text('Régi'));
        for (var i = 0; i < 1200; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
          if (tester
                  .widget<WaterBoardView>(find.byType(WaterBoardView))
                  .theme ==
              theme) {
            break;
          }
        }
        expect(
          tester.widget<WaterBoardView>(find.byType(WaterBoardView)).theme,
          theme,
        );
      }
      final root =
          'assets/artwork/milestones/${theme == MapArtworkTheme.dusk ? 'dusk' : 'forest'}/previews/';
      await waitAssets({
        for (final id in ['straight_meadow', 'curve_meadow', 'tee_glade'])
          '$root$id${theme == MapArtworkTheme.dusk ? '_detail_v4' : ''}.png',
      });
      for (final (label, key) in [
        ('Fordított Obszervatórium', 'forditott_obszervatorium'),
        ('Csillagvonat', 'csillagvonat'),
      ]) {
        final control = find.byTooltip(label);
        final button = find
            .ancestor(of: control, matching: find.byType(IconButton))
            .first;
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        for (var i = 0; i < 400; i++) {
          if (tester.widget<IconButton>(button).onPressed != null) break;
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        expect(
          tester.widget<IconButton>(button).onPressed,
          isNotNull,
          reason:
              'control $label remains disabled: incompatible=${controller.incompatible}, lookout=${controller.state?.lookout}',
        );
        await tester.tap(button);
        await tester.pumpAndSettle();
        await waitAssets({
          for (final n in [1, 2, 3]) '$root${key}_${n}x${n}_detail_v4.png',
        });
        expect(find.text('1×1'), findsWidgets);
        expect(find.text('2×2'), findsWidgets);
        expect(find.text('3×3'), findsWidgets);
        if (Platform.environment['ALKONY_V4_VISUAL_PHASE'] != null) {
          await tester.runAsync(() async {
            final image =
                await (boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary)
                    .toImage();
            final data = (await image.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            final file = File(
              'evidence/alkony-v4/after/card-$key-${theme.name}.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(data.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.tap(button);
        await tester.pumpAndSettle();
      }
    }
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
