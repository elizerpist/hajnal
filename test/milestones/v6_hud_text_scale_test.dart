import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _RootBoard implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 1},
    [],
    stations: const {'lookout': StationState('lookout', Cell(4, 6), 1, true)},
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

double _paintedTextHeight(WidgetTester tester, String label) {
  final rich = find.descendant(
    of: find.text(label),
    matching: find.byType(RichText),
  );
  final paragraph = tester.renderObject<RenderParagraph>(rich);
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: label.length),
  );
  expect(boxes, isNotEmpty);
  return MatrixUtils.transformRect(
    paragraph.getTransformTo(null),
    boxes.first.toRect(),
  ).height;
}

void main() {
  testWidgets('fullscreen action labels retain large user text', (
    tester,
  ) async {
    final measured = <double, Map<String, double>>{};
    for (final scale in [1.0, 2.0]) {
      rootBundle.evict(forestCatalogAsset);
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = WaterController(_RootBoard());
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: WaterPage(controller: controller),
        ),
      );
      await waitForWaterBoard(tester);
      await tester.tap(find.byTooltip('Teljes képernyős térkép'));
      await tester.pump();
      await waitForWaterBoard(tester);
      controller.selectPlaced(const Cell(4, 6));
      await tester.pump();
      final closeHeight = _paintedTextHeight(tester, 'Bezárás');
      controller.closeSelection();
      await tester.pump();
      final board = find.byType(WaterBoardView);
      final frame = tester.widget<WaterBoardView>(board).frame!;
      await tester.tapAt(
        tester.getTopLeft(board) + frame.camera.project(const Offset(5.5, 6.5)),
      );
      await tester.pump();
      final rotateHeight = _paintedTextHeight(tester, 'Forgatás');
      measured[scale] = {'Bezárás': closeHeight, 'Forgatás': rotateHeight};
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    }
    for (final label in ['Bezárás', 'Forgatás']) {
      final small = measured[1.0]![label]!;
      final large = measured[2.0]![label]!;
      debugPrint(
        '$label physical text height: normal=$small, scale2=$large, ratio=${large / small}',
      );
      expect(
        large / small,
        greaterThanOrEqualTo(1.7),
        reason: 'large user text must remain substantially enlarged',
      );
    }
  });
}
