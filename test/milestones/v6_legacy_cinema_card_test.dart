import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

class _LegacyCinema implements WaterBoardStore {
  _LegacyCinema(this.size);
  final int size;
  @override
  Future<WaterState> load() async => WaterState(
    {},
    const [],
    stations: {
      'garden_cinema': StationState(
        'garden_cinema',
        const Cell(6, 6),
        size,
        false,
      ),
    },
    showStationCards: true,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final size in [1, 2]) {
    testWidgets(
      'Basic legacy $size×$size cinema has a visible locked card without the lookout',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final controller = WaterController(_LegacyCinema(size));
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: WaterPage(controller: controller),
          ),
        );
        expect(find.byKey(const Key('water-board-loading')), findsOneWidget);
        final stopwatch = Stopwatch()..start();
        while (find.byKey(const Key('water-board')).evaluate().isEmpty &&
            stopwatch.elapsed < const Duration(seconds: 15)) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        expect(find.byKey(const Key('water-board')), findsOneWidget);
        expect(controller.state!.lookout, isNull);
        expect(controller.state!.extended, isFalse);
        expect(controller.canOpenStation('garden_cinema'), isFalse);
        final card = find.byKey(
          const ValueKey(('station-card', 'garden_cinema')),
        );
        expect(
          card,
          findsOneWidget,
          reason: 'card is on the first board frame',
        );
        final imageFinder = find.descendant(
          of: card,
          matching: find.byType(Image),
        );
        expect(imageFinder, findsOneWidget);
        final image = tester.widget<Image>(imageFinder);
        final stream = image.image.resolve(
          createLocalImageConfiguration(tester.element(imageFinder)),
        );
        var decoded = false;
        final listener = ImageStreamListener((info, _) {
          decoded = true;
          info.dispose();
        });
        stream.addListener(listener);
        final imageDeadline = Stopwatch()..start();
        while (!decoded &&
            imageDeadline.elapsed < const Duration(seconds: 15)) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump();
        }
        stream.removeListener(listener);
        expect(
          decoded,
          isTrue,
          reason: 'the visible card thumbnail decodes independently',
        );
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
