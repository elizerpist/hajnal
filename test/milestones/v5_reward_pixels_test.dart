import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/domain/style_definitions.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';

const _guard = Color(0xffff00ff);
const _photo = Color(0xff00cc44);
const _capture = Key('baseline-capture');

class _PhotoBundle extends CachingAssetBundle {
  _PhotoBundle(this.asset, this.bytes);
  final String asset;
  final ByteData bytes;
  @override
  Future<ByteData> load(String key) =>
      key == asset ? Future.value(bytes) : rootBundle.load(key);
}

Future<ByteData> _solid(int width, int height, {bool circle = false}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(_photo, BlendMode.src);
  if (circle) {
    canvas.drawCircle(
      Offset(width / 2, height / 2),
      width / 10,
      Paint()..color = const Color(0xff0000ff),
    );
  }
  final image = await recorder.endRecording().toImage(width, height);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  image.dispose();
  return bytes;
}

Future<Map<String, Object>> _save(
  WidgetTester tester,
  String name,
  double dpr,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_capture),
  );
  final image = await boundary.toImage(pixelRatio: dpr);
  final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final pixels = rgba.buffer.asUint8List();
  List<int> pixel(int x, int y) =>
      pixels.sublist((y * image.width + x) * 4, (y * image.width + x) * 4 + 4);
  final result = <String, Object>{
    'physicalSize': [image.width, image.height],
    'dpr': dpr,
    'edges': {
      'top': [for (var x = 0; x < image.width; x++) pixel(x, 0)],
      'bottom': [
        for (var x = 0; x < image.width; x++) pixel(x, image.height - 1),
      ],
      'left': [for (var y = 0; y < image.height; y++) pixel(0, y)],
      'right': [
        for (var y = 0; y < image.height; y++) pixel(image.width - 1, y),
      ],
    },
    'cornerDiagonals': name.startsWith('card')
        ? {
            'topLeft': [for (var i = 0; i < image.width ~/ 2; i++) pixel(i, i)],
            'topRight': [
              for (var i = 0; i < image.width ~/ 2; i++)
                pixel(image.width - 1 - i, i),
            ],
            'bottomLeft': [
              for (var i = 0; i < image.width ~/ 2; i++)
                pixel(i, image.height - 1 - i),
            ],
            'bottomRight': [
              for (var i = 0; i < image.width ~/ 2; i++)
                pixel(image.width - 1 - i, image.height - 1 - i),
            ],
          }
        : {},
    'centerHorizontal': [
      for (var x = 0; x < image.width; x++) pixel(x, image.height ~/ 2),
    ],
    'centerVertical': [
      for (var y = 0; y < image.height; y++) pixel(image.width ~/ 2, y),
    ],
  };
  await File(
    'evidence/v5-fixed/$name.png',
  ).writeAsBytes(png.buffer.asUint8List());
  image.dispose();
  return result;
}

