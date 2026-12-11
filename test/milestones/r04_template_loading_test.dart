import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/forest_catalog.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';

import 'support/board_test_helpers.dart';

class _DistantStations implements WaterBoardStore {
  @override
  Future<WaterState> load() async => WaterState(
    {},
    const [],
    stations: const {
      'lookout': StationState('lookout', Cell(4, 6), 1, true),
      'holdsteg': StationState('holdsteg', Cell(13, 13), 1, true),
    },
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'only requested artwork templates are loaded and warm requests reuse them',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final requests = <String>[];
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        final path = utf8.decode(message!.buffer.asUint8List());
        requests.add(path);
        final file = File(path);
        if (!await file.exists()) return null;
        return ByteData.sublistView(await file.readAsBytes());
      });
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );
      final catalog = await ForestCatalog.load();
      expect(requests, [forestCatalogAsset]);
      await catalog.prepareTemplates({'straight_meadow'});
      expect(requests, [
        forestCatalogAsset,
        '$forestTemplateRoot/straight_meadow.r04',
      ]);
      await catalog.prepareTemplates({'straight_meadow', 'curve_meadow'});
      expect(requests.last, '$forestTemplateRoot/curve_meadow.r04');
      expect(requests, hasLength(3));
    },
  );

  testWidgets('the first scene is usable before a distant template loads', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final messenger = tester.binding.defaultBinaryMessenger;
    final requests = <String>[];
    const distantTemplate = '$forestTemplateRoot/holdsteg_1x1.r04';
    final distantBytes = ByteData.sublistView(
      File(distantTemplate).readAsBytesSync(),
    );
    final distantRequested = Completer<void>();
    final distantLoad = Completer<ByteData?>();
    var usableBeforeDistantRequest = false;
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = utf8.decode(message!.buffer.asUint8List());
      requests.add(path);
      if (path == distantTemplate) {
        usableBeforeDistantRequest = find
            .byKey(const Key('water-board'))
            .evaluate()
            .isNotEmpty;
        if (!distantRequested.isCompleted) distantRequested.complete();
        return distantLoad.future;
      }
      var file = File(path);
      if (!await file.exists()) file = File('build/unit_test_assets/$path');
      if (!await file.exists()) return null;
      return ByteData.sublistView(await file.readAsBytes());
    });
    addTearDown(() {
      if (!distantLoad.isCompleted) distantLoad.complete(distantBytes);
      messenger.setMockMessageHandler('flutter/assets', null);
    });
    final controller = WaterController(_DistantStations());
    await controller.refresh();
    await tester.pumpWidget(
      MaterialApp(home: WaterPage(controller: controller)),
    );
    await waitForWaterBoard(tester);
    expect(requests, contains('$forestTemplateRoot/lookout_1x1.r04'));
    await finishBoardWork(tester, distantRequested.future);
    expect(usableBeforeDistantRequest, isTrue);
    expect(distantLoad.isCompleted, isFalse);
    expect(find.byKey(const Key('water-board')), findsOneWidget);
    expect(find.byKey(const Key('water-world-complete')), findsNothing);
    distantLoad.complete(distantBytes);
    await waitForWaterBoard(tester, complete: true);
    expect(requests.where((path) => path == distantTemplate), hasLength(1));
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
