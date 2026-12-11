import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/application/board_diagnostics.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart'
    show ForestGround;
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

const _card = 'assets/artwork/milestones/rewards/fenyszovo_aurora_card.png';

class _FailingPicturesBundle extends CachingAssetBundle {
  bool fail = false;
  @override
  Future<ByteData> load(String key) {
    if (fail && key.endsWith('fenyszovo_1x1_ground.svg')) {
      return Future.error(StateError('test missing ground'));
    }
    return rootBundle.load(key);
  }
}

class _FailingPropsBundle extends CachingAssetBundle {
  bool fail = false;
  @override
  Future<ByteData> load(String key) {
    if (fail && key.endsWith('fenyszovo_table_loom.svg')) {
      return Future.error(StateError('test missing prop'));
    }
    return rootBundle.load(key);
  }
}

class _GatePreviewBundle extends CachingAssetBundle {
  bool gate = false;
  bool requested = false;
  final pending = Completer<ByteData>();
  @override
  Future<ByteData> load(String key) {
    if (gate && key.endsWith('road_straight.svg')) {
      requested = true;
      return pending.future;
    }
    return rootBundle.load(key);
  }
}

class _ExitPicturesBundle extends CachingAssetBundle {
  final started = <String>[];
  final first = Completer<ByteData>();
  @override
  Future<ByteData> load(String key) {
    started.add(key);
    if (started.length == 1) return first.future;
    return rootBundle.load(key);
  }
}

class _GrowingBoard implements WaterBoardStore {
  bool weaver = false;
  bool farCinema = false;
  bool perspective = false;
  bool secondStart = false;
  Cell lookout = const Cell(4, 6);
  @override
  Future<WaterState> load() async => WaterState(
    {TileType.straight: 1},
    [],
    perspective: perspective,
    stations: {
      'lookout': StationState('lookout', lookout, 1, true),
      if (secondStart)
        'kovacs': const StationState('kovacs', Cell(4, 3), 1, true),
      if (weaver)
        'fenyszovo': const StationState('fenyszovo', Cell(6, 6), 1, false),
      if (farCinema)
        'holdsteg': const StationState('holdsteg', Cell(13, 6), 1, false),
    },
  );

