import 'historical_board_fixture.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/data/water_board_repository.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';

void main() {
  for (final size in [1, 2]) {
    for (final perspective in [false, true]) {
      testWidgets('capture V4 $size ${perspective ? '3D' : '2D'}', (
        tester,
      ) async {
        final saveImages = Platform.environment.containsKey('CAPTURE_ERDO_V4');
        await tester.runAsync(() async {
          final font = FontLoader('Roboto')
            ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
          final icons = FontLoader('MaterialIcons')
            ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
          await font.load();
          await icons.load();
        });
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        BuildContext? assetContext;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                assetContext = context;
                return const SizedBox();
              },
            ),
          ),
        );
        await tester.runAsync(() async {
          final catalog = await ForestCatalog.load();
          await prepareForestAssets(assetContext!, catalog);
        });
        final db = HajnalDatabase(NativeDatabase.memory());
        await installHistoricalRoot(db);
        var pick = PathRules.cinemaCandidates(
          [],
          size: 2,
          stations: [historicalRoot],
        ).indexOf(const Cell(8, 5));
        expect(pick, greaterThanOrEqualTo(0));
        final store = WaterBoardRepository(db, choose: (_) => pick);
        expect(
          await store.deployStation(gardenCinema.key, null, size: 2),
          const Cell(8, 5),
        );
        for (var i = 0; i < 7; i++) {
          await store.add(TileType.straight);
        }
        for (var x = 5; x <= 7; x++) {
          expect(
            await store.place(x, 6, TileType.straight, 0),
            PlaceResult.placed,
          );
        }
        final beforeDock = await store.load();
        pick = PathRules.cinemaCandidates(
          beforeDock.tiles,
          size: size,
          stations: [historicalRoot, const CinemaFootprint(Cell(8, 5), 2)],
          milestone: moonDock,
        ).indexOf(const Cell(9, 10));
        expect(pick, greaterThanOrEqualTo(0));
        expect(
          await store.deployStation(moonDock.key, null, size: size),
          const Cell(9, 10),
        );
        for (var y = 7; y <= 8; y++) {
          expect(
            await store.place(9, y, TileType.straight, 1),
            PlaceResult.placed,
          );
        }
        await store.setPerspective(perspective);
        await store.setTileEngine(true);
        final controller = WaterController(store);
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: hajnalTheme(),
              home: WaterPage(controller: controller),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 2)),
        );
        await tester.pumpAndSettle();
        controller.move(3, 2);
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 2)),
        );
        await tester.pumpAndSettle();
        Future<void> capture(String state) async {
          if (!saveImages) return;
          await tester.runAsync(() async {
            final boundary =
                boundaryKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await Directory('evidence').create(recursive: true);
            await File(
              'evidence/v4-${size}x$size-${perspective ? '3d' : '2d'}-$state.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        expect(
          find.bySemanticsLabel('Holdstég jutalomkártya, zárolva'),
          findsOneWidget,
        );
        final card = find.byKey(
          const ValueKey(('station-card-semantics', 'holdsteg')),
        );
        final lockedCardBounds = tester.getRect(card);
        final boardBounds = tester.getRect(
          find.byKey(const Key('water-board')),
        );
        final projection = perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        for (var y = 0; y < size; y++) {
          for (var x = 0; x < size; x++) {
            final polygon = projection
                .cellPolygon(
                  9 + x - controller.origin.column,
                  10 + y - controller.origin.row,
                )
                .map((point) => point * boardBounds.width + boardBounds.topLeft)
                .toList();
            final bounds = (Path()..addPolygon(polygon, true)).getBounds();
            expect(lockedCardBounds.overlaps(bounds), isFalse);
          }
        }
        await capture('locked');
        controller.select(const Cell(9, 9));
        if (controller.turns != 1) controller.rotate();
        expect(controller.canPlace, isTrue);
        await controller.confirm();
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel('Holdstég jutalomkártya, megnyitás'),
          findsOneWidget,
        );
        expect(tester.getRect(card), lockedCardBounds);
        await capture('reached');
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
        await db.close();
      });
    }
  }
}