void main() {
  testWidgets(
    'RewardPage cover and StationCardArt have no exposed background or surface ring',
    (tester) async {
      final results = <String, Object>{};
      Directory('evidence/v5-fixed').createSync(recursive: true);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final entry in [
        ('rambo_panda', 1440, 3200),
        ('holdsteg_nagy_fogas', 1080, 2412),
        ('kilato_hajnal', 1080, 2412),
        ('fenyszovo_aurora', 1080, 2412),
      ]) {
        final asset = 'assets/artwork/milestones/rewards/${entry.$1}.png';
        final bytes = await tester.runAsync(() => _solid(entry.$2, entry.$3));
        for (final physical in [
          const Size(920, 2048),
          const Size(900, 1600),
          const Size(900, 2000),
          const Size(1600, 900),
        ]) {
          for (final synthetic in [false, true]) {
            if (!synthetic && physical != const Size(920, 2048)) continue;
            const dpr = 2.625;
            tester.view.devicePixelRatio = dpr;
            tester.view.physicalSize = physical;
            final name =
                'reward-${entry.$1}-${synthetic ? 'solid' : 'real'}-${physical.width.toInt()}x${physical.height.toInt()}';
            final child = MaterialApp(
              theme: ThemeData(scaffoldBackgroundColor: _guard),
              home: RepaintBoundary(
                key: _capture,
                child: MediaQuery(
                  data: MediaQueryData(
                    size: physical / dpr,
                    padding: const EdgeInsets.only(top: 28, bottom: 24),
                  ),
                  child: RewardPage(asset: asset),
                ),
              ),
            );
            await tester.pumpWidget(
              synthetic
                  ? DefaultAssetBundle(
                      bundle: _PhotoBundle(asset, bytes!),
                      child: child,
                    )
                  : child,
            );
            await tester.runAsync(
              () => precacheImage(
                AssetImage(asset),
                tester.element(find.byType(RewardPage)),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final fitted = applyBoxFit(
              BoxFit.cover,
              Size(entry.$2.toDouble(), entry.$3.toDouble()),
              physical,
            );
            final rect = Alignment.center.inscribe(
              fitted.destination,
              Offset.zero & physical,
            );
            final data = (await tester.runAsync(
              () => _save(tester, name, dpr),
            ))!;
            data['sourceSize'] = [entry.$2, entry.$3];
            final sourceRect = Alignment.center.inscribe(
              fitted.source,
              Offset.zero & Size(entry.$2.toDouble(), entry.$3.toDouble()),
            );
            data['sourceCropRect'] = [
              sourceRect.left,
              sourceRect.top,
              sourceRect.right,
              sourceRect.bottom,
            ];
            expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.cover);
            data['coverPaintRectPhysical'] = [
              rect.left,
              rect.top,
              rect.right,
              rect.bottom,
            ];
            results[name] = data;
            final edges = data['edges']! as Map<String, Object>;
            for (final edge in edges.values.cast<List>()) {
              expect(
                edge
                    .where((p) => p[0] == 255 && p[1] == 0 && p[2] == 255)
                    .length,
                0,
                reason: 'Cover must leave no exposed background',
              );
            }
            await tester.pumpWidget(const SizedBox());
            PaintingBinding.instance.imageCache.clear();
          }
        }
      }
      for (final physical in [
        const Size(920, 2048),
        const Size(900, 1600),
        const Size(900, 2000),
        const Size(1600, 900),
      ]) {
        const dpr = 2.625;
        for (final isSvg in [false, true]) {
          final asset = 'assets/v5_pixel_probe.${isSvg ? 'svg' : 'png'}';
          final bytes = ByteData.sublistView(
            Uint8List.fromList(
              utf8.encode(
                '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="320"><rect width="320" height="320" fill="#00cc44"/><circle cx="160" cy="160" r="32" fill="#0000ff"/></svg>',
              ),
            ),
          );
          final imageBytes = isSvg
              ? bytes
              : (await tester.runAsync(() => _solid(320, 320, circle: true)))!;
          tester.view.devicePixelRatio = dpr;
          tester.view.physicalSize = physical;
          var presented = 0;
          await tester.pumpWidget(
            DefaultAssetBundle(
              bundle: _PhotoBundle(asset, imageBytes),
              child: MaterialApp(
                theme: ThemeData(scaffoldBackgroundColor: _guard),
                home: RepaintBoundary(
                  key: _capture,
                  child: RewardPage(
                    asset: asset,
                    isSvg: isSvg,
                    onPresented: () => presented++,
                  ),
                ),
              ),
            ),
          );
          for (var i = 0; i < 50 && presented == 0; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump();
          }
          await tester.pumpAndSettle();
          expect(presented, 1);
          final name =
              'reward-${isSvg ? 'svg' : 'png'}-circle-${physical.width.toInt()}x${physical.height.toInt()}';
          final data = (await tester.runAsync(() => _save(tester, name, dpr)))!;
          for (final edge
              in (data['edges']! as Map<String, Object>).values.cast<List>()) {
            expect(
              edge.where((p) => p[0] == 255 && p[1] == 0 && p[2] == 255),
              isEmpty,
            );
          }
          int blueDiameter(String axis) => (data[axis]! as List<List<int>>)
              .where((p) => p[2] > 250 && p[0] < 5 && p[1] < 5)
              .length;
          expect(
            (blueDiameter('centerHorizontal') - blueDiameter('centerVertical'))
                .abs(),
            lessThanOrEqualTo(2),
            reason: 'Square-source circle remains circular under cover',
          );
          results[name] = data;
          await tester.pumpWidget(const SizedBox());
        }
      }
      const asset = 'assets/artwork/milestones/rewards/rambo_panda_card.png';
      final bytes = await tester.runAsync(() => _solid(96, 96));
      final style = HajnalStyle(StyleDefinitions.defaults());
      for (final dpr in [1.0, 2.0, 2.625, 3.0]) {
        for (final active in [true, false]) {
          tester.view.devicePixelRatio = dpr;
          tester.view.physicalSize = Size(64 * dpr, 64 * dpr);
          final name = 'card-${active ? 'color' : 'gray'}-$dpr';
          await tester.pumpWidget(
            DefaultAssetBundle(
              bundle: _PhotoBundle(asset, bytes!),
              child: MaterialApp(
                home: RepaintBoundary(
                  key: _capture,
                  child: ColoredBox(
                    color: _guard,
                    child: Stack(
                      children: [
                        StationCardArt(
                          card: StationCardPlacement(
                            StationCardSpec(
                              'probe',
                              Offset.zero,
                              asset,
                              active,
                              'Probe',
                            ),
                            const Rect.fromLTWH(16, 16, 32, 32),
                            const Rect.fromLTWH(8, 8, 48, 48),
                          ),
                          style: style,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(
            () => precacheImage(
              AssetImage(asset),
              tester.element(find.byType(StationCardArt)),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final data = (await tester.runAsync(() => _save(tester, name, dpr)))!;
          data['outerRectPhysical'] = [16 * dpr, 16 * dpr, 48 * dpr, 48 * dpr];
          data['imageRectPhysical'] = [16 * dpr, 16 * dpr, 48 * dpr, 48 * dpr];
          data['surfaceArgb'] = style.color('surface').toARGB32();
          final inner = RRect.fromRectAndRadius(
            Rect.fromLTWH(16 * dpr, 16 * dpr, 32 * dpr, 32 * dpr),
            Radius.circular(7 * dpr),
          ).deflate(1.5 * dpr + .75);
          final expectedPhoto = active
              ? [0, 204, 68, 255]
              : [151, 151, 151, 255];
          for (final axis in ['centerHorizontal', 'centerVertical']) {
            final line = data[axis]! as List<List<int>>;
            for (var i = 0; i < line.length; i++) {
              final point = axis == 'centerHorizontal'
                  ? Offset(i + .5, 32 * dpr + .5)
                  : Offset(32 * dpr + .5, i + .5);
              if (inner.contains(point)) {
                expect(
                  line[i],
                  expectedPhoto,
                  reason: '$name $axis inside frame must be photo',
                );
              }
            }
          }
          final diagonals = data['cornerDiagonals']! as Map<String, Object>;
          final physicalSide = (64 * dpr).round();
          for (final corner in diagonals.entries) {
            final line = corner.value as List<List<int>>;
            for (var i = 0; i < line.length; i++) {
              final x = corner.key.endsWith('Right') ? physicalSide - 1 - i : i;
              final y = corner.key.startsWith('bottom')
                  ? physicalSide - 1 - i
                  : i;
              if (inner.contains(Offset(x + .5, y + .5))) {
                expect(
                  line[i],
                  expectedPhoto,
                  reason: '$name ${corner.key} inside frame must be photo',
                );
              }
            }
          }

          data['borderArgb'] = style.color('accent').toARGB32();
          {
            final surface = style.color('surface').toARGB32();
            final cornerLines =
                (data['cornerDiagonals']! as Map<String, Object>).values
                    .cast<List<List<int>>>();
            for (final line in cornerLines) {
              expect(
                line.any((p) => p[0] == 254 && p[1] == 249 && p[2] == 250),
                isFalse,
                reason: '$name corner has no surface ring',
              );
            }
            for (final axis in ['centerHorizontal', 'centerVertical']) {
              final line = data[axis]! as List<List<int>>;
              for (final half in [
                line.take(line.length ~/ 2),
                line.skip(line.length ~/ 2),
              ]) {
                expect(
                  half.any(
                    (p) =>
                        ((p[3] << 24) | (p[0] << 16) | (p[1] << 8) | p[2]) ==
                        surface,
                  ),
                  isFalse,
                  reason: '$name $axis has no pure surface gap',
                );
              }
            }
          }
          results[name] = data;
          await tester.pumpWidget(const SizedBox());
          PaintingBinding.instance.imageCache.clear();
        }
      }
      await tester.runAsync(
        () => File(
          'evidence/v5-fixed/measurements.json',
        ).writeAsString(jsonEncode(results)),
      );
    },
  );
}
