import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/water_view_data.dart';
import 'package:hajnal/features/milestones/presentation/board_camera.dart';
import 'package:hajnal/features/milestones/presentation/board_projection.dart';
import 'package:hajnal/features/milestones/presentation/forest_picture_catalog.dart';
import 'package:hajnal/features/milestones/presentation/dusk_materials.dart';
import 'package:hajnal/features/milestones/presentation/forest_terrain.dart';
import 'package:hajnal/features/milestones/presentation/map_artwork_theme.dart';
import 'support/board_test_helpers.dart';

final seamOutput =
    Platform.environment['RENDER_SEAM_OUTPUT'] ??
    'evidence/osveny-render-refactor/seams';

const basicRoad = 'assets/artwork/milestones/sea/road_straight.svg';
const basicGround = 'assets/artwork/milestones/sea/sand_base.svg';

const pieces = [
  ForestPiece(Cell(3, 4), 'garden_cinema_3x3'),
  ForestPiece(Cell(6, 4), 'vampirkastely_3x3'),
  ForestPiece(Cell(9, 4), 'holdsteg_3x3'),
  ForestPiece(Cell(4, 7), 'straight_meadow'),
  ForestPiece(Cell(5, 7), 'curve_meadow'),
  ForestPiece(Cell(6, 7), 'straight_gorge'),
];

class MaskPainter extends CustomPainter {
  MaskPainter(this.geometry, this.camera, this.edges);
  final ForestGeometry geometry;
  final BoardCamera camera;
  final bool edges;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xff27366e), BlendMode.src);
    canvas.transform(camera.matrix.storage);
    canvas.scale(1 / 128);
    canvas.drawPath(geometry.land, Paint()..color = const Color(0xff85955d));
    if (edges) {
      for (final fragment in geometry.fragments) {
        final edgePaint = Paint()
          ..color = Colors.pink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawPath(fragment.land.shift(fragment.origin), edgePaint);
        for (final part in fragment.landParts) {
          canvas.drawRect(part.clip.shift(fragment.origin), edgePaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant MaskPainter oldDelegate) => true;
}

class TextureOracle extends CustomPainter {
  TextureOracle(this.geometry, this.camera, this.materials);
  final ForestGeometry geometry;
  final BoardCamera camera;
  final DuskMaterials materials;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xff27366e), BlendMode.src);
    canvas.transform(camera.matrix.storage);
    canvas.scale(1 / 128);
    canvas.drawPath(geometry.land, materials.meadow());
  }

  @override
  bool shouldRepaint(covariant TextureOracle oldDelegate) => true;
}

Future<void> saveImage(ui.Image image, String name, {Rect? crop}) async {
  if (Platform.environment['RENDER_SEAM_EVIDENCE'] != '1') return;
  ui.Image target = image;
  if (crop != null) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      crop,
      Rect.fromLTWH(0, 0, crop.width, crop.height),
      Paint(),
    );
    final picture = recorder.endRecording();
    target = await picture.toImage(crop.width.toInt(), crop.height.toInt());
    picture.dispose();
  }
  final bytes = (await target.toByteData(format: ui.ImageByteFormat.png))!;
  await File('$seamOutput/$name.png').writeAsBytes(bytes.buffer.asUint8List());
  if (crop != null) target.dispose();
}

bool waterLike(Uint8List b, int i) =>
    b[i + 2] > b[i] + 15 && b[i + 2] > b[i + 1] + 15;

bool sameColor(Uint8List bytes, int i, List<int> rgb) =>
    bytes[i] == rgb[0] && bytes[i + 1] == rgb[1] && bytes[i + 2] == rgb[2];

// The oracle deliberately uses exact colors and an eroded interior so edges
// cannot turn antialiasing into a false dry-land failure.
(int, int) solidMaskDefects(
  Uint8List mask,
  Uint8List observed,
  int width,
  int height,
) {
  const grass = [133, 149, 93];
  const water = [39, 54, 110];
  var gaps = 0, filled = 0;
  for (var y = 2; y < height - 2; y++) {
    for (var x = 2; x < width - 2; x++) {
      final i = (y * width + x) * 4;
      if (sameColor(mask, i, grass) &&
          sameColor(mask, i - 8, grass) &&
          sameColor(mask, i + 8, grass) &&
          sameColor(mask, i - 8 * width, grass) &&
          sameColor(mask, i + 8 * width, grass) &&
          sameColor(observed, i, water)) {
        gaps++;
      }
      if (sameColor(mask, i, water) && sameColor(observed, i, grass)) filled++;
    }
  }
  return (gaps, filled);
}

