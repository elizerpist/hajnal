import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';

import 'support/board_test_helpers.dart';

class _RailBoard implements WaterBoardStore {
  int weaverSize = 1;

  @override
  Future<WaterState> load() async => WaterState(
    {},
    const [],
    stations: {
      'lookout': const StationState('lookout', Cell(2, 7), 1, true),
      'fenyszovo': StationState(
        'fenyszovo',
        const Cell(6, 6),
        weaverSize,
        true,
      ),
    },
    extended: true,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('fullscreen rail reflects the placed weaver size', (
    tester,
  ) async {
    rootBundle.evict(forestCatalogAsset);
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _RailBoard();
    final controller = WaterController(store);
    const capture = Key('v6-snow-rail');
    await tester.pumpWidget(
      RepaintBoundary(
        key: capture,
        child: MaterialApp(
          theme: hajnalTheme(),
          home: WaterPage(controller: controller),
        ),
      ),
    );
    await waitForWaterBoard(tester);
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pump();
    await waitForWaterBoard(tester);
    for (final size in [1, 2, 3]) {
      store.weaverSize = size;
      await controller.refresh();
      await tester.pump();
      await waitForWaterBoard(tester);
      final rail = find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == 'Fényszövő',
      );
      expect(rail, findsOneWidget);
      final images = find.descendant(of: rail, matching: find.byType(Image));
      final stopwatch = Stopwatch()..start();
      while (images.evaluate().isEmpty &&
          stopwatch.elapsed < const Duration(seconds: 15)) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump();
      }
      expect(images, findsOneWidget);
      final image = tester.widget<Image>(images).image;
      expect(image, isA<AssetImage>());
      expect(
        (image as AssetImage).assetName,
        endsWith('/previews/fenyszovo_${size}x$size.png'),
      );
      await tester.runAsync(() => precacheImage(image, tester.element(images)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (Platform.environment.containsKey('V6_SNOW_CAPTURE')) {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(capture),
        );
        final image = (await tester.runAsync(() => boundary.toImage()))!;
        final bytes = (await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.png),
        ))!;
        await tester.runAsync(() async {
          await Directory('evidence/v6-snow').create(recursive: true);
          await File(
            'evidence/v6-snow/sin-$size.png',
          ).writeAsBytes(bytes.buffer.asUint8List());
        });
        image.dispose();
      }
    }
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
