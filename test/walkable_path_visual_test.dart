import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/walkable_path/data/bundle_walk_assets.dart';
import 'package:hajnal/features/walkable_path/presentation/walk_hud.dart';
import 'package:hajnal/features/walkable_path/presentation/walk_page.dart';

import 'helpers/walk_hybrid_test_assets.dart';

void main() {
  testWidgets(
    'opt-in two-map hybrid app and native-detail evidence',
    (tester) async {
      if (!Platform.environment.containsKey('CAPTURE_WALK')) return;
      final directory = Directory('evidence/walkable-hybrid/app-captures')
        ..createSync(recursive: true);
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      late AsyncWalkTestController controller;
      await tester.runAsync(() async {
        await (FontLoader(
          'Roboto',
        )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
        await (FontLoader(
          'MaterialIcons',
        )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
        controller = AsyncWalkTestController(BundleWalkAssets(), Zone.current);
        await controller.open();
      });
      expect(controller.error, isNull);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            theme: hajnalTheme(),
            home: WalkPage(controller: controller),
          ),
        ),
      );
      final camera = tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .transformationController!;
      final records = <Map<String, Object?>>[];

      Future<void> ready() async {
        await settleWalkPage(tester, controller);
        expect(controller.error, isNull);
        expect(controller.switchError, isNull);
        expect(controller.usable, isTrue);
        expect(controller.switching, isFalse);
        expect(controller.tiles.complete, isTrue);
        expect(tester.takeException(), isNull);
      }

      Future<void> capture(
        String name, {
        bool wait = true,
        Rect? physicalCrop,
        String? comparisonCategory,
        String? comparisonView,
      }) async {
        if (wait) await ready();
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final matrix = camera.value.clone();
        final dpr = tester.view.devicePixelRatio;
        final nativeWidth = (render.size.width * dpr).ceil();
        final nativeHeight = (render.size.height * dpr).ceil();
        final hud = tester
            .getRect(find.byType(WalkHud))
            .shift(-render.localToGlobal(Offset.zero));
        final belowHud = (hud.bottom * dpr).ceil();
        final crop =
            physicalCrop ??
            Rect.fromLTWH(
              0,
              0,
              nativeWidth.toDouble(),
              nativeHeight.toDouble(),
            );
        for (final value in [crop.left, crop.top, crop.width, crop.height]) {
          expect(value, value.roundToDouble());
        }
        expect(crop.left >= 0 && crop.top >= 0, isTrue);
        expect(
          crop.right <= nativeWidth && crop.bottom <= nativeHeight,
          isTrue,
        );
        expect(belowHud, lessThan(nativeHeight));
        await tester.runAsync(() async {
          final full = await render.toImage(pixelRatio: dpr);
          expect(full.width, nativeWidth);
          expect(full.height, nativeHeight);
          var image = full;
          if (physicalCrop != null) {
            final recorder = ui.PictureRecorder();
            ui.Canvas(recorder).drawImageRect(
              full,
              physicalCrop,
              Rect.fromLTWH(0, 0, physicalCrop.width, physicalCrop.height),
              ui.Paint()..filterQuality = ui.FilterQuality.none,
            );
            final picture = recorder.endRecording();
            image = await picture.toImage(
              physicalCrop.width.round(),
              physicalCrop.height.round(),
            );
            picture.dispose();
          }
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await File('${directory.path}/$name.png').writeAsBytes(
            bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          );
          if (!identical(image, full)) image.dispose();
          full.dispose();
        });
        records.add({
          'image': '${directory.path}/$name.png',
          'camera': {
            'matrix': matrix.storage.toList(),
            'scale': matrix.getMaxScaleOnAxis(),
            'x': matrix.storage[12],
            'y': matrix.storage[13],
          },
          'dpr': dpr,
          'viewportLogical': [render.size.width, render.size.height],
          'nativeSize': [nativeWidth, nativeHeight],
          'captureCropPhysical': [crop.left, crop.top, crop.width, crop.height],
          'hudBoundsLogical': [hud.left, hud.top, hud.width, hud.height],
          'hudExclusionPhysical': [0, 0, nativeWidth, belowHud],
          'comparisonCropPhysical': [
            0,
            belowHud,
            nativeWidth,
            nativeHeight - belowHud,
          ],
          'comparisonCategory': ?comparisonCategory,
          'comparisonView': ?comparisonView,
          'context': controller.diagnosticContext(),
          'counters': controller.counters(),
          'pose': [
            controller.pose.value.point.x,
            controller.pose.value.point.y,
          ],
          'pandaBob': controller.pose.value.bob,
          'balance': controller.balance,
          'moving': controller.moving,
          'movementElapsedUs': controller.movementElapsed.inMicroseconds,
        });
      }

      void focus(double x, double y, double scale) {
        camera.value = Matrix4.identity()
          ..translateByDouble(
            206 - x * scale + .37,
            500 - y * scale + .29,
            0,
            1,
          )
          ..scaleByDouble(scale, scale, scale, 1);
      }

      Future<void> choose(String map) async {
        final operation = controller.switchMap(map);
        await tester.runAsync(() => operation);
        await ready();
        expect(controller.mapKey, map);
      }

      await ready();
      final controls = <dynamic>[];
      for (final name in [
        'views.json',
        'additional-views.json',
        'occlusion-views.json',
      ]) {
        final data =
            jsonDecode(
                  File(
                    'evidence/walkable-hybrid/source-controls/$name',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        controls.addAll(data['views'] as List);
      }

      for (final map in ['alkony36', 'alkony37']) {
        if (controller.mapKey != map) await choose(map);
        focus(
          controller.pose.value.point.x,
          controller.pose.value.point.y,
          1.3,
        );
        await capture('$map-01-initial');
        await tester.tap(find.byKey(const Key('walk-map-selector')));
        await tester.pumpAndSettle();
        await capture('$map-02-open-menu');
        await tester.tapAt(const Offset(390, 870));
        await tester.pumpAndSettle();
        final overviewScale = controller.currentView!.minimum(
          controller.scene!.width,
          controller.scene!.height,
        );
        camera.value = Matrix4.identity()
          ..translateByDouble(
            206 - controller.scene!.width * overviewScale / 2 + .37,
            446 - controller.scene!.height * overviewScale / 2 + .29,
            0,
            1,
          )
          ..scaleByDouble(overviewScale, overviewScale, overviewScale, 1);
        await capture(
          '$map-03-overview',
          comparisonCategory: 'camera',
          comparisonView: 'overview',
        );
        focus(controller.scene!.width / 2, controller.scene!.height * .6, .73);
        await capture(
          '$map-04-fractional073',
          comparisonCategory: 'camera',
          comparisonView: 'fractional073',
        );
        focus(controller.scene!.width / 2, controller.scene!.height * .6, 1.37);
        await capture(
          '$map-05-fractional137',
          comparisonCategory: 'camera',
          comparisonView: 'fractional137',
        );
        // Frames are captured while the camera changes, before preparation is
        // drained. The quality counters include any lower-density fallback.
        focus(controller.scene!.width / 2, controller.scene!.height * .6, .73);
        await ready();
        for (final scale in [.95, .99, 1.01, 1.05, 1.1]) {
          focus(
            controller.scene!.width / 2,
            controller.scene!.height * .6,
            scale,
          );
          await tester.pump(const Duration(milliseconds: 16));
          await capture(
            '$map-lod-$scale-moving',
            wait: false,
            comparisonCategory: 'camera',
            comparisonView: 'lod-$scale-moving',
          );
        }
        await capture(
          '$map-lod-ready',
          comparisonCategory: 'camera',
          comparisonView: 'lod-ready',
        );
        for (final dpr in [3.0, 4.0]) {
          tester.view.devicePixelRatio = dpr;
          tester.view.physicalSize = Size(412 * dpr, 892 * dpr);
          await tester.pump();
          for (final raw in controls.where(
            (raw) => raw['map'] == map && raw['density'] == 4 * dpr,
          )) {
            final row = raw as Map<String, dynamic>;
            final rect = row['rect'] as List;
            final x = (rect[0] as num).toDouble();
            final y = (rect[1] as num).toDouble();
            camera.value = Matrix4.identity()
              ..translateByDouble(26 - x * 4, 320 - y * 4, 0, 1)
              ..scaleByDouble(4, 4, 4, 1);
            await capture(
              '$map-${row['view']}-zoom4-dpr${dpr.toInt()}',
              comparisonCategory: 'native-closeup',
              physicalCrop: Rect.fromLTWH(
                26 * dpr,
                320 * dpr,
                360 * dpr,
                360 * dpr,
              ),
            );
            records.last['sourceControl'] = row;
          }
        }
        controller.memoryPressure();
        for (final name in ['windows', 'rings', 'windows']) {
          final row =
              controls.singleWhere(
                    (raw) =>
                        raw['map'] == map &&
                        raw['view'] == name &&
                        raw['density'] == 16,
                  )
                  as Map<String, dynamic>;
          final rect = row['rect'] as List;
          camera.value = Matrix4.identity()
            ..translateByDouble(
              26 - (rect[0] as num).toDouble() * 4,
              320 - (rect[1] as num).toDouble() * 4,
              0,
              1,
            )
            ..scaleByDouble(4, 4, 4, 1);
          await tester.pump(const Duration(milliseconds: 16));
          await capture(
            '$map-cold-${records.length}-$name-moving',
            wait: false,
            comparisonCategory: 'cold-native',
            physicalCrop: const Rect.fromLTWH(104, 1280, 1440, 1440),
          );
          records.last['sourceControl'] = row;
        }
        await capture('$map-cold-ready');
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(412, 892);
        await tester.pump();
        focus(
          controller.pose.value.point.x,
          controller.pose.value.point.y,
          1.3,
        );
        await ready();
      }

      // Both maps show the same logical panda and once-reserved balance.
      await choose('alkony36');
      for (var i = 0; i < 6; i++) {
        controller.addStep();
      }
      await tester.pump();
      final fifth = controller.scene!.regions.singleWhere(
        (r) => r.route == 'kilato--kertmozi' && r.index == 5,
      );
      expect(controller.select(fifth.id), isTrue);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      controller.setBackground(true);
      await capture('alkony36-06-midwalk');
      final elapsed = controller.movementElapsed;
      await choose('alkony37');
      expect(controller.movementElapsed, elapsed);
      expect(controller.balance, 1);
      await capture('alkony37-06-midwalk-same-phase');
      controller.setBackground(false);
      controller.advance(const Duration(seconds: 1));
      await tester.pump();
      expect(controller.moving, isFalse);
      expect(controller.balance, 1);
      await capture('alkony37-07-fifth-boundary');
      await choose('alkony36');
      await capture('alkony36-07-fifth-boundary');

      Future<void> landmark(String name, String route, int index) async {
        for (var i = 0; i < 170; i++) {
          controller.addStep();
        }
        final target = controller.scene!.regions.singleWhere(
          (r) => r.route == route && r.index == index,
        );
        expect(controller.select(target.id), isTrue);
        controller.advance(const Duration(seconds: 60));
        await tester.pump();
        expect(controller.moving, isFalse);
        for (final map in ['alkony36', 'alkony37']) {
          if (controller.mapKey != map) await choose(map);
          focus(
            controller.pose.value.point.x,
            controller.pose.value.point.y,
            2.4,
          );
          await capture('$map-$name');
        }
      }

      await landmark('08-bridge12', 'holdsteg--viharkertesz', 2);
      await landmark('09-viaduct15', 'gerinci-tisztas--vampirkastely', 10);
      await landmark('10-castle-stairs', 'kockavolgy--vampirkastely', 13);
      await landmark(
        '11-observatory',
        'csillagvonat--obszervatorium--main',
        14,
      );
      for (var i = 0; i < 4; i++) {
        await choose(i.isEven ? 'alkony36' : 'alkony37');
        controller.memoryPressure();
        await capture('memory-switch-$i');
      }
      await tester.runAsync(() async {
        await File('${directory.path}/capture-report.json').writeAsString(
          '${const JsonEncoder.withIndent('  ').convert({
            'kind': 'Flutter software widget capture; no physical phone timing',
            'catalogRevision': controller.catalog!.revision,
            'firstUsableMs': controller.diagnostics.firstUsableMs,
            'switches': [
              for (final item in controller.diagnostics.switches) {'map': item.map, 'milliseconds': item.milliseconds},
            ],
            'coldAreas': [
              for (final item in controller.diagnostics.coldAreas) {'map': item.map, 'milliseconds': item.milliseconds},
            ],
            'records': records,
          })}\n',
        );
      });
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      expect(controller.cache.bytes, 0);
    },
    timeout: const Timeout(Duration(minutes: 20)),
  );
}