  @override
  Future<void> setPerspective(bool value) async => perspective = value;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a pending side image cannot block the next visible station', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _GrowingBoard()..farCinema = true;
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        // This legacy readiness assertion observes the existing general trace;
        // the production placement-only trace intentionally excludes pan.
        home: WaterPage(
          controller: controller,
          diagnostics: BoardDiagnostics()..startAutomatic({'appSha': 'test'}),
        ),
      ),
    );
    await waitForWaterBoard(tester);
    final bytes = await rootBundle.load(_card);
    PaintingBinding.instance.imageCache.clear();
    final pending = Completer<ByteData?>();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == _card) return pending.future;
      var file = File(path);
      if (!await file.exists()) file = File('build/unit_test_assets/$path');
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() {
      if (!pending.isCompleted) pending.complete(bytes);
      messenger.setMockMessageHandler('flutter/assets', null);
    });
    store.weaver = true;
    await controller.refresh();
    const first =
        'assets/artwork/milestones/forest/stations/fenyszovo_1x1_ground.svg';
    const next =
        'assets/artwork/milestones/forest/stations/holdsteg_1x1_ground.svg';
    Future<void> waitForPicture(String asset) async {
      final timer = Stopwatch()..start();
      while (timer.elapsed < const Duration(seconds: 10)) {
        await tester.pump();
        final ground = find.byType(ForestGround);
        if (ground.evaluate().isNotEmpty &&
            tester
                    .widget<ForestGround>(ground.first)
                    .svgPictures
                    ?.contains(asset) ==
                true) {
          return;
        }
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
      }
      fail('The visible scene did not prepare $asset');
    }

    await waitForPicture(first);
    expect(pending.isCompleted, isFalse);
    controller.move(4, 0);
    await waitForPicture(next);
    final timer = Stopwatch()..start();
    while (timer.elapsed < const Duration(seconds: 10) &&
        !controller.diagnostics!.operationLines.any(
          (line) => line.contains('Léptetés') && line.contains('rajz beadva'),
        )) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    expect(
      controller.diagnostics!.operationLines,
      contains(
        predicate<String>(
          (line) => line.contains('Léptetés') && line.contains('rajz beadva'),
        ),
      ),
    );
    expect(pending.isCompleted, isFalse);
    pending.complete(bytes);
    await waitForWaterBoard(tester, complete: true);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  testWidgets(
    'a supplied catalog with a changed scene never sets state during build',
    (tester) async {
      ForestCatalog.invalidate();
      final catalog = await tester.runAsync(ForestCatalog.load);
      catalog!.preparedScene = (
        artworks: {'straight_meadow'},
        geometry: {'straight_meadow'},
        roads: <String>{},
        cards: <String>{},
        cinema: <String>{},
      );
      final controller = WaterController(_GrowingBoard());
      await controller.refresh();
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: WaterBoardView(
              controller: controller,
              onOpenCinema: () {},
              preparedCatalog: catalog,
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final stopwatch = Stopwatch()..start();
      while (!catalog.preparedScene!.artworks.contains('lookout_1x1') &&
          stopwatch.elapsed < const Duration(seconds: 15)) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(catalog.preparedScene!.artworks, contains('lookout_1x1'));
      expect(tester.takeException(), isNull);
      await waitForWaterBoard(tester, complete: true);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );

  testWidgets('a cold new thumbnail does not disturb the first 3D gate frame', (
    tester,
  ) async {
    rootBundle.evict(forestCatalogAsset);
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _GrowingBoard();
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await waitForWaterBoard(tester);
    final bytes = (await tester.runAsync(() => rootBundle.load(_card)))!;
    PaintingBinding.instance.imageCache.clear();
    final pending = Completer<ByteData?>();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == _card) return pending.future;
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() {
      if (!pending.isCompleted) pending.complete(bytes);
      messenger.setMockMessageHandler('flutter/assets', null);
    });
    store.weaver = true;
    await controller.refresh();
    await tester.pump();
    expect(
      find.byKey(const ValueKey(('station-card', 'fenyszovo'))),
      findsNothing,
      reason: 'the old image remains until the new scene is usable',
    );
    final pendingBoard = find.byType(WaterBoardView);
    final pendingFrame = tester.widget<WaterBoardView>(pendingBoard).frame!;
    const queuedCell = Cell(5, 6);
    expect(find.byKey(const ValueKey(('target', queuedCell))), findsOneWidget);
    expect(
      pendingFrame.visibleTargets.map((target) => target.cell),
      contains(queuedCell),
    );
    final queuedCenter = pendingFrame.camera.project(const Offset(5.5, 6.5));
    await tester.tapAt(tester.getTopLeft(pendingBoard) + queuedCenter);
    expect(
      controller.target,
      isNull,
      reason: 'input waits for the matching image',
    );
    await waitForWaterBoard(tester);
    expect(
      controller.target,
      queuedCell,
      reason: 'the compatible queued tap is replayed',
    );
    expect(pending.isCompleted, isFalse);
    expect(find.byKey(const Key('water-world-complete')), findsNothing);
    final card = find.byKey(const ValueKey(('station-card', 'fenyszovo')));
    expect(card, findsOneWidget);
    final image = find.descendant(of: card, matching: find.byType(Image));
    final stream = tester
        .widget<Image>(image)
        .image
        .resolve(createLocalImageConfiguration(tester.element(image)));
    var decoded = false;
    final listener = ImageStreamListener((info, sync) {
      decoded = sync;
      info.dispose();
    });
    stream.addListener(listener);
    stream.removeListener(listener);
    expect(
      decoded,
      isFalse,
      reason: 'exercise the 3D frame while the new image is actually pending',
    );
    await controller.togglePerspective();
    await tester.pump();
    expect(controller.state!.perspective, isTrue);
    final board = find.byType(WaterBoardView);
    final frame = tester.widget<WaterBoardView>(board).frame!;
    expect(
      frame.visibleTargets.map((target) => target.cell),
      contains(const Cell(5, 6)),
    );
    expect(find.byKey(const ValueKey(('target', Cell(5, 6)))), findsOneWidget);
    final center = frame.camera.project(const Offset(5.5, 6.5));
    expect(frame.camera.cellAt(center), const Cell(5, 6));
    await tester.tapAt(tester.getTopLeft(board) + center);
    await tester.pump();
    expect(controller.target, const Cell(5, 6));
    expect(
      controller.turns,
      0,
      reason: 'straight road keeps the horizontal gate rotation',
    );
    controller.move(1, 0);
    await tester.pump();
    expect(
      tester.widget<WaterBoardView>(board).frame!.origin,
      controller.origin,
    );
    pending.complete(bytes);
    await tester.runAsync(
      () => precacheImage(
        tester.widget<Image>(image).image,
        tester.element(image),
      ),
    );
    await tester.pumpAndSettle();
    final completeDeadline = Stopwatch()..start();
    while (find.byKey(const Key('water-world-complete')).evaluate().isEmpty &&
        completeDeadline.elapsed < const Duration(seconds: 45)) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump();
    }
    expect(find.byKey(const Key('water-world-complete')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
  testWidgets('a queued target is discarded after the camera changes', (
    tester,
  ) async {
    rootBundle.evict(forestCatalogAsset);
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _GrowingBoard();
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await waitForWaterBoard(tester);
    final bytes = (await tester.runAsync(() => rootBundle.load(_card)))!;
    final pending = Completer<ByteData?>();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == _card) return pending.future;
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() {
      if (!pending.isCompleted) pending.complete(bytes);
      messenger.setMockMessageHandler('flutter/assets', null);
    });
    store.weaver = true;
    await controller.refresh();
    await tester.pump();
    final board = find.byType(WaterBoardView);
    final frame = tester.widget<WaterBoardView>(board).frame!;
    expect(find.byKey(const Key('water-board-pending')), findsOneWidget);
    await tester.tapAt(
      tester.getTopLeft(board) + frame.camera.project(const Offset(5.5, 6.5)),
    );
    expect(controller.target, isNull);
    await controller.togglePerspective();
    await tester.pump();
    await waitForWaterBoard(tester);
    expect(
      controller.target,
      isNull,
      reason: 'a tap from another camera cannot select a new target',
    );
    pending.complete(bytes);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
  testWidgets('a failed replacement keeps the old board and offers retry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _GrowingBoard();
    final controller = WaterController(store);
    final bundle = _FailingPicturesBundle();
    final pictures = ForestPictureCatalog(bundle: bundle, maximumPictures: 128);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller, pictures: pictures),
      ),
    );
    await waitForWaterBoard(tester);
    bundle.fail = true;
    store.weaver = true;
    await controller.refresh();
    final timer = Stopwatch()..start();
    while (find.text('A pálya grafikája nem tölthető be.').evaluate().isEmpty &&
        timer.elapsed < const Duration(seconds: 20)) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    expect(find.text('A pálya grafikája nem tölthető be.'), findsOneWidget);
    expect(find.byKey(const Key('water-world-complete')), findsNothing);
    expect(
      find.byKey(const ValueKey(('station-card', 'fenyszovo'))),
      findsNothing,
    );
    expect(find.text('Újra'), findsOneWidget);
    bundle.fail = false;
    await tester.tap(find.text('Újra'));
    await tester.pump();
    await waitForWaterBoard(tester);
    expect(find.text('A pálya grafikája nem tölthető be.'), findsNothing);
    expect(
      find.byKey(const ValueKey(('station-card', 'fenyszovo'))),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    pictures.dispose();
  });
  testWidgets('route exit cancels remaining picture work without publishing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = WaterController(_GrowingBoard());
    final bundle = _ExitPicturesBundle();
    final pictures = ForestPictureCatalog(bundle: bundle, maximumPictures: 128);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller, pictures: pictures),
      ),
    );
    final timer = Stopwatch()..start();
    while (bundle.started.isEmpty &&
        timer.elapsed < const Duration(seconds: 20)) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    expect(bundle.started, hasLength(1));
    final firstAsset = bundle.started.single;
    final bytes = (await tester.runAsync(() => rootBundle.load(firstAsset)))!;
    await tester.pumpWidget(const SizedBox());
    bundle.first.complete(bytes);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    expect(bundle.started, [firstAsset]);
    expect(pictures.contains(firstAsset), isFalse);
    await controller.close();
    controller.dispose();
    pictures.dispose();
  });

  testWidgets('a changed world using the same artwork publishes new geometry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _GrowingBoard();
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await waitForWaterBoard(tester);
    final completed = Stopwatch()..start();
    while (find.byKey(const Key('water-world-complete')).evaluate().isEmpty &&
        completed.elapsed < const Duration(seconds: 20)) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    expect(find.byKey(const Key('water-world-complete')), findsOneWidget);
    store.lookout = const Cell(3, 6);
    await controller.refresh();
    await tester.pump();
    final timer = Stopwatch()..start();
    while (timer.elapsed < const Duration(seconds: 20)) {
      await tester.pump();
      final ground = find.byType(ForestGround);
      if (ground.evaluate().isNotEmpty &&
          tester
              .widget<ForestGround>(ground.first)
              .geometry
              .pieces
              .any(
                (piece) =>
                    piece.artworkId == 'lookout_1x1' &&
                    piece.cell == const Cell(3, 6),
              )) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    final ground = tester.widget<ForestGround>(find.byType(ForestGround).first);
    expect(
      ground.geometry.pieces.any(
        (piece) =>
            piece.artworkId == 'lookout_1x1' && piece.cell == const Cell(3, 6),
      ),
      isTrue,
    );
    expect(find.byKey(const Key('water-board')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });

  testWidgets('a failed replacement prop preserves the board and retries', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _GrowingBoard();
    final controller = WaterController(store);
    final bundle = _FailingPropsBundle();
    final pictures = ForestPictureCatalog(
      bundle: rootBundle,
      maximumPictures: 128,
    );
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: bundle,
        child: MaterialApp(
          theme: hajnalTheme(),
          home: WaterPage(controller: controller, pictures: pictures),
        ),
      ),
    );
    await waitForWaterBoard(tester);
    bundle.fail = true;
    store.weaver = true;
    await controller.refresh();
    final timer = Stopwatch()..start();
    while (find.text('A pálya grafikája nem tölthető be.').evaluate().isEmpty &&
        timer.elapsed < const Duration(seconds: 20)) {
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    expect(find.text('A pálya grafikája nem tölthető be.'), findsOneWidget);
    expect(find.byKey(const Key('water-world-complete')), findsNothing);
    expect(
      find.byKey(const ValueKey(('station-card', 'fenyszovo'))),
      findsNothing,
    );
    bundle.fail = false;
    await tester.tap(find.text('Újra'));
    await tester.pump();
    await waitForWaterBoard(tester);
    expect(
      find.byKey(const ValueKey(('station-card', 'fenyszovo'))),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
    pictures.dispose();
  });

  testWidgets(
    'a station card survives when its ground just leaves the viewport',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = WaterController(_GrowingBoard());
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: WaterPage(controller: controller),
        ),
      );
      await waitForWaterBoard(tester);
      final timer = Stopwatch()..start();
      while (find.byKey(const Key('water-world-complete')).evaluate().isEmpty &&
          timer.elapsed < const Duration(seconds: 20)) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
      }
      expect(find.byKey(const Key('water-world-complete')), findsOneWidget);
      final card = find.byKey(const ValueKey(('station-card', 'lookout')));
      expect(card, findsOneWidget);
      final beforeRect = tester.getRect(card);
      final beforeFrame = tester
          .widget<WaterBoardView>(find.byType(WaterBoardView))
          .frame!;
      final beforePin = beforeFrame.camera.project(
        const Offset(4.859375, 6.109375),
      );
      controller.move(2, 0);
      await tester.pump();
      final board = tester.widget<WaterBoardView>(find.byType(WaterBoardView));
      final afterPin = board.frame!.camera.project(
        const Offset(4.859375, 6.109375),
      );
      expect(
        beforeRect
            .shift(afterPin - beforePin)
            .overlaps(tester.getRect(find.byType(WaterBoardView))),
        isTrue,
        reason: 'exercise an actually overlapping cached visual rectangle',
      );
      expect(board.frame!.visibleCells, isNot(contains(const Cell(4, 6))));
      expect(
        find.byKey(const ValueKey(('station-card', 'lookout'))),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
    },
  );

  testWidgets(
    'a cold preview disables committing until its exact image is usable',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = WaterController(_GrowingBoard());
      final bundle = _GatePreviewBundle();
      final pictures = ForestPictureCatalog(
        bundle: bundle,
        maximumPictures: 128,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: WaterPage(controller: controller, pictures: pictures),
        ),
      );
      await waitForWaterBoard(tester);
      final timer = Stopwatch()..start();
      while (find.byKey(const Key('water-world-complete')).evaluate().isEmpty &&
          timer.elapsed < const Duration(seconds: 20)) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
      }
      expect(find.byKey(const Key('water-world-complete')), findsOneWidget);
      bundle.gate = true;
      controller.select(const Cell(5, 6));
      await tester.pump();
      expect(controller.canPlace, isTrue);
      final wait = Stopwatch()..start();
      while (!bundle.requested && wait.elapsed < const Duration(seconds: 10)) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
      }
      expect(bundle.requested, isTrue);
      expect(find.byKey(const Key('water-board-pending')), findsOneWidget);
      final button = find.ancestor(
        of: find.text('Lerakom a lapkát'),
        matching: find.byType(FilledButton),
      );
      expect(
        tester.widget<FilledButton>(button).onPressed,
        isNull,
        reason: 'a preview whose artwork is not published cannot be committed',
      );
      final bytes = (await tester.runAsync(
        () =>
            rootBundle.load('assets/artwork/milestones/sea/road_straight.svg'),
      ))!;
      bundle.pending.complete(bytes);
      await waitForWaterBoard(tester);
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      await tester.pumpWidget(const SizedBox());
      await controller.close();
      controller.dispose();
      pictures.dispose();
    },
  );

  for (final change in ['edit', 'theme']) {
    testWidgets(
      'a queued target is discarded after an intervening $change change',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final store = _GrowingBoard()..secondStart = change == 'edit';
        final controller = WaterController(store);
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: WaterPage(controller: controller),
          ),
        );
        await waitForWaterBoard(tester);
        final bytes = (await tester.runAsync(() => rootBundle.load(_card)))!;
        final pending = Completer<ByteData?>();
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMessageHandler('flutter/assets', (message) async {
          final path = utf8.decode(message!.buffer.asUint8List());
          if (path == _card) return pending.future;
          final file = File(path);
          if (!await file.exists()) return null;
          return ByteData.sublistView(await file.readAsBytes());
        });
        addTearDown(() {
          if (!pending.isCompleted) pending.complete(bytes);
          messenger.setMockMessageHandler('flutter/assets', null);
        });
        store.weaver = true;
        await controller.refresh();
        await tester.pump();
        final board = find.byType(WaterBoardView);
        final frame = tester.widget<WaterBoardView>(board).frame!;
        expect(find.byKey(const Key('water-board-pending')), findsOneWidget);
        await tester.tapAt(
          tester.getTopLeft(board) +
              frame.camera.project(const Offset(5.5, 6.5)),
        );
        if (change == 'edit') {
          controller.selectType(TileType.curve);
          controller.selectType(TileType.straight);
          expect(
            controller.target,
            isNull,
            reason: 'two targets prevent automatic selection',
          );
          await tester.pump();
        } else {
          await tester.ensureVisible(find.text('Alkony'));
          await tester.tap(find.text('Alkony'));
          await tester.pump();
          await tester.tap(find.text('Régi'));
          await tester.pump();
        }
        await waitForWaterBoard(tester);
        expect(
          controller.target,
          isNull,
          reason: 'an intervening $change revision invalidates the tap',
        );
        pending.complete(bytes);
        await tester.pumpWidget(const SizedBox());
        await controller.close();
        controller.dispose();
      },
    );
  }
}
