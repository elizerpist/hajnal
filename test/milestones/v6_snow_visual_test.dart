import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/domain/style_definitions.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/milestones/application/water_board_store.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_frame.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';
import 'package:hajnal/features/milestones/presentation/station_card.dart';
import 'package:hajnal/features/milestones/presentation/water_board_view.dart';

const _photo = 'assets/artwork/milestones/rewards/fenyszovo_aurora.png';
const _card = 'assets/artwork/milestones/rewards/fenyszovo_aurora_card.png';
const _guard = Color(0xffff00ff);
const _solid = Color(0xff00cc44);
const _boundary = Key('v6-snow-capture');

class _SnowBoard implements WaterBoardStore {
  _SnowBoard(this.size, this.perspective);
  final int size;
  final bool perspective;
  @override
  Future<WaterState> load() async => WaterState(
    {},
    const [
      WaterTile(3, 7, TileType.straight, 0),
      WaterTile(4, 7, TileType.straight, 0),
      WaterTile(5, 7, TileType.straight, 0),
    ],
    stations: {
      'lookout': const StationState('lookout', Cell(2, 7), 1, true),
      'fenyszovo': StationState('fenyszovo', Cell(6, 8 - size), size, true),
    },
    earnedRewards: {'fenyszovo_aurora'},
    perspective: perspective,
    extended: true,
    showStationCards: false,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SolidBundle extends CachingAssetBundle {
  _SolidBundle(this.bytes);
  final ByteData bytes;
  @override
  Future<ByteData> load(String key) =>
      key == _card ? Future.value(bytes) : rootBundle.load(key);
}

Future<ByteData> _solidImage() async {
  final picture = ui.PictureRecorder();
  Canvas(picture).drawColor(_solid, BlendMode.src);
  final image = await picture.endRecording().toImage(96, 96);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  image.dispose();
  return bytes;
}

Future<(ui.Image, Uint8List)> _capture(
  WidgetTester tester,
  String name, {
  double dpr = 1,
}) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_boundary),
  );
  final image = await boundary.toImage(pixelRatio: dpr);
  final rgba = (await image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  ))!.buffer.asUint8List();
  if (Platform.environment.containsKey('V6_SNOW_CAPTURE')) {
    await Directory('evidence/v6-snow').create(recursive: true);
    final png = (await image.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List();
    await File('evidence/v6-snow/$name.png').writeAsBytes(png);
  }
  return (image, rgba);
}

List<int> _pixel(Uint8List rgba, int width, int x, int y) =>
    rgba.sublist((y * width + x) * 4, (y * width + x) * 4 + 4);

// Physical pixels fully inside the picture side of the frame, within 1.5 px
// of its ideal inner RRect. Group every edge and rounded corner separately.
Map<String, List<(int, int)>> _innerBand(double dpr, int width, int height) {
  final outer = Rect.fromLTWH(16 * dpr, 16 * dpr, 32 * dpr, 32 * dpr);
  final inner = RRect.fromRectAndRadius(
    outer,
    Radius.circular(7 * dpr),
  ).deflate(1.5 * dpr);
  final deeper = inner.deflate(1.5);
  final result = <String, List<(int, int)>>{
    for (final section in [
      'top',
      'right',
      'bottom',
      'left',
      'top-left',
      'top-right',
      'bottom-left',
      'bottom-right',
    ])
      section: [],
  };
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final center = Offset(x + .5, y + .5);
      if (deeper.contains(center) ||
          !inner.contains(Offset(x.toDouble(), y.toDouble())) ||
          !inner.contains(Offset(x + 1.0, y.toDouble())) ||
          !inner.contains(Offset(x.toDouble(), y + 1.0)) ||
          !inner.contains(Offset(x + 1.0, y + 1.0))) {
        continue;
      }
      final vertical = center.dy < outer.top + 7 * dpr
          ? 'top'
          : center.dy > outer.bottom - 7 * dpr
          ? 'bottom'
          : '';
      final horizontal = center.dx < outer.left + 7 * dpr
          ? 'left'
          : center.dx > outer.right - 7 * dpr
          ? 'right'
          : '';
      final section = vertical.isNotEmpty && horizontal.isNotEmpty
          ? '$vertical-$horizontal'
          : vertical.isNotEmpty
          ? vertical
          : horizontal;
      if (!result.containsKey(section)) {
        throw StateError('Unexpected inner band pixel ($x,$y)');
      }
      result[section]!.add((x, y));
    }
  }
  return result;
}

/// A one-physical-pixel surface gap immediately inside the actual frame.
Future<ByteData> _photoWithGap(double dpr, Color surface) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(surface, BlendMode.src);
  final inset = (1.5 + 1 / dpr) * 3;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTRB(inset, inset, 96 - inset, 96 - inset),
      Radius.circular((7 - 1.5 - 1 / dpr) * 3),
    ),
    Paint()..color = _solid,
  );
  final image = await recorder.endRecording().toImage(96, 96);
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
  image.dispose();
  return bytes;
}

