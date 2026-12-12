import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';

import 'support/board_test_helpers.dart';

const _stationNames = <String, String>{
  'lookout': 'Kilátó',
  'garden_cinema': 'Kertmozi',
  'holdsteg': 'Holdstég',
  'fenyszovo': 'Fényszövő',
  'vampirkastely': 'Vámpírkastély',
  'leghajokikoto': 'Léghajókikötő',
  'viharkertesz': 'Viharkertész',
  'kockavolgy': 'Kockavölgy',
  'forditott_obszervatorium': 'Fordított Obszervatórium',
  'csillagvonat': 'Csillagvonat',
};

class _RecordingBoard implements MultiStationWaterBoardStore {
  final stations = <String, StationState>{};
  final calls = <(String, int)>[];
  int revision = 0;

  @override
  Future<WaterState> load() async =>
      WaterState({}, [], stations: stations, revision: revision);

  @override
  Future<Cell?> deployStation(
    String stationKey,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  }) async {
    calls.add((stationKey, size));
    final anchor = stationKey == 'lookout'
        ? const Cell(2, 7)
        : const Cell(8, 8);
    stations[stationKey] = StationState(
      stationKey,
      anchor,
      size,
      stationKey == 'lookout',
    );
    revision++;
    return anchor;
  }

  @override
  Future<StationDeploymentResult> deployStationResult(
    String key,
    Cell? preview, {
    int? expectedRevision,
    int size = 1,
    TileType? previewType,
    int? previewTurns,
  }) async {
    final cell = await deployStation(
      key,
      preview,
      expectedRevision: expectedRevision,
      size: size,
      previewType: previewType,
      previewTurns: previewTurns,
    );
    return StationDeploymentResult(
      true,
      expectedRevision ?? revision - 1,
      await load(),
      cell: cell,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Finder _stationButton(String name, bool fullscreen, {bool placed = false}) =>
    fullscreen
    ? find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == name,
      )
    : find.widgetWithText(
        OutlinedButton,
        '$name ${placed ? 'mutatása' : 'lerakása'}',
      );

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await waitForWaterBoard(tester);
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  if (finder.hitTestable().evaluate().isEmpty) {
    final terminal = find.byTooltip('Diagnosztikai terminál');
    final targetRect = tester.getRect(finder);
    final terminalRect = terminal.evaluate().isEmpty
        ? null
        : tester.getRect(terminal);
    fail('Blocked control $finder, target=$targetRect, terminal=$terminalRect');
  }
  await tester.tap(finder);
  await tester.pumpAndSettle();
  await waitForWaterBoard(tester);
}

void main() {
  for (final (screen, scale) in [
    (const Size(412, 892), 1.0),
    (const Size(320, 740), 2.0),
  ]) {
    testWidgets(
      'station controls in both shells at $screen, text scale $scale',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = screen;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final store = _RecordingBoard();
        final controller = WaterController(store);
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
        expect(controller.state!.stations, isEmpty);

        for (final fullscreen in [false, true]) {
          if (fullscreen) {
            store.stations.clear();
            await controller.refresh();
            await tester.pumpAndSettle();
            await _tapVisible(
              tester,
              find.byTooltip('Teljes képernyős térkép'),
            );
          }
          for (final entry in _stationNames.entries) {
            final finder = _stationButton(entry.value, fullscreen);
            expect(finder, findsOneWidget, reason: entry.key);
            final enabled = fullscreen
                ? tester.widget<IconButton>(finder).onPressed != null
                : tester.widget<OutlinedButton>(finder).onPressed != null;
            expect(
              enabled,
              entry.key == 'lookout',
              reason: '${entry.key}: empty board',
            );
          }

          for (final entry in _stationNames.entries) {
            if (entry.key != 'lookout' &&
                !store.stations.containsKey('lookout')) {
              store.stations['lookout'] = const StationState(
                'lookout',
                Cell(2, 7),
                1,
                true,
              );
              await controller.refresh();
              await tester.pumpAndSettle();
            }
            for (final size in [1, 2, 3]) {
              await _tapVisible(
                tester,
                _stationButton(entry.value, fullscreen),
              );
              for (final option in [1, 2, 3]) {
                final button = find.widgetWithText(
                  OutlinedButton,
                  '$option×$option',
                );
                expect(
                  button,
                  findsOneWidget,
                  reason: '${entry.key}, $fullscreen',
                );
                expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
              }
              final before = store.calls.length;
              await _tapVisible(
                tester,
                find.widgetWithText(OutlinedButton, '$size×$size'),
              );
              expect(store.calls.length, before + 1);
              expect(store.calls.last, (entry.key, size));
              expect(controller.state!.stations[entry.key]!.size, size);
              expect(
                tester.takeException(),
                isNull,
                reason: '${entry.key} $size, $fullscreen',
              );
              store.stations.remove(entry.key);
              await controller.refresh();
              await tester.pumpAndSettle();
            }
          }
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }

  for (final fullscreen in [false, true]) {
    testWidgets(
      'existing lookout focuses its entrance at 2x in fullscreen=$fullscreen',
      (tester) async {
        rootBundle.evict(forestCatalogAsset);
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final store = _RecordingBoard()
          ..stations['lookout'] = const StationState(
            'lookout',
            Cell(8, 8),
            3,
            true,
          );
        final controller = WaterController(store);
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: WaterPage(controller: controller),
          ),
        );
        await waitForWaterBoard(tester);
        if (fullscreen) {
          await _tapVisible(tester, find.byTooltip('Teljes képernyős térkép'));
        }
        await _tapVisible(tester, find.byTooltip('Nagyítás'));
        await _tapVisible(tester, find.byTooltip('Nagyítás'));
        expect(controller.zoom, 2);
        controller.move(-100, -100);
        await tester.pumpAndSettle();
        await _tapVisible(
          tester,
          _stationButton('Kilátó', fullscreen, placed: true),
        );
        expect(controller.zoom, 2);
        expect(store.calls, isEmpty);
        final camera = tester
            .widget<WaterBoardView>(find.byType(WaterBoardView))
            .frame!
            .camera;
        expect(
          camera.tryUnproject(camera.project(const Offset(11.5, 8.5))),
          isNotNull,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
