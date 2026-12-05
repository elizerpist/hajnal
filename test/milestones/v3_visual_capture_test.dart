import 'historical_board_fixture.dart';
import 'dart:io';
import 'dart:math' as math;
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
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';

void main() {
  for (final size in [1, 2]) {
    for (final perspective in [false, true]) {
      testWidgets('capture and interact $size ${perspective ? '3D' : '2D'}', (
        tester,
      ) async {
        if (!Platform.environment.containsKey('CAPTURE_VIZ')) return;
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
        final db = HajnalDatabase(NativeDatabase.memory());
        await installHistoricalRoot(db);
        final anchor = size == 1 ? const Cell(8, 6) : const Cell(8, 5);
        final choice = PathRules.cinemaCandidates(
          [],
          size: size,
          stations: [historicalRoot],
        ).indexOf(anchor);
        expect(choice, greaterThanOrEqualTo(0));
        final store = WaterBoardRepository(db, choose: (_) => choice);
        await store.deploy(null, size: size);
        await store.setPerspective(perspective);
        for (var i = 0; i < 4; i++) {
          await store.add(TileType.straight);
        }
        await store.add(TileType.curve);
        await store.add(TileType.tee);
        for (final x in [5, 6]) {
          expect(
            await store.place(x, 6, TileType.straight, 0),
            PlaceResult.placed,
          );
        }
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
        controller.move(1, 0);
        controller.select(const Cell(7, 6));
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 1)),
        );
        await tester.pump();
        Future<Uint8List> capture(String state) async {
          return (await tester.runAsync(() async {
            final boundary =
                boundaryKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final raw = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            await Directory('evidence').create(recursive: true);
            await File(
              'evidence/v3-${size}x$size-${perspective ? '3d' : '2d'}-$state.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
            return raw!.buffer.asUint8List();
          }))!;
        }

        expect(
          find.bySemanticsLabel('Kertmozi, a kép zárolva'),
          findsOneWidget,
        );
        expect(find.text('Még 1 lapka kell a kertmozihoz.'), findsOneWidget);
        final locked = await capture('locked');
        await controller.confirm();
        await tester.pumpAndSettle();
        expect((await store.load()).rewardShown, isFalse);
        expect(find.byTooltip('Vissza'), findsNothing);
        expect(
          find.text('Megérkeztél. Koppints a mozi vásznára.'),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel('Kertmozi, Rambópanda megnyitása'),
          findsOneWidget,
        );
        final reached = await capture('reached');
        final board = tester.getRect(find.byKey(const Key('water-board')));
        final projection = perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        final screenAnchor = size == 1
            ? const Offset(4 / 7, 3 / 7)
            : const Offset(4 / 7, 2 / 7);
        final pin = size == 1 ? const Offset(64, 64) : const Offset(141, 123);
        var grey = 0;
        var colorful = 0;
        for (var y = 0; y < 5; y++) {
          for (var x = 0; x < 8; x++) {
            final point = size == 1
                ? Offset(40 + x * 6.0, 25 + y * 4.0)
                : Offset(100 + x * 11.0, 57 + y * 7.0);
            final local = perspective
                ? projection.uprightPoint(screenAnchor, pin, point, board.width)
                : (screenAnchor * 7 + point / 128) * (board.width / 7);
            final pixel = board.topLeft + local;
            final index = (pixel.dy.floor() * 412 + pixel.dx.floor()) * 4;
            int spread(Uint8List bytes) =>
                math.max(
                  bytes[index],
                  math.max(bytes[index + 1], bytes[index + 2]),
                ) -
                math.min(
                  bytes[index],
                  math.min(bytes[index + 1], bytes[index + 2]),
                );
            if (spread(locked) <= 3) grey++;
            if (spread(reached) >= 20) colorful++;
          }
        }
        expect(
          grey,
          greaterThan(30),
          reason: 'Only the locked photograph is desaturated',
        );
        expect(
          colorful,
          greaterThan(12),
          reason: 'The same screen pixels become colorful after commit',
        );
        await tester.tap(
          find.bySemanticsLabel('Kertmozi, Rambópanda megnyitása'),
        );
        await tester.pumpAndSettle();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 2)),
        );
        await tester.pumpAndSettle();
        expect(find.byTooltip('Vissza'), findsOneWidget);
        expect((await store.load()).rewardShown, isTrue);
        await tester.tap(find.byTooltip('Vissza'));
        await tester.pumpAndSettle();
        await controller.add();
        controller.select(size == 1 ? const Cell(9, 6) : const Cell(10, 5));
        expect(controller.canPlace, isTrue);
        await controller.confirm();
        expect((await store.load()).tiles, hasLength(4));
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
        await db.close();
      });
    }
  }
}
