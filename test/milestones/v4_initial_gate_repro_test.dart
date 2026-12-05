import 'historical_board_fixture.dart';
import 'dart:convert';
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
import 'package:hajnal/features/milestones/domain/path_rules.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

void main() {
  testWidgets('V4 baseline: first frame after reaching cinema gate', (
    tester,
  ) async {
    if (!Platform.environment.containsKey('V4_REPRO')) return;
    await tester.runAsync(() async {
      final font = FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await font.load();
      await icons.load();
    });
    tester.view.physicalSize = const Size(412, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = HajnalDatabase(NativeDatabase.memory());
    await installHistoricalRoot(db);
    final cinema = const Cell(8, 6);
    final choice = PathRules.cinemaCandidates(
      [],
      size: 1,
      stations: [historicalRoot],
    ).indexOf(cinema);
    expect(choice, greaterThanOrEqualTo(0));
    final store = WaterBoardRepository(db, choose: (_) => choice);
    await store.setPerspective(true);
    expect(await store.deploy(null, size: 1), cinema);
    for (var n = 0; n < 4; n++) {
      await store.add(TileType.straight);
    }
    for (final x in [5, 6]) {
      expect(await store.place(x, 6, TileType.straight, 0), PlaceResult.placed);
    }
    final controller = WaterController(store);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: hajnalTheme(),
          home: WaterPage(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final board = tester.getRect(find.byKey(const Key('water-board')));
    Offset cellCenter(Cell c) =>
        board.topLeft +
        BoardProjection.perspective().project(
              Offset(
                (c.column - controller.origin.column + .5) / 7,
                (c.row - controller.origin.row + .5) / 7,
              ),
            ) *
            board.width;
    await tester.tapAt(cellCenter(const Cell(7, 6)));
    await tester.pump();
    expect(controller.target, const Cell(7, 6));
    final revision = controller.state!.revision;
    await tester.tap(find.text('Lerakom a lapkát'));
    for (var n = 0; n < 50 && controller.state!.revision == revision; n++) {
      await tester.pump();
    }
    expect(controller.state!.revision, revision + 1);
    expect(controller.state!.reached, isTrue);
    expect(controller.targets.keys, contains(const Cell(9, 6)));
    final trace = <Map<String, dynamic>>[];
    Future<void> capture(String label) async {
      final p = cellCenter(const Cell(9, 6));
      final raw = await tester.runAsync(() async {
        final img =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final png = (await img.toByteData(
          format: ui.ImageByteFormat.png,
        ))!.buffer.asUint8List();
        final rgba = (await img.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        await File('evidence/v4-baseline-cinema-$label.png').writeAsBytes(png);
        final i = (p.dy.floor() * img.width + p.dx.floor()) * 4;
        final pixel = rgba.sublist(i, i + 4).toList();
        img.dispose();
        return pixel;
      });
      trace.add({
        'frame': label,
        'revision': controller.state!.revision,
        'origin': [controller.origin.column, controller.origin.row],
        'reached': controller.state!.reached,
        'selected': controller.selected.name,
        'targets': [
          for (final c in controller.targets.keys) [c.column, c.row],
        ],
        'visibleTargets': [
          for (final c in controller.targets.keys.where(controller.visible))
            [c.column, c.row],
        ],
        'tiles': [
          for (final t in controller.state!.tiles)
            {
              'worldCell': [t.column, t.row],
              'type': t.type.name,
              'turns': t.turns,
              'mask': PathRules.mask(t.type, t.turns),
              'variant': 'Basic',
            },
        ],
        'target96center': [p.dx, p.dy],
        'pixel': raw,
      });
    }

    await capture('reached-first');
    await tester.tap(find.byTooltip('Nézet jobbra'));
    await tester.pump();
    await capture('moved-first');
    await tester.pump(const Duration(milliseconds: 16));
    await capture('moved-vsync1');
    await tester.pump(const Duration(milliseconds: 16));
    await capture('moved-vsync2');
    File(
      'evidence/v4-baseline-cinema.json',
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(trace));
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    await db.close();
  });
}
