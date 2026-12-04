import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'water_page_test.dart' show MemoryBoard;
import 'package:hajnal/features/milestones/domain/water_board.dart';

void main() {
  testWidgets('capture water board reference states', (tester) async {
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
    final store = MemoryBoard();
    final controller = WaterController(store);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: hajnalTheme(),
          home: WaterPage(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          'evidence/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await capture('utepites-start');
    store.tiles.addAll([
      const WaterTile(5, 6, TileType.straight, 0),
      const WaterTile(6, 6, TileType.tee, 0),
    ]);
    store.counts[TileType.straight] = 1;
    store.counts[TileType.curve] = 2;
    await controller.refresh();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kanyar ×2'));
    await tester.pumpAndSettle();
    await capture('utepites-agvalasztas');
    final rect = tester.getRect(find.byKey(const Key('water-board')));
    await tester.tapAt(
      Offset(
        rect.left + rect.width * 3.5 / 7,
        rect.top + rect.height * 4.5 / 7,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Forgatás'));
    await tester.tap(find.text('Forgatás'));
    await tester.pumpAndSettle();
    await capture('utepites-elonezet');
    await controller.deploy();
    await tester.pumpAndSettle();
    await capture('kertmozi-deployed');
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    await capture('kertmozi-reset');
    await tester.tap(find.text('Mégse'));
    await tester.pumpAndSettle();
    store.rewardEarned = true;
    await controller.refresh();
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 3));
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
    await capture('kertmozi-reward');
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
