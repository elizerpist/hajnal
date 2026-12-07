import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart' as svg;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _GrowingBoard implements WaterBoardStore {
  bool weaver = false;

  @override
  Future<WaterState> load() async => WaterState(
    {},
    [],
    stations: {
      'lookout': const StationState('lookout', Cell(4, 6), 1, true),
      if (weaver)
        'fenyszovo': const StationState('fenyszovo', Cell(6, 6), 1, false),
    },
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a stale scene failure does not hide the current live board', (
    tester,
  ) async {
    const cardAsset =
        'assets/artwork/milestones/rewards/fenyszovo_aurora_card.png';
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _GrowingBoard();
    final controller = WaterController(store);
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await waitForWaterBoard(tester);
    final validBytes = await rootBundle.load(cardAsset);
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    final pending = Completer<ByteData?>();
    var requests = 0;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == cardAsset) {
        requests++;
        return requests == 1 ? pending.future : validBytes;
      }
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() {
      if (!pending.isCompleted) pending.complete(validBytes);
      messenger.setMockMessageHandler('flutter/assets', null);
      controller.dispose();
    });
    store.weaver = true;
    await controller.refresh();
    await tester.pump();
    for (var i = 0; i < 100 && requests == 0; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(requests, greaterThan(0));
    store.weaver = false;
    await controller.refresh();
    await tester.pump();
    pending.complete(ByteData.sublistView(Uint8List.fromList([0])));
    for (var i = 0; i < 50; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(find.text('A pálya grafikája nem tölthető be.'), findsNothing);
    final before = controller.origin;
    controller.move(1, 0);
    await tester.pump();
    expect(controller.origin.column, before.column + 1);
    store.weaver = true;
    await controller.refresh();
    await tester.pump();
    for (var i = 0; i < 100 && requests < 2; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(requests, greaterThan(1));
    expect(find.text('A pálya grafikája nem tölthető be.'), findsNothing);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await controller.close();
  });

  testWidgets('a corrupt newly added station card reports a retryable error', (
    tester,
  ) async {
    ForestCatalog.invalidate();
    svg.svg.cache.clear();
    PaintingBinding.instance.imageCache.clear();
    const broken =
        'assets/artwork/milestones/rewards/fenyszovo_aurora_card.png';
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      final file = File(
        path == 'AssetManifest.bin'
            ? 'build/unit_test_assets/AssetManifest.bin'
            : path,
      );
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    final store = _GrowingBoard();
    final controller = WaterController(store);
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: WaterPage(controller: controller),
      ),
    );
    await waitForWaterBoard(tester);
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    var requests = 0;
    var corrupt = true;
    final previousError = FlutterError.onError;
    final failures = <FlutterErrorDetails>[];
    FlutterError.onError = failures.add;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      if (path == broken) {
        requests++;
        if (corrupt) return ByteData.sublistView(Uint8List.fromList([0]));
      }
      final file = File(path);
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() {
      FlutterError.onError = previousError;
      messenger.setMockMessageHandler('flutter/assets', null);
      controller.dispose();
    });

    store.weaver = true;
    await controller.refresh();
    await tester.pump();
    final errorDeadline = Stopwatch()..start();
    while (errorDeadline.elapsed < const Duration(seconds: 15)) {
      if (find
          .text('A pálya grafikája nem tölthető be.')
          .evaluate()
          .isNotEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    FlutterError.onError = previousError;
    expect(requests, greaterThan(0), reason: 'exercise the new card asset');
    expect(
      find.text('A pálya grafikája nem tölthető be.'),
      findsOneWidget,
      reason: 'later scene asset failures must offer the same retry flow',
    );
    expect(find.text('Újra'), findsOneWidget);
    final before = controller.origin;
    controller.move(1, 0);
    await tester.pump();
    expect(controller.origin.column, before.column + 1);
    corrupt = false;
    await tester.tap(find.text('Újra'));
    await tester.pump();
    final retryDeadline = Stopwatch()..start();
    while (retryDeadline.elapsed < const Duration(seconds: 15)) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (requests > 1 &&
          find.text('A pálya grafikája nem tölthető be.').evaluate().isEmpty) {
        break;
      }
    }
    expect(find.text('A pálya grafikája nem tölthető be.'), findsNothing);
    expect(requests, greaterThan(1));
    await tester.pumpWidget(const SizedBox());
    await controller.close();
  });
}