int waterLikeInside(Uint8List mask, Uint8List observed, int width, int height) {
  const grass = [133, 149, 93];
  var count = 0;
  for (var y = 2; y < height - 2; y++) {
    for (var x = 2; x < width - 2; x++) {
      final i = (y * width + x) * 4;
      if (sameColor(mask, i, grass) &&
          sameColor(mask, i - 8, grass) &&
          sameColor(mask, i + 8, grass) &&
          sameColor(mask, i - 8 * width, grass) &&
          sameColor(mask, i + 8 * width, grass) &&
          waterLike(observed, i)) {
        count++;
      }
    }
  }
  return count;
}

bool grassLike(Uint8List p, int i) =>
    p[i] > p[i + 2] + 8 && p[i + 1] > p[i + 2] + 8;

bool gapCandidate(Uint8List m, Uint8List p, int i, int width) {
  const grass = [133, 149, 93];
  return sameColor(m, i, grass) &&
      sameColor(m, i - 8, grass) &&
      sameColor(m, i + 8, grass) &&
      sameColor(m, i - 8 * width, grass) &&
      sameColor(m, i + 8 * width, grass) &&
      p[i + 2] > p[i] + 5 &&
      p[i + 2] > p[i + 1] + 5 &&
      grassLike(p, i - 4) &&
      grassLike(p, i + 4);
}

int grassGapCandidates(Uint8List m, Uint8List p, int width, int height) {
  var count = 0;
  for (var y = 2; y < height - 2; y++) {
    for (var x = 2; x < width - 2; x++) {
      if (gapCandidate(m, p, (y * width + x) * 4, width)) count++;
    }
  }
  return count;
}

