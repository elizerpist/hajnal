import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _LookoutStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {},
    const [],
    stations: {'lookout': const StationState('lookout', Cell(2, 7), 1, true)},
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final fullscreen in [false, true]) {
    testWidgets(
      'weaver 3×3 picker displays the actual preview in fullscreen=$fullscreen',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = WaterController(_LookoutStore());
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: WaterPage(controller: controller),
          ),
        );
        await waitForWaterBoard(tester);
        if (fullscreen) {
          await tester.tap(find.byTooltip('Teljes képernyős térkép'));
          await tester.pumpAndSettle();
        }
        final station = fullscreen
            ? find.byTooltip('Fényszövő')
            : find.widgetWithText(OutlinedButton, 'Fényszövő lerakása');
        await tester.ensureVisible(station);
        await tester.pumpAndSettle();
        await tester.tap(station);
        await tester.pumpAndSettle();
        final size = find.widgetWithText(OutlinedButton, '3×3');
        expect(size, findsOneWidget);
        final image = find.descendant(of: size, matching: find.byType(Image));
        final stopwatch = Stopwatch()..start();
        while (image.evaluate().isEmpty &&
            stopwatch.elapsed < const Duration(seconds: 15)) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        expect(image, findsOneWidget);
        final provider = tester.widget<Image>(image).image;
        expect(provider, isA<AssetImage>());
        expect(
          (provider as AssetImage).assetName,
          'assets/artwork/milestones/forest/previews/fenyszovo_3x3.png',
        );
        await tester.runAsync(
          () => precacheImage(provider, tester.element(image)),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