void main() {
  for (final size in [1, 2, 3]) {
    for (final perspective in [false, true]) {
      testWidgets(
        'snowy $size×$size weaver renders in ${perspective ? '3D' : '2D'}',
        (tester) async {
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(const MaterialApp(home: SizedBox()));
          final catalog = (await tester.runAsync(() async {
            final loaded = await ForestCatalog.load();
            await prepareForestAssets(
              tester.element(find.byType(SizedBox)),
              loaded,
            );
            return loaded;
          }))!;
          final art = catalog.artworks['fenyszovo_${size}x$size']!;
          expect(art.ground, endsWith('fenyszovo_${size}x${size}_ground.svg'));
          expect(
            File(art.ground).readAsStringSync(),
            contains('snow-in-sheltered-ground'),
          );
          final controller = WaterController(_SnowBoard(size, perspective));
          await controller.refresh();
          final projection = perspective
              ? BoardProjection.perspective()
              : BoardProjection.flat();
          final station = controller.state!.stations['fenyszovo']!;
          final camera = BoardCamera(
            viewport: const Rect.fromLTWH(0, 0, 350, 350),
            calibrationSide: 350,
            zoom: size == 1
                ? 2
                : size == 2
                ? 1.5
                : 1,
            worldFocus: Offset(
              station.anchor.column + size / 2,
              station.anchor.row + size / 2,
            ),
            viewportFocus: const Offset(175, 175),
            projection: projection,
          );
          final frame = BoardFrame.capture(controller, 350, camera: camera);
          expect(frame.stationAccess['fenyszovo'], isTrue);
          await tester.pumpWidget(
            MaterialApp(
              theme: hajnalTheme(),
              home: Center(
                child: RepaintBoundary(
                  key: _boundary,
                  child: SizedBox.square(
                    dimension: 350,
                    child: WaterBoardView(
                      controller: controller,
                      onOpenCinema: () {},
                      preparedCatalog: catalog,
                      frame: frame,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final (image, rgba) = (await tester.runAsync(
            () => _capture(
              tester,
              'fenyszovo-$size-${perspective ? '3d' : '2d'}',
            ),
          ))!;
          final world = Rect.fromLTWH(
            station.anchor.column.toDouble(),
            station.anchor.row.toDouble(),
            size.toDouble(),
            size.toDouble(),
          );
          final stationPath = Path()
            ..addPolygon([
              camera.project(world.topLeft),
              camera.project(world.topRight),
              camera.project(world.bottomRight),
              camera.project(world.bottomLeft),
            ], true);
          var paleSnowPixels = 0;
          for (var y = 0; y < image.height; y++) {
            for (var x = 0; x < image.width; x++) {
              if (!stationPath.contains(Offset(x + .5, y + .5))) continue;
              final p = _pixel(rgba, image.width, x, y);
              if (p[0] >= 205 &&
                  p[1] >= 215 &&
                  p[2] >= 198 &&
                  p[1] >= p[0] &&
                  (p[0] - p[2]).abs() <= 25) {
                paleSnowPixels++;
              }
            }
          }
          expect(
            paleSnowPixels,
            greaterThan(3),
            reason: 'cold pale snow is actually rendered inside the station',
          );
          expect(tester.takeException(), isNull);
          image.dispose();
          await tester.pumpWidget(const SizedBox());
          await controller.close();
          controller.dispose();
        },
      );
    }
  }

  testWidgets('real weaver reward covers every physical edge', (tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(scaffoldBackgroundColor: _guard),
        home: const RepaintBoundary(
          key: _boundary,
          child: RewardPage(asset: _photo),
        ),
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(_photo),
        tester.element(find.byType(RewardPage)),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.cover);
    final (image, rgba) = (await tester.runAsync(
      () => _capture(tester, 'jutalom-fullscreen'),
    ))!;
    for (var x = 0; x < image.width; x++) {
      expect(_pixel(rgba, image.width, x, 0), isNot([255, 0, 255, 255]));
      expect(
        _pixel(rgba, image.width, x, image.height - 1),
        isNot([255, 0, 255, 255]),
      );
    }
    for (var y = 0; y < image.height; y++) {
      expect(_pixel(rgba, image.width, 0, y), isNot([255, 0, 255, 255]));
      expect(
        _pixel(rgba, image.width, image.width - 1, y),
        isNot([255, 0, 255, 255]),
      );
    }
    expect(find.text('Fényszövő'), findsNothing);
    expect(tester.takeException(), isNull);
    image.dispose();
  });

  testWidgets('weaver card has no one-physical-pixel surface ring', (
    tester,
  ) async {
    final bytes = (await tester.runAsync(_solidImage))!;
    final style = HajnalStyle(StyleDefinitions.defaults());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final dpr in [1.0, 2.625, 3.0]) {
      for (final active in [false, true]) {
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = Size(64 * dpr, 64 * dpr);
        await tester.pumpWidget(
          DefaultAssetBundle(
            bundle: _SolidBundle(bytes),
            child: MaterialApp(
              home: RepaintBoundary(
                key: _boundary,
                child: ColoredBox(
                  color: _guard,
                  child: Stack(
                    children: [
                      StationCardArt(
                        card: StationCardPlacement(
                          StationCardSpec(
                            'fenyszovo',
                            Offset.zero,
                            _card,
                            active,
                            'Fényszövő',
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
            const AssetImage(_card),
            tester.element(find.byType(StationCardArt)),
          ),
        );
        await tester.pumpAndSettle();
        final (image, rgba) = (await tester.runAsync(
          () => _capture(
            tester,
            'kartya-${active ? 'szines' : 'szurke'}-$dpr',
            dpr: dpr,
          ),
        ))!;
        final expected = active ? [0, 204, 68, 255] : [151, 151, 151, 255];
        final lo = (16 * dpr).ceil();
        final hi = (48 * dpr).floor();
        final middle = (32 * dpr).floor();
        final surface = style.color('surface').toARGB32();
        for (var i = lo; i < hi; i++) {
          for (final p in [
            _pixel(rgba, image.width, i, middle),
            _pixel(rgba, image.width, middle, i),
          ]) {
            final argb = (p[3] << 24) | (p[0] << 16) | (p[1] << 8) | p[2];
            expect(
              argb,
              isNot(surface),
              reason: 'no surface-colored ring on the physical pixel grid',
            );
          }
          if (i >= lo + (1.5 * dpr).ceil() + 1 &&
              i < hi - (1.5 * dpr).ceil() - 1) {
            expect(_pixel(rgba, image.width, i, middle), expected);
            expect(_pixel(rgba, image.width, middle, i), expected);
          }
        }
        for (final entry in _innerBand(
          dpr,
          image.width,
          image.height,
        ).entries) {
          expect(
            entry.value,
            isNotEmpty,
            reason: 'measure ${entry.key} at $dpr DPR',
          );
          for (final (x, y) in entry.value) {
            expect(
              _pixel(rgba, image.width, x, y),
              expected,
              reason:
                  '$dpr DPR ${active ? 'color' : 'gray'} ${entry.key} pixel ($x,$y)',
            );
          }
        }
        expect(tester.takeException(), isNull);
        image.dispose();
        await tester.pumpWidget(const SizedBox());
        PaintingBinding.instance.imageCache.clear();
      }
    }
  });

  testWidgets('one physical pixel gap is detected on every edge and corner', (
    tester,
  ) async {
    final style = HajnalStyle(StyleDefinitions.defaults());
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final dpr in [1.0, 2.625, 3.0]) {
      for (final active in [false, true]) {
        final bytes = (await tester.runAsync(
          () => _photoWithGap(dpr, style.color('surface')),
        ))!;
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = Size(64 * dpr, 64 * dpr);
        await tester.pumpWidget(
          DefaultAssetBundle(
            bundle: _SolidBundle(bytes),
            child: MaterialApp(
              home: RepaintBoundary(
                key: _boundary,
                child: ColoredBox(
                  color: _guard,
                  child: Stack(
                    children: [
                      StationCardArt(
                        card: StationCardPlacement(
                          StationCardSpec(
                            'fenyszovo',
                            Offset.zero,
                            _card,
                            active,
                            'Fényszövő',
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
            const AssetImage(_card),
            tester.element(find.byType(StationCardArt)),
          ),
        );
        await tester.pumpAndSettle();
        final (image, rgba) = (await tester.runAsync(
          () => _capture(tester, 'kartya-negative-$active-$dpr', dpr: dpr),
        ))!;
        final expected = active ? [0, 204, 68, 255] : [151, 151, 151, 255];
        for (final entry in _innerBand(
          dpr,
          image.width,
          image.height,
        ).entries) {
          final defects = entry.value.where((point) {
            final pixel = _pixel(rgba, image.width, point.$1, point.$2);
            return !List.generate(
              4,
              (i) => pixel[i] == expected[i],
            ).every((match) => match);
          });
          expect(
            defects,
            isNotEmpty,
            reason: 'negative control detects ${entry.key} at $dpr DPR',
          );
        }
        expect(tester.takeException(), isNull);
        image.dispose();
        await tester.pumpWidget(const SizedBox());
        PaintingBinding.instance.imageCache.clear();
      }
    }
  });
}