void main() {
  testWidgets('ForestGround fixed fixture captures and solid-mask negative controls', (
    tester,
  ) async {
    const dpr = 2.75;
    const size = 420.0;
    tester.view.devicePixelRatio = dpr;
    tester.view.physicalSize = const Size(size * dpr, size * dpr);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final catalog = (await tester.runAsync(() => ForestCatalog.load()))!;
    final pictures = ForestPictureCatalog();
    final materialOnly = ForestPictureCatalog();
    addTearDown(pictures.dispose);
    addTearDown(materialOnly.dispose);
    late Future<Set<String>?> pictureRequest;
    await tester.runAsync(() async {
      await catalog.prepareTemplates(pieces.map((p) => p.artworkId).toSet());
      await pictures.prepareDuskMaterials();
      await materialOnly.prepareDuskMaterials();
      pictureRequest = pictures.prepareAvailable({
        for (final theme in MapArtworkTheme.values) theme.asset(basicRoad),
        for (final theme in MapArtworkTheme.values) theme.asset(basicGround),
        for (final theme in MapArtworkTheme.values)
          for (final piece in pieces)
            theme.groundAsset(catalog.artworks[piece.artworkId]!.ground),
      });
    });
    final failed = await finishBoardWork(tester, pictureRequest);
    expect(failed, isEmpty);
    final geometry = ForestBlockCache().resolve(catalog, pieces);
    final basicGeometry = ForestBlockCache().resolve(
      catalog,
      pieces.take(3).toList(),
      occupied: pieces.skip(3).map((piece) => piece.cell).toSet(),
    );
    final dusk = ForestCatalog.fromJson(
      jsonDecode(
            File(
              'assets/artwork/milestones/dusk/catalog.json',
            ).readAsStringSync(),
          )
          as Map<String, dynamic>,
    );
    Directory(seamOutput).createSync(recursive: true);
    final key = GlobalKey();
    for (final scenario in [
      (
        name: '3d-z075',
        perspective: true,
        zoom: .75,
        theme: MapArtworkTheme.dusk,
      ),
      (
        name: '3d-dock',
        perspective: true,
        zoom: 1.0,
        theme: MapArtworkTheme.dusk,
      ),
      (
        name: '3d-z117',
        perspective: true,
        zoom: 1.17,
        theme: MapArtworkTheme.dusk,
      ),
      (
        name: '2d-dusk',
        perspective: false,
        zoom: 1.0,
        theme: MapArtworkTheme.dusk,
      ),
      (
        name: '3d-basic',
        perspective: true,
        zoom: 1.0,
        theme: MapArtworkTheme.dusk,
      ),
      (
        name: '3d-classic',
        perspective: true,
        zoom: 1.0,
        theme: MapArtworkTheme.classic,
      ),
    ]) {
      final scene = scenario.name == '3d-basic' ? basicGeometry : geometry;
      final projection = scenario.perspective
          ? BoardProjection.perspective()
          : BoardProjection.flat();
      final camera = BoardCamera(
        viewport: const Rect.fromLTWH(0, 0, size, size),
        calibrationSide: size,
        worldFocus: scenario.name == '3d-dock'
            ? const Offset(10.3, 5.0)
            : const Offset(7.23, 5.41),
        viewportFocus: const Offset(210.35, 210.65),
        projection: projection,
        zoom: scenario.zoom,
        constrainZoomOut: false,
      );
      final captures = <String, Uint8List>{};
      final retained = <String, ui.Image>{};
      for (final diagnostic in [
        'old',
        'new',
        if (scenario.theme == MapArtworkTheme.dusk) ...[
          'probe-old',
          'probe-new',
        ],
        if (scenario.theme == MapArtworkTheme.dusk) 'texture-oracle',
        'solid-mask',
        'fragment-edges',
      ]) {
        final reports = <Map<String, Object?>>[];
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: key,
              child: SizedBox.square(
                dimension: size,
                child:
                    diagnostic == 'old' ||
                        diagnostic == 'new' ||
                        diagnostic.startsWith('probe-')
                    ? Stack(
                        children: [
                          const Positioned.fill(
                            child: ColoredBox(color: Color(0xff27366e)),
                          ),
                          Positioned.fill(
                            child: ForestGround(
                              geometry: scene,
                              basicPieces: scenario.name == '3d-basic'
                                  ? [
                                      for (final piece in pieces.skip(3))
                                        (
                                          cell: piece.cell,
                                          road: basicRoad,
                                          turns: piece.turns,
                                          preview: false,
                                        ),
                                    ]
                                  : const [],
                              usePreparedTerrain:
                                  diagnostic == 'new' ||
                                  diagnostic == 'probe-new',
                              onPictureStats: reports.add,
                              origin: const Cell(0, 0),
                              projection: projection,
                              perspective: scenario.perspective,
                              camera: camera,
                              svgPictures: diagnostic.startsWith('probe-')
                                  ? materialOnly
                                  : pictures,
                              theme: scenario.theme,
                              themePalette:
                                  scenario.theme == MapArtworkTheme.dusk
                                  ? dusk.palette
                                  : catalog.palette,
                              showBackground: false,
                            ),
                          ),
                        ],
                      )
                    : CustomPaint(
                        painter: diagnostic == 'texture-oracle'
                            ? TextureOracle(
                                scene,
                                camera,
                                materialOnly.duskMaterials!,
                              )
                            : MaskPainter(
                                scene,
                                camera,
                                diagnostic == 'fragment-edges',
                              ),
                      ),
              ),
            ),
          ),
        );
        await tester.pump();
        if ((diagnostic == 'new' || diagnostic == 'probe-new') &&
            scenario.theme == MapArtworkTheme.dusk) {
          expect(
            reports.any((r) => r['terrain_mode'] == 'prepared'),
            isTrue,
            reason: 'new renderer must actually use prepared terrain',
          );
          stdout.writeln(
            '${scenario.name} $diagnostic prepared-stats=$reports',
          );
        }
        await tester.runAsync(() async {
          final image = await tester
              .renderObject<RenderRepaintBoundary>(find.byKey(key))
              .toImage(pixelRatio: dpr);
          final pixels = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          captures[diagnostic] = Uint8List.fromList(pixels);
          if (diagnostic == 'solid-mask') {
            if (scenario.theme == MapArtworkTheme.dusk) {
              final oracle = captures['texture-oracle']!;
              final old = captures['probe-old']!, next = captures['probe-new']!;
              var waterSamples = 0, changedWater = 0, bridgeCut = 0;
              final waterDifferences = <String>[];
              var changedBridgeCut = 0,
                  changedDockGate = 0,
                  changedFarFromLand = 0;
              var maxNearestLand = 0;
              const maskGrass = [133, 149, 93];
              int? bridgeSample;
              final gorgeCuts = catalog.artworks['straight_gorge']!.waterCuts
                  .map(parseForestPath)
                  .toList();
              final regions = <String, int>{
                'cinema': 0,
                'castle': 0,
                'dock': 0,
                'bridge': 0,
                'dock-gate': 0,
                'exterior': 0,
              };
              for (var y = 4; y < image.height - 4; y += 4) {
                for (var x = 4; x < image.width - 4; x += 4) {
                  final i = (y * image.width + x) * 4;
                  const w = [39, 54, 110];
                  if (!sameColor(pixels, i, w) ||
                      !sameColor(pixels, i - 8, w) ||
                      !sameColor(pixels, i + 8, w) ||
                      !sameColor(pixels, i - 8 * image.width, w) ||
                      !sameColor(pixels, i + 8 * image.width, w) ||
                      !sameColor(old, i, w)) {
                    continue;
                  }
                  waterSamples++;
                  if (!sameColor(next, i, w)) {
                    changedWater++;
                    if (waterDifferences.length < 8) {
                      waterDifferences.add(
                        '($x,$y):${next[i]},${next[i + 1]},${next[i + 2]}',
                      );
                    }
                  }
                  final world = camera.tryUnproject(Offset(x / dpr, y / dpr));
                  if (world == null) continue;
                  if (!sameColor(next, i, w)) {
                    var nearest = 999;
                    for (
                      var radius = 1;
                      radius <= 80 && nearest == 999;
                      radius++
                    ) {
                      for (
                        var dy = -radius;
                        dy <= radius && nearest == 999;
                        dy++
                      ) {
                        for (final dx in [-radius, radius]) {
                          final sx = x + dx, sy = y + dy;
                          if (sx >= 0 &&
                              sy >= 0 &&
                              sx < image.width &&
                              sy < image.height &&
                              sameColor(
                                pixels,
                                (sy * image.width + sx) * 4,
                                maskGrass,
                              )) {
                            nearest = radius;
                            break;
                          }
                        }
                      }
                      for (
                        var dx = -radius;
                        dx <= radius && nearest == 999;
                        dx++
                      ) {
                        for (final dy in [-radius, radius]) {
                          final sx = x + dx, sy = y + dy;
                          if (sx >= 0 &&
                              sy >= 0 &&
                              sx < image.width &&
                              sy < image.height &&
                              sameColor(
                                pixels,
                                (sy * image.width + sx) * 4,
                                maskGrass,
                              )) {
                            nearest = radius;
                            break;
                          }
                        }
                      }
                    }
                    if (nearest > maxNearestLand) maxNearestLand = nearest;
                    if (nearest > 30) changedFarFromLand++;
                    if (world.dx >= 11.5 &&
                        world.dx < 12.35 &&
                        world.dy >= 4.1 &&
                        world.dy < 4.9) {
                      changedDockGate++;
                    }
                    if (world.dx >= 6 &&
                        world.dx < 7 &&
                        world.dy >= 7 &&
                        world.dy < 8 &&
                        gorgeCuts.any(
                          (cut) =>
                              cut.contains((world - const Offset(6, 7)) * 128),
                        )) {
                      changedBridgeCut++;
                    }
                  }
                  if (world.dx >= 11.5 &&
                      world.dx < 12.35 &&
                      world.dy >= 4.1 &&
                      world.dy < 4.9) {
                    regions['dock-gate'] = regions['dock-gate']! + 1;
                  }
                  if (world.dx < 2.5 ||
                      world.dy < 3.5 ||
                      world.dy > 8.5 ||
                      world.dx > 12.5) {
                    regions['exterior'] = regions['exterior']! + 1;
                  }
                  if (world.dx >= 3 &&
                      world.dx < 6 &&
                      world.dy >= 4 &&
                      world.dy < 7) {
                    regions['cinema'] = regions['cinema']! + 1;
                  }
                  if (world.dx >= 6 &&
                      world.dx < 9 &&
                      world.dy >= 4 &&
                      world.dy < 7) {
                    regions['castle'] = regions['castle']! + 1;
                  }
                  if (world.dx >= 9 &&
                      world.dx < 12 &&
                      world.dy >= 4 &&
                      world.dy < 7) {
                    regions['dock'] = regions['dock']! + 1;
                  }
                  if (world.dx >= 6 &&
                      world.dx < 7 &&
                      world.dy >= 7 &&
                      world.dy < 8) {
                    regions['bridge'] = regions['bridge']! + 1;
                    final local = (world - const Offset(6, 7)) * 128;
                    if (gorgeCuts.any((cut) => cut.contains(local))) {
                      bridgeCut++;
                      bridgeSample ??= i;
                    }
                  }
                }
              }
              stdout.writeln(
                '${scenario.name} water samples=$waterSamples changed=$changedWater regions=$regions bridge-cut=$bridgeCut samples=$waterDifferences changedBridgeCut=$changedBridgeCut changedDockGate=$changedDockGate maxDistanceToDry=$maxNearestLand changedBeyond30=$changedFarFromLand',
              );
              expect(waterSamples, greaterThan(100));
              expect(regions['exterior'], greaterThan(0));
              if (scenario.name == '3d-dock') {
                expect(
                  regions['dock-gate'],
                  greaterThan(0),
                  reason: 'Holdsteg timber gate opening must be sampled',
                );
              } else {
                for (final name in ['cinema', 'castle', 'dock', 'bridge']) {
                  expect(regions[name], greaterThan(0));
                }
              }
              if (scenario.name != '3d-basic' && scenario.name != '3d-dock') {
                expect(
                  bridgeCut,
                  greaterThan(0),
                  reason: 'real gorge water cut is visible',
                );
                final filled = Uint8List.fromList(next);
                filled.setRange(bridgeSample!, bridgeSample + 3, const [
                  133,
                  149,
                  93,
                ]);
                expect(
                  sameColor(old, bridgeSample, const [39, 54, 110]),
                  isTrue,
                );
                expect(
                  sameColor(filled, bridgeSample, const [39, 54, 110]),
                  isFalse,
                );
              }
              int? firstMismatch;
              int? preparedDifferences;
              for (final variant in ['probe-old', 'probe-new']) {
                var checked = 0, differences = 0;
                final actual = captures[variant]!;
                for (var y = 2; y < image.height - 2; y++) {
                  for (var x = 2; x < image.width - 2; x++) {
                    final i = (y * image.width + x) * 4;
                    const g = [133, 149, 93];
                    if (!sameColor(pixels, i, g) ||
                        !sameColor(pixels, i - 8, g) ||
                        !sameColor(pixels, i + 8, g) ||
                        !sameColor(pixels, i - 8 * image.width, g) ||
                        !sameColor(pixels, i + 8 * image.width, g)) {
                      continue;
                    }
                    checked++;
                    final diff =
                        (actual[i] - oracle[i]).abs() +
                        (actual[i + 1] - oracle[i + 1]).abs() +
                        (actual[i + 2] - oracle[i + 2]).abs();
                    if (diff > 40) {
                      differences++;
                      if (variant == 'probe-old') firstMismatch ??= i;
                    }
                  }
                }
                stdout.writeln(
                  '${scenario.name} $variant texture-oracle pixels=$checked differences>40=$differences',
                );
                if (variant == 'probe-new') preparedDifferences = differences;
                expect(checked, greaterThan(100));
              }
              expect(
                changedWater,
                0,
                reason: 'prepared terrain must not cover expected open water',
              );
              expect(
                preparedDifferences,
                0,
                reason:
                    'prepared dry interior must match the common world-texture mask',
              );
              if (firstMismatch != null && retained.isNotEmpty) {
                final px = (firstMismatch ~/ 4) % image.width;
                final py = (firstMismatch ~/ 4) ~/ image.width;
                final crop = Rect.fromLTWH(
                  (px - 80).clamp(0, image.width - 160).toDouble(),
                  (py - 80).clamp(0, image.height - 160).toDouble(),
                  160,
                  160,
                );
                for (final entry in retained.entries) {
                  await saveImage(
                    entry.value,
                    '${scenario.name}-${entry.key}-detected-crop',
                    crop: crop,
                  );
                }
                stdout.writeln(
                  '${scenario.name} detected crop=${crop.left},${crop.top},160,160',
                );
              }
            }
            for (final variant in [
              'old',
              'new',
              if (scenario.theme == MapArtworkTheme.dusk) ...[
                'probe-old',
                'probe-new',
              ],
            ]) {
              final (gaps, _) = solidMaskDefects(
                pixels,
                captures[variant]!,
                image.width,
                image.height,
              );
              final blue = waterLikeInside(
                pixels,
                captures[variant]!,
                image.width,
                image.height,
              );
              stdout.writeln(
                '${scenario.name} $variant exact-background=$gaps blue-like=$blue (includes artwork)',
              );
              stdout.writeln(
                '${scenario.name} $variant isolated-blue candidates=${grassGapCandidates(pixels, captures[variant]!, image.width, image.height)}',
              );
            }
          }
          if (diagnostic == 'solid-mask' && scenario.name == '3d-z117') {
            final mask = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            expect(solidMaskDefects(mask, mask, image.width, image.height), (
              0,
              0,
            ));
            final render = captures['probe-old']!;
            final expectedTexture = captures['texture-oracle']!;
            final injected = Uint8List.fromList(render);
            var injectedAt = -1;
            for (var y = 2; y < image.height - 2 && injectedAt < 0; y++) {
              for (var x = 2; x < image.width - 2; x++) {
                final i = (y * image.width + x) * 4;
                const g = [133, 149, 93];
                if (sameColor(mask, i, g) &&
                    sameColor(mask, i - 8, g) &&
                    sameColor(mask, i + 8, g) &&
                    sameColor(mask, i - 8 * image.width, g) &&
                    sameColor(mask, i + 8 * image.width, g) &&
                    grassLike(render, i - 4) &&
                    grassLike(render, i) &&
                    grassLike(render, i + 4)) {
                  injected.setRange(i, i + 3, const [39, 54, 110]);
                  injectedAt = i;
                  break;
                }
              }
            }
            expect(injectedAt, greaterThanOrEqualTo(0));
            expect(
              gapCandidate(mask, render, injectedAt, image.width),
              isFalse,
            );
            expect(
              gapCandidate(mask, injected, injectedAt, image.width),
              isTrue,
            );
            final blended = Uint8List.fromList(expectedTexture);
            for (var channel = 0; channel < 3; channel++) {
              blended[injectedAt + channel] =
                  ((expectedTexture[injectedAt + channel] +
                              const [39, 54, 110][channel]) /
                          2)
                      .round();
            }
            final blendedDiff =
                (blended[injectedAt] - expectedTexture[injectedAt]).abs() +
                (blended[injectedAt + 1] - expectedTexture[injectedAt + 1])
                    .abs() +
                (blended[injectedAt + 2] - expectedTexture[injectedAt + 2])
                    .abs();
            expect(
              blendedDiff,
              greaterThan(40),
              reason:
                  'single-mask texture oracle must catch a half-water pixel',
            );
            final damaged = Uint8List.fromList(mask);
            final dry = (550 * image.width + 300) * 4;
            final hole = (530 * image.width + 380) * 4;
            expect(sameColor(mask, dry, const [133, 149, 93]), isTrue);
            expect(sameColor(mask, hole, const [39, 54, 110]), isTrue);
            damaged.setRange(dry, dry + 3, const [39, 54, 110]);
            damaged.setRange(hole, hole + 3, const [133, 149, 93]);
            expect(solidMaskDefects(mask, damaged, image.width, image.height), (
              1,
              1,
            ));
          }
          await saveImage(image, '${scenario.name}-$diagnostic');
          final p = camera.project(const Offset(6, 5.5)) * dpr;
          final left = (p.dx - 100).clamp(0, image.width - 200).toDouble();
          final top = (p.dy - 100).clamp(0, image.height - 200).toDouble();
          await saveImage(
            image,
            '${scenario.name}-$diagnostic-crop',
            crop: Rect.fromLTWH(
              left.floorToDouble(),
              top.floorToDouble(),
              200,
              200,
            ),
          );
          if (Platform.environment['RENDER_SEAM_EVIDENCE'] == '1' &&
              (diagnostic.startsWith('probe-') ||
                  diagnostic == 'texture-oracle')) {
            retained[diagnostic] = image;
          } else {
            image.dispose();
          }
          if (diagnostic == 'fragment-edges') {
            for (final retainedImage in retained.values) {
              retainedImage.dispose();
            }
          }
        });
      }
    }
    expect(geometry.fragments, isNotEmpty);
    expect(geometry.land.getBounds().isEmpty, isFalse);
  });
}
