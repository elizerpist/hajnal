import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_svg/flutter_svg.dart' as svg;
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

class _ColdStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 1},
    const [],
    extended: true,
    perspective: true,
    stations: const {'lookout': StationState('lookout', Cell(4, 6), 1, true)},
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EmptyStore implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState({}, const []);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _CinemaStore implements WaterBoardStore {
  _CinemaStore([this.size = 3]);
  final int size;
  @override
  Future<WaterState> load() async => WaterState(
    {},
    const [
      WaterTile(3, 8, TileType.straight, 0),
      WaterTile(4, 8, TileType.straight, 0),
      WaterTile(5, 8, TileType.straight, 0),
    ],
    perspective: true,
    showStationCards: false,
    stations: {
      'lookout': const StationState('lookout', Cell(2, 8), 1, true),
      'garden_cinema': StationState(
        'garden_cinema',
        const Cell(6, 6),
        size,
        true,
      ),
    },
    earnedRewards: {'rambo_panda'},
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

IconButton _button(WidgetTester tester, String tooltip) => tester.widget(
  find
      .ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton))
      .first,
);

void main() {
  testWidgets('empty Basic does not start an unused catalog load', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    rootBundle.evict(forestCatalogAsset);
    final manifest = ByteData.sublistView(
      File('build/unit_test_assets/AssetManifest.bin').readAsBytesSync(),
    );
    final messenger = tester.binding.defaultBinaryMessenger;
    var catalogRequests = 0;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == forestCatalogAsset) {
        catalogRequests++;
        return null;
      }
      if (path == 'AssetManifest.bin') return manifest;
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    final controller = WaterController(_EmptyStore());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(catalogRequests, 0);
    final before = controller.origin;
    await tester.tap(find.byTooltip('Nézet jobbra'));
    await tester.pump();
    expect(controller.origin.column, before.column + 1);
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(catalogRequests, 1, reason: 'all previews share one handled load');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  for (final kind in ['card', 'legacy screen', '3×3 screen']) {
    testWidgets('a failed $kind image is reported and camera remains usable', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final catalog = ForestCatalog.fromJson(
        jsonDecode(File(forestCatalogAsset).readAsStringSync())
            as Map<String, dynamic>,
      );
      final broken = switch (kind) {
        'card' => 'assets/artwork/milestones/rewards/kilato_hajnal_card.png',
        'legacy screen' =>
          'assets/artwork/milestones/rewards/rambo_panda_preview.webp',
        _ => catalog.artworks['garden_cinema_3x3']!.screenSurface!.contentAsset,
      };
      final manifest = ByteData.sublistView(
        File('build/unit_test_assets/AssetManifest.bin').readAsBytesSync(),
      );
      svg.svg.cache.clear();
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      rootBundle.evict(forestCatalogAsset);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        final path = utf8.decode(message!.buffer.asUint8List());
        if (path == broken) {
          return ByteData.sublistView(Uint8List.fromList([0]));
        }
        if (path == 'AssetManifest.bin') return manifest;
        final file = File(path);
        if (!await file.exists()) return null;
        return ByteData.sublistView(await file.readAsBytes());
      });
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );
      final controller = WaterController(
        kind == 'card'
            ? _ColdStore()
            : _CinemaStore(kind == 'legacy screen' ? 1 : 3),
      );
      final pictures = ForestPictureCatalog(maximumPictures: 128);
      addTearDown(pictures.dispose);
      await controller.refresh();
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: WaterPage(controller: controller, pictures: pictures),
        ),
      );
      for (var i = 0; i < 200; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (find
            .textContaining('A pálya grafikája nem tölthető be')
            .evaluate()
            .isNotEmpty) {
          break;
        }
      }
      expect(
        find.textContaining('A pálya grafikája nem tölthető be'),
        findsOneWidget,
      );
      expect(
        pictures.contains(catalog.artworks['lookout_1x1']!.ground),
        isTrue,
      );
      if (kind != 'card') {
        expect(
          pictures.contains('assets/artwork/milestones/sea/road_straight.svg'),
          isTrue,
        );
      }
      final before = controller.origin;
      await tester.tap(find.byTooltip('Nézet jobbra'));
      await tester.pump();
      expect(controller.origin.column, before.column + 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    });
  }

  testWidgets('a failed scene SVG is reported without disabling the camera', (
    tester,
  ) async {
    svg.svg.cache.clear();
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final catalog = ForestCatalog.fromJson(
      jsonDecode(File(forestCatalogAsset).readAsStringSync())
          as Map<String, dynamic>,
    );
    final broken = catalog.artworks['lookout_1x1']!.ground;
    final manifest = ByteData.sublistView(
      File('build/unit_test_assets/AssetManifest.bin').readAsBytesSync(),
    );
    rootBundle.evict(forestCatalogAsset);
    rootBundle.evict(broken);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == broken) return null;
      if (path == 'AssetManifest.bin') return manifest;
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    final controller = WaterController(_ColdStore());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    for (var i = 0; i < 200; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find
          .textContaining('A pálya grafikája nem tölthető be')
          .evaluate()
          .isNotEmpty) {
        break;
      }
    }
    expect(
      find.textContaining('A pálya grafikája nem tölthető be'),
      findsOneWidget,
    );
    final before = controller.origin;
    await tester.tap(find.byTooltip('Nézet jobbra'));
    await tester.pump();
    expect(controller.origin.column, before.column + 1);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  testWidgets('catalog failure is visible and camera remains usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    rootBundle.evict(forestCatalogAsset);
    final manifestBytes = ByteData.sublistView(
      File('build/unit_test_assets/AssetManifest.bin').readAsBytesSync(),
    );
    var unavailable = true;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == forestCatalogAsset && unavailable) return null;
      if (path == 'AssetManifest.bin') return manifestBytes;
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    final controller = WaterController(_ColdStore());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    for (var i = 0; i < 80; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find
          .textContaining('A pálya grafikája nem tölthető be')
          .evaluate()
          .isNotEmpty) {
        break;
      }
    }
    expect(
      find.textContaining('A pálya grafikája nem tölthető be'),
      findsOneWidget,
    );
    final before = controller.origin;
    await tester.tap(find.byTooltip('Nézet jobbra'));
    await tester.pump();
    expect(controller.origin.column, before.column + 1);
    expect(tester.takeException(), isNull);
    unavailable = false;
    await tester.tap(find.text('Újra'));
    for (var i = 0; i < 400; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (find.byKey(const Key('water-board')).evaluate().isNotEmpty) break;
    }
    expect(find.byKey(const Key('water-board')), findsOneWidget);
    expect(
      find.textContaining('A pálya grafikája nem tölthető be'),
      findsNothing,
    );
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pump();
    await tester.pump();
    expect(
      find.descendant(
        of: find.byTooltip('Kilátó'),
        matching: find.byType(Image),
      ),
      findsOneWidget,
      reason: 'successful retry also restores the station preview',
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  testWidgets('3×3 cinema has no guessed screen before its catalog loads', (
    tester,
  ) async {
    final catalogBytes = ByteData.sublistView(
      File(forestCatalogAsset).readAsBytesSync(),
    );
    rootBundle.evict(forestCatalogAsset);
    final pending = Completer<ByteData?>();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == forestCatalogAsset) return pending.future;
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() {
      if (!pending.isCompleted) pending.complete(catalogBytes);
      messenger.setMockMessageHandler('flutter/assets', null);
    });
    final controller = WaterController(_CinemaStore());
    await controller.refresh();
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 350,
            child: WaterBoardView(
              controller: controller,
              onOpenCinema: () => opened++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('water-board-pending')), findsOneWidget);
    expect(
      find.bySemanticsLabel('Kertmozi, Rambópanda megnyitása'),
      findsNothing,
    );
    expect(controller.canOpenCinema, isTrue);
    final camera = BoardFrame.capture(controller, 350).camera;
    final wrongLegacyCenter = camera.uprightPoint(
      const Offset(6, 6),
      const Offset(141, 123),
      const Offset(141, 72),
    );
    await tester.tapAt(
      tester.getTopLeft(find.byType(WaterBoardView)) + wrongLegacyCenter,
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(opened, 0);
    expect(pending.isCompleted, isFalse);
    pending.complete(catalogBytes);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  testWidgets('camera responds once while a scene asset is still loading', (
    tester,
  ) async {
    svg.svg.cache.clear();
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final catalog = ForestCatalog.fromJson(
      jsonDecode(File(forestCatalogAsset).readAsStringSync())
          as Map<String, dynamic>,
    );
    final delayedAsset = catalog.artworks['lookout_1x1']!.ground;
    final delayedBytes = ByteData.sublistView(
      File(delayedAsset).readAsBytesSync(),
    );
    final manifestBytes = ByteData.sublistView(
      File('build/unit_test_assets/AssetManifest.bin').readAsBytesSync(),
    );
    rootBundle.evict(forestCatalogAsset);
    rootBundle.evict(delayedAsset);
    final pending = Completer<ByteData?>();
    var requested = false;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == delayedAsset) {
        requested = true;
        return pending.future;
      }
      if (path == 'AssetManifest.bin') return manifestBytes;
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() {
      if (!pending.isCompleted) pending.complete(delayedBytes);
      messenger.setMockMessageHandler('flutter/assets', null);
    });
    final controller = WaterController(_ColdStore());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    for (var i = 0; i < 200 && !requested; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(requested, isTrue);
    expect(pending.isCompleted, isFalse);
    expect(find.byKey(const Key('water-board-pending')), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('7\\. sor, 6\\. oszlop, választható útvég')),
      findsOneWidget,
    );
    final before = controller.origin;
    expect(_button(tester, 'Nézet jobbra').onPressed, isNotNull);
    await tester.tap(find.byTooltip('Nézet jobbra'));
    await tester.pump();
    expect(controller.origin.column, before.column + 1);
    expect(pending.isCompleted, isFalse);
    pending.complete(delayedBytes);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  testWidgets('camera responds once before cold catalog loading finishes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final semantics = tester.ensureSemantics();
    final catalogBytes = ByteData.sublistView(
      File(forestCatalogAsset).readAsBytesSync(),
    );
    final manifestBytes = ByteData.sublistView(
      File('build/unit_test_assets/AssetManifest.bin').readAsBytesSync(),
    );
    rootBundle.evict(forestCatalogAsset);
    final pending = Completer<ByteData?>();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == forestCatalogAsset) return pending.future;
      if (path == 'AssetManifest.bin') return manifestBytes;
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    final controller = WaterController(_ColdStore());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('water-board-loading')), findsOneWidget);
    expect(find.byKey(const Key('water-board-pending')), findsOneWidget);
    final loading = tester.getSemantics(
      find.byKey(const Key('water-board-loading')),
    );
    expect(loading.label, 'Pálya betöltése');
    expect(loading.flagsCollection.isLiveRegion, isTrue);
    expect(_button(tester, 'Nézet jobbra').onPressed, isNotNull);
    expect(_button(tester, 'Nagyítás').onPressed, isNotNull);
    final before = controller.origin;
    await tester.tap(find.byTooltip('Nézet jobbra'), warnIfMissed: false);
    await tester.pump();
    expect(controller.origin.column, before.column + 1);
    expect(pending.isCompleted, isFalse);
    final board = find.byType(WaterBoardView);
    final camera = tester.widget<WaterBoardView>(board).frame!.camera;
    await tester.tapAt(
      tester.getTopLeft(board) + camera.project(const Offset(5.5, 6.5)),
    );
    await tester.pump();
    expect(controller.target, const Cell(5, 6));
    expect(controller.turns, 0);
    expect(pending.isCompleted, isFalse);

    expect(_button(tester, 'Teljes képernyős térkép').onPressed, isNotNull);
    await tester.tap(find.byTooltip('Teljes képernyős térkép'));
    await tester.pump();
    expect(find.byTooltip('Kompakt térkép'), findsOneWidget);
    expect(pending.isCompleted, isFalse);

    pending.complete(catalogBytes);
    await tester.pumpWidget(const SizedBox());
    semantics.dispose();
    controller.dispose();
  });
}
