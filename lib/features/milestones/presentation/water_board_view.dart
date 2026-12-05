import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';
import 'board_projection.dart';
import 'board_camera.dart';
import 'board_frame.dart';
import 'forest_terrain.dart';
import 'station_card.dart';
import 'water_tile_view.dart';

const _assets = 'assets/artwork/milestones/sea';
const _photo = 'assets/artwork/milestones/rewards/rambo_panda_preview.webp';
const _gray = ColorFilter.matrix(<double>[
  .2126,
  .7152,
  .0722,
  0,
  0,
  .2126,
  .7152,
  .0722,
  0,
  0,
  .2126,
  .7152,
  .0722,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
]);

/// The same geometry drives ground rendering, markers and hit testing.
class WaterBoardView extends StatefulWidget {
  const WaterBoardView({
    super.key,
    required this.controller,
    required this.onOpenCinema,
    this.onOpenStation,
    this.onTargetSelected,
    this.preparedCatalog,
    this.onCatalogReady,
    this.fullscreen = false,
    this.calibrationSide,
    this.occlusions = const [],
    this.frame,
  });
  final BoardFrame? frame;
  final bool fullscreen;
  final double? calibrationSide;
  final List<Rect> occlusions;
  final WaterController controller;
  final VoidCallback onOpenCinema;
  final ValueChanged<String>? onOpenStation;
  final VoidCallback? onTargetSelected;
  final ForestCatalog? preparedCatalog;
  final ValueChanged<ForestCatalog>? onCatalogReady;

  @override
  State<WaterBoardView> createState() => _WaterBoardViewState();
}

class _WaterBoardViewState extends State<WaterBoardView> {
  final ForestGeometryCache _forestCache = ForestGeometryCache();
  ForestCatalog? _catalog;
  bool _catalogLoading = false;

  Future<void> _loadForest() async {
    final catalog = await ForestCatalog.load();
    if (!mounted) return;
    await prepareForestAssets(context, catalog);
    if (!mounted) return;
    setState(() => _catalog = catalog);
    widget.onCatalogReady?.call(catalog);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final controller = widget.controller;
      final onOpenCinema = widget.onOpenCinema;
      final side =
          widget.frame?.camera.calibrationSide ??
          widget.calibrationSide ??
          constraints.maxWidth;
      final viewportSize =
          widget.frame?.camera.viewport.size ??
          (widget.fullscreen ? constraints.biggest : Size.square(side));
      final state = widget.frame?.state ?? controller.state!;
      final projectionForCamera = state.perspective
          ? BoardProjection.perspective()
          : BoardProjection.flat();
      final camera =
          widget.frame?.camera ??
          BoardCamera(
            viewport: Offset.zero & viewportSize,
            calibrationSide: side,
            worldFocus: Offset(
              controller.origin.column + 3.5,
              controller.origin.row + 3.5,
            ),
            viewportFocus: widget.fullscreen
                ? Offset(viewportSize.width * .5, viewportSize.height * .425)
                : projectionForCamera.project(const Offset(.5, .5)) * side,
            projection: projectionForCamera,
            occlusions: widget.occlusions,
          );
      final unit = side / 7;
      final frame =
          widget.frame ?? BoardFrame.capture(controller, side, camera: camera);
      final needsCatalog =
          state.extended ||
          state.stations.keys.any((key) => key != 'garden_cinema');
      final preparedCatalog = _catalog ?? widget.preparedCatalog;
      if (needsCatalog && preparedCatalog == null) {
        if (!_catalogLoading) {
          _catalogLoading = true;
          _loadForest();
        }
        return SizedBox(
          width: viewportSize.width,
          height: viewportSize.height,
          key: const Key('water-board-loading'),
          child: Center(
            child: Semantics(
              liveRegion: true,
              label: 'Pálya betöltése',
              child: Icon(Icons.hourglass_empty),
            ),
          ),
        );
      }
      final projection = frame.projection;
      final style = HajnalStyle.of(context);
      final targets = frame.targets;
      final active = frame.stationAccess['garden_cinema'] ?? false;
      final cinema = state.cinema;
      final size = state.cinemaSize;
      final origin = frame.origin;
      final radius = widget.fullscreen
          ? BorderRadius.zero
          : WaterVisual.border(side);
      Offset anchor(Cell c) => Offset(c.column.toDouble(), c.row.toDouble());
      Offset point(double x, double y) =>
          camera.project(Offset(origin.column + x, origin.row + y));
      Path polygon(List<Offset> points) => Path()..addPolygon(points, true);
      final targetByCell = {
        for (final target in frame.visibleTargets) target.cell: target,
      };
      List<Offset> cellQuad(Cell c) =>
          targetByCell[c]?.polygon ?? camera.cellPolygon(c);
      Widget at(Cell c, Widget child, {int extent = 1, Key? key}) => Positioned(
        key: key,
        left: (c.column - origin.column) * unit,
        top: (c.row - origin.row) * unit,
        width: unit * extent,
        height: unit * extent,
        child: child,
      );
      bool intersects(Cell c, int extent) => [
        for (var y = 0; y < extent; y++)
          for (var x = 0; x < extent; x++) Cell(c.column + x, c.row + y),
      ].any(frame.visibleCells.contains);
      bool artworkIntersects(Cell c, int extent) => true;

      final screenPin = size == 1
          ? const Offset(64, 64)
          : const Offset(141, 123);
      final foregroundPin = size == 1
          ? const Offset(64, 107)
          : const Offset(132, 178);
      final screenPoints = size == 1
          ? const [
              Offset(29, 17.4),
              Offset(95.8, 20),
              Offset(95, 48.9),
              Offset(28.1, 46.5),
            ]
          : const [
              Offset(83, 48),
              Offset(199, 45),
              Offset(199, 97),
              Offset(83, 101),
            ];
      Offset assetPoint(Offset p, Offset pin) {
        if (state.perspective) {
          return camera.uprightPoint(anchor(cinema!), pin, p);
        }
        return camera.project(anchor(cinema!) + p / 128);
      }

      final photoQuad = cinema == null
          ? <Offset>[]
          : screenPoints.map((p) => assetPoint(p, screenPin)).toList();
      final photoPath = polygon(photoQuad);
      final photoBounds = photoPath.getBounds();
      final islandPath = cinema == null
          ? Path()
          : polygon([
              point(
                cinema.column - origin.column.toDouble(),
                cinema.row - origin.row.toDouble(),
              ),
              point(
                cinema.column - origin.column + size.toDouble(),
                cinema.row - origin.row.toDouble(),
              ),
              point(
                cinema.column - origin.column + size.toDouble(),
                cinema.row - origin.row + size.toDouble(),
              ),
              point(
                cinema.column - origin.column.toDouble(),
                cinema.row - origin.row + size.toDouble(),
              ),
            ]);
      final enlargedPhoto = Rect.fromCenter(
        center: photoBounds.center,
        width: math.max(48, photoBounds.width),
        height: math.max(48, photoBounds.height),
      );
      final screenSemanticsBounds =
          size == 1 && (photoBounds.width < 48 || photoBounds.height < 48)
          ? photoBounds.expandToInclude(
              enlargedPhoto.intersect(islandPath.getBounds()),
            )
          : photoBounds;
      final groundMatrix = camera.matrix
        ..scaleByDouble(1 / unit, 1 / unit, 1, 1)
        ..translateByDouble(origin.column * unit, origin.row * unit, 0, 1);
      final activeTargets = frame.visibleTargets;
      final catalog = preparedCatalog;
      final occupied = <Cell>{
        if (state.lookout != null)
          for (var y = 0; y < state.lookout!.size; y++)
            for (var x = 0; x < state.lookout!.size; x++)
              Cell(
                state.lookout!.anchor.column + x,
                state.lookout!.anchor.row + y,
              ),
        for (final tile in state.tiles) Cell(tile.column, tile.row),
        for (final station in state.stations.values)
          for (var y = 0; y < station.size; y++)
            for (var x = 0; x < station.size; x++)
              Cell(station.anchor.column + x, station.anchor.row + y),
      };
      final forestPieces = <ForestPiece>[
        if (state.extended && catalog != null)
          for (final tile in state.tiles)
            if (catalog.artworks.containsKey(tile.variantId))
              ForestPiece(
                Cell(tile.column, tile.row),
                tile.variantId,
                turns: tile.turns,
                seed: tile.visualSeed,
                artVersion: tile.artVersion,
              ),
        if (catalog != null)
          for (final station in state.stations.values)
            if (catalog.artworks.containsKey(
              '${station.key}_${station.size}x${station.size}',
            ))
              ForestPiece(
                station.anchor,
                '${station.key}_${station.size}x${station.size}',
              ),
        if (state.extended &&
            catalog != null &&
            frame.selection != null &&
            frame.previewVariantId != null)
          ForestPiece(
            frame.selection!,
            frame.previewVariantId!,
            turns: frame.turns,
            seed: frame.previewSeed,
          ),
      ];
      final forest = catalog == null
          ? null
          : _forestCache.resolve(catalog, forestPieces, occupied: occupied);
      Offset pinFor(Cell c, Offset pin) => point(
        c.column - origin.column + pin.dx / 128,
        c.row - origin.row + pin.dy / 128,
      );
      Rect labelBounds(Cell c, int extent) {
        final p = point(
          c.column - origin.column + extent / 2,
          c.row - origin.row + extent.toDouble(),
        );
        return Rect.fromLTWH(p.dx - unit * .46, p.dy, unit * .92, 22);
      }

      String cardAsset(String key) =>
          ((catalog!.stationCards[key] as Map)['card'] as String);
      final cardSpecs = <StationCardSpec>[
        if (state.showStationCards && catalog != null)
          for (final station in state.stations.values)
            if (intersects(station.anchor, station.size))
              StationCardSpec(
                station.key,
                pinFor(
                  station.anchor,
                  catalog
                          .artworks['${station.key}_${station.size}x${station.size}']
                          ?.cardPin ??
                      (station.size == 1
                          ? const Offset(110, 14)
                          : const Offset(210, 30)),
                ),
                cardAsset(station.key),
                (frame.stationAccess[station.key] ?? false),
                '${(catalog.stationCards[station.key] as Map)['label']} jutalomkártya, ${(frame.stationAccess[station.key] ?? false) ? 'megnyitás' : 'zárolva'}',
              ),
      ];
      final cards = placeStationCards(
        side: side,
        viewport: camera.viewport,
        radius: radius,
        roads: [
          for (final tile in state.tiles)
            if (frame.visibleCells.contains(Cell(tile.column, tile.row)))
              polygon(
                cellQuad(Cell(tile.column, tile.row)),
              ).getBounds().inflate(2),
        ],
        obstacles: [
          ...camera.occlusions,
          for (final target in activeTargets)
            polygon(target.polygon).getBounds().inflate(2),

          for (final cell in frame.stationClearance)
            if (frame.visibleCells.contains(cell))
              polygon(cellQuad(cell)).getBounds().inflate(2),
          if (cinema != null && intersects(cinema, size)) screenSemanticsBounds,

          for (final station in state.stations.values)
            if (intersects(station.anchor, station.size))
              labelBounds(station.anchor, station.size),
        ],
        specs: cardSpecs,
      );
      void openStation(String key) {
        final callback = widget.onOpenStation;
        if (callback != null) {
          callback(key);
        } else if (key == 'garden_cinema') {
          onOpenCinema();
        }
      }

      String gateDirection(Cell c) {
        if (cinema == null) return '';
        if (c == Cell(cinema.column, cinema.row - 1)) return ', északi kapu';
        if (c == Cell(cinema.column + size, cinema.row)) return ', keleti kapu';
        if (c == Cell(cinema.column + size - 1, cinema.row + size)) {
          return ', déli kapu';
        }
        if (c == Cell(cinema.column - 1, cinema.row + size - 1)) {
          return ', nyugati kapu';
        }
        return '';
      }

      Widget upright(String asset, Offset pin, {Cell? cell, int extent = 1}) {
        final c = cell ?? cinema!;
        if (!state.perspective) {
          final top = camera.project(anchor(c));
          return Positioned(
            left: top.dx,
            top: top.dy,
            width: unit * extent,
            height: unit * extent,
            child: SvgPicture.asset('$_assets/$asset', fit: BoxFit.fill),
          );
        }
        final a = anchor(c);
        final topLeft = camera.uprightPoint(a, pin, Offset.zero);
        final scale = camera.uprightScale(a + pin / 128);
        return Positioned(
          left: topLeft.dx,
          top: topLeft.dy,
          width: extent * 128 * scale,
          height: extent * 128 * scale,
          child: SvgPicture.asset('$_assets/$asset', fit: BoxFit.fill),
        );
      }

      Widget photo() => Positioned(
        left: 0,
        top: 0,
        width: 1,
        height: 1,
        child: Transform(
          alignment: Alignment.topLeft,
          transform: BoardProjection.matrixForQuad(photoQuad),
          child: ColorFiltered(
            colorFilter: active
                ? const ColorFilter.matrix(<double>[
                    1,
                    0,
                    0,
                    0,
                    0,
                    0,
                    1,
                    0,
                    0,
                    0,
                    0,
                    0,
                    1,
                    0,
                    0,
                    0,
                    0,
                    0,
                    1,
                    0,
                  ])
                : _gray,
            child: Image.asset(
              _photo,
              fit: BoxFit.fill,
              cacheWidth: 528,
              cacheHeight: 230,
            ),
          ),
        ),
      );
      Widget label(Cell c, String text, {int extent = 1}) {
        final p = point(
          c.column - origin.column + extent / 2,
          c.row - origin.row + extent.toDouble(),
        );
        return Positioned(
          left: p.dx - unit * .46,
          top: p.dy,
          width: unit * .92,
          child: Center(
            child: DecoratedBox(
              decoration: WaterVisual.lookoutLabel(style),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  text,
                  maxLines: 1,
                  style: WaterVisual.lookoutText(style, unit),
                ),
              ),
            ),
          ),
        );
      }

      final objects = <(double, String, List<Widget>)>[];
      if (cinema != null && artworkIntersects(cinema, size)) {
        final layers = <Widget>[];
        if (!state.perspective && size == 1) {
          layers.add(upright('garden_cinema.svg', screenPin));
        } else {
          layers.add(
            upright(
              'garden_cinema_${size}x${size}_screen.svg',
              screenPin,
              extent: size,
            ),
          );
        }
        layers.add(photo());
        if (state.perspective || size == 2) {
          layers.add(
            upright(
              'garden_cinema_${size}x${size}_foreground.svg',
              foregroundPin,
              extent: size,
            ),
          );
        }
        layers.add(label(cinema, 'Kertmozi', extent: size));
        objects.add((
          point(
            cinema.column - origin.column + foregroundPin.dx / 128,
            cinema.row - origin.row + foregroundPin.dy / 128,
          ).dy,
          'cinema',
          layers,
        ));
      }
      for (final station in state.stations.values) {
        if (catalog == null || station.key == 'garden_cinema') continue;
        if (!intersects(station.anchor, station.size)) continue;
        objects.add((
          camera
              .project(
                Offset(
                  station.anchor.column + station.size / 2,
                  station.anchor.row + station.size.toDouble(),
                ),
              )
              .dy,
          'label-${station.key}',
          [
            label(
              station.anchor,
              (catalog.stationCards[station.key] as Map)['label'] as String,
              extent: station.size,
            ),
          ],
        ));
      }
      if (forest != null) {
        for (final prop in forestProjectedProps(
          forest,
          origin,
          projection,
          side,
          camera: camera,
        )) {
          objects.add((
            prop.depth,
            'forest-${prop.mark.worldPin}',
            [prop.widget()],
          ));
        }
      }
      objects.sort((a, b) {
        final depth = a.$1.compareTo(b.$1);
        return depth == 0 ? a.$2.compareTo(b.$2) : depth;
      });

      void tap(Offset p) {
        if (!radius.toRRect(camera.viewport).contains(p) ||
            camera.occlusions.any((r) => r.contains(p))) {
          return;
        }
        // A visible target always owns its own ground polygon, even when a prop overlaps it.
        for (final target in activeTargets) {
          if (polygon(target.polygon).contains(p)) {
            controller.select(target.cell);
            widget.onTargetSelected?.call();
            return;
          }
        }
        for (final card in cards) {
          if (card.hit.contains(p)) {
            if (card.spec.active) openStation(card.spec.key);
            return;
          }
        }
        if (cinema != null && active && screenSemanticsBounds.contains(p)) {
          onOpenCinema();
          return;
        }
        final cell = camera.cellAt(p);
        if (cell != null) controller.selectPlaced(cell);
      }

      return ClipRRect(
        borderRadius: radius,
        child: GestureDetector(
          key: const Key('water-board'),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (details) => tap(details.localPosition),
          child: SizedBox(
            width: viewportSize.width,
            height: viewportSize.height,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                const Positioned.fill(
                  child: DecoratedBox(decoration: WaterVisual.background),
                ),
                if (forest != null)
                  Positioned.fill(
                    child: ForestGround(
                      key: const Key('forest-ground'),
                      geometry: forest,
                      camera: camera,
                      origin: origin,
                      projection: projection,
                      perspective: state.perspective,
                      showBackground: state.extended,
                    ),
                  ),
                if (state.perspective)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _ShorePainter(
                          camera,
                          origin,
                          occupied,
                          cinema,
                          size,
                          {
                            for (final station in state.stations.values)
                              if (station.key != 'garden_cinema')
                                for (var y = 0; y < station.size; y++)
                                  for (var x = 0; x < station.size; x++)
                                    Cell(
                                      station.anchor.column + x,
                                      station.anchor.row + y,
                                    ),
                            if (state.extended)
                              for (final tile in state.tiles)
                                Cell(tile.column, tile.row),
                          },
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: Transform(
                      alignment: Alignment.topLeft,
                      transform: groundMatrix,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          if (!state.extended || forest == null)
                            const Positioned.fill(
                              child: CustomPaint(painter: WaterWaves()),
                            ),
                          for (final tile in state.tiles)
                            if ((!state.extended || forest == null) &&
                                intersects(Cell(tile.column, tile.row), 1))
                              at(
                                Cell(tile.column, tile.row),
                                WaterTileView(
                                  type: tile.type,
                                  turns: tile.turns,
                                ),
                                key: ValueKey((
                                  'tile',
                                  Cell(tile.column, tile.row),
                                )),
                              ),
                          if (cinema != null &&
                              intersects(cinema, size) &&
                              (state.perspective || size == 2))
                            at(
                              cinema,
                              SvgPicture.asset(
                                '$_assets/garden_cinema_${size}x${size}_ground.svg',
                                fit: BoxFit.fill,
                              ),
                              extent: size,
                            ),
                          for (final target in activeTargets)
                            if (target.cell == frame.selection)
                              at(
                                target.cell,
                                Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (state.extended && forest != null)
                                      DecoratedBox(
                                        decoration:
                                            WaterVisual.forestPreviewFill(
                                              style,
                                            ),
                                      )
                                    else ...[
                                      DecoratedBox(
                                        decoration: WaterVisual.previewFill(
                                          style,
                                        ),
                                      ),
                                      WaterTileView(
                                        type: frame.selected,
                                        turns: frame.turns,
                                        preview: true,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                ),
                for (final object in objects) ...object.$3,
                if (frame.placedSelection != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: TargetOutlinePainter(
                          Path()..addPolygon([
                            camera.project(
                              Offset(
                                frame.placedSelection!.cell.column.toDouble(),
                                frame.placedSelection!.cell.row.toDouble(),
                              ),
                            ),
                            camera.project(
                              Offset(
                                frame.placedSelection!.cell.column +
                                    frame.placedSelection!.size.toDouble(),
                                frame.placedSelection!.cell.row.toDouble(),
                              ),
                            ),
                            camera.project(
                              Offset(
                                frame.placedSelection!.cell.column +
                                    frame.placedSelection!.size.toDouble(),
                                frame.placedSelection!.cell.row +
                                    frame.placedSelection!.size.toDouble(),
                              ),
                            ),
                            camera.project(
                              Offset(
                                frame.placedSelection!.cell.column.toDouble(),
                                frame.placedSelection!.cell.row +
                                    frame.placedSelection!.size.toDouble(),
                              ),
                            ),
                          ], true),
                          style.color('accent'),
                        ),
                      ),
                    ),
                  ),

                for (final card in cards)
                  StationCardArt(
                    key: ValueKey(('station-card', card.spec.key)),
                    card: card,
                    style: style,
                  ),
                for (final target in activeTargets)
                  Positioned.fill(
                    key: ValueKey(('target', target.cell)),
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: TargetOutlinePainter(
                          target.outline,
                          style.color('accent'),
                        ),
                      ),
                    ),
                  ),
                for (final target in activeTargets.where(
                  (target) => target.markerVisible,
                )) ...[
                  Builder(
                    builder: (context) {
                      final center = target.center;
                      final selected = target.cell == frame.selection;
                      return Positioned(
                        left: center.dx - unit * .19,
                        top: center.dy - unit * .19,
                        child: DecoratedBox(
                          decoration: selected
                              ? BoxDecoration(
                                  color: style.color('accent'),
                                  shape: BoxShape.circle,
                                )
                              : WaterVisual.targetMarker(style),
                          child: Icon(
                            Icons.add,
                            size: unit * .38,
                            color: selected
                                ? style.color('surface')
                                : style.color('accent'),
                          ),
                        ),
                      );
                    },
                  ),
                ],
                for (final c in frame.visibleCells)
                  Builder(
                    builder: (context) {
                      final occupied = state.tiles.any(
                        (t) => t.column == c.column && t.row == c.row,
                      );
                      final onCinema =
                          cinema != null &&
                          c.column >= cinema.column &&
                          c.column < cinema.column + size &&
                          c.row >= cinema.row &&
                          c.row < cinema.row + size;
                      StationState? station;
                      for (final value in state.stations.values) {
                        if (c.column >= value.anchor.column &&
                            c.column < value.anchor.column + value.size &&
                            c.row >= value.anchor.row &&
                            c.row < value.anchor.row + value.size) {
                          station = value;
                          break;
                        }
                      }
                      final description = station != null
                          ? (controller.stationNames[station.key] ?? 'helyszín')
                                .toLowerCase()
                          : occupied
                          ? 'foglalt'
                          : onCinema
                          ? 'kertmozi'
                          : c == frame.selection
                          ? 'előnézet'
                          : targets.containsKey(c)
                          ? ((state.counts[frame.selected] ?? 0) > 0
                                ? 'választható útvég'
                                : 'útvég, nincs lapka')
                          : 'üres';
                      final hitBounds = frame.accessibleBounds(
                        camera.clippedCellPath(c).getBounds(),
                      );
                      if (hitBounds.isEmpty) return const SizedBox.shrink();
                      return Positioned.fromRect(
                        rect: hitBounds,
                        child: Semantics(
                          container: true,
                          button: true,
                          label:
                              '${c.row + 1}. sor, ${c.column + 1}. oszlop, $description${gateDirection(c)}',
                          onTap: () {
                            if (targets.containsKey(c)) {
                              controller.select(c);
                              widget.onTargetSelected?.call();
                            } else {
                              controller.selectPlaced(c);
                            }
                          },
                          child: const SizedBox.expand(),
                        ),
                      );
                    },
                  ),
                for (final card in cards)
                  Positioned.fromRect(
                    key: ValueKey(('station-card-semantics', card.spec.key)),
                    rect: card.hit,
                    child: Semantics(
                      label: card.spec.label,
                      button: card.spec.active,
                      onTap: card.spec.active
                          ? () => openStation(card.spec.key)
                          : null,
                      child: const SizedBox.expand(),
                    ),
                  ),
                if (cinema != null &&
                    artworkIntersects(cinema, size) &&
                    photoBounds.overlaps(camera.viewport) &&
                    !frame.accessibleBounds(screenSemanticsBounds).isEmpty)
                  Positioned.fromRect(
                    rect: frame.accessibleBounds(screenSemanticsBounds),
                    child: Semantics(
                      label: active
                          ? 'Kertmozi, Rambópanda megnyitása'
                          : 'Kertmozi, a kép zárolva',
                      button: active,
                      onTap: active ? onOpenCinema : null,
                      child: const SizedBox.expand(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _ShorePainter extends CustomPainter {
  _ShorePainter(
    this.camera,
    this.origin,
    this.cells,
    this.cinema,
    this.cinemaSize,
    this.skipCells,
  );
  final BoardCamera camera;
  final Cell origin;
  final Set<Cell> cells;
  final Cell? cinema;
  final int cinemaSize;
  final Set<Cell> skipCells;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = WaterVisual.shoreSide;
    final drop = Offset(0, camera.calibrationSide / 7 * .085);
    if (cinema != null) _paintCinema(canvas, size, paint, drop);
    for (final cell in cells) {
      if (skipCells.contains(cell)) continue;
      if (cinema != null &&
          cell.column >= cinema!.column &&
          cell.column < cinema!.column + cinemaSize &&
          cell.row >= cinema!.row &&
          cell.row < cinema!.row + cinemaSize) {
        continue;
      }

      // Matches the actual shore path in sand_base.svg and lookout_ground.svg.
      final outline = Path()
        ..moveTo(23, 0)
        ..lineTo(105, 0)
        ..quadraticBezierTo(124, 0, 128, 20)
        ..lineTo(128, 103)
        ..quadraticBezierTo(128, 121, 106, 124)
        ..lineTo(23, 124)
        ..quadraticBezierTo(4, 124, 0, 105)
        ..lineTo(0, 23)
        ..quadraticBezierTo(0, 3, 23, 0)
        ..close();
      Offset project(Offset p) => camera.project(
        Offset(cell.column + p.dx / 128, cell.row + p.dy / 128),
      );
      bool covered(Offset p) =>
          (p.dx < 25 && cells.contains(Cell(cell.column - 1, cell.row))) ||
          (p.dx > 103 && cells.contains(Cell(cell.column + 1, cell.row))) ||
          (p.dy < 25 && cells.contains(Cell(cell.column, cell.row - 1))) ||
          (p.dy > 99 && cells.contains(Cell(cell.column, cell.row + 1)));
      for (final metric in outline.computeMetrics()) {
        var previous = metric.getTangentForOffset(0)!.position;
        for (var distance = 4.0; distance <= metric.length + 4; distance += 4) {
          final next = metric
              .getTangentForOffset(math.min(distance, metric.length))!
              .position;
          final tangent = next - previous;
          if (tangent.distance > 0) {
            final middle = (previous + next) / 2;
            var normal = Offset(-tangent.dy, tangent.dx) / tangent.distance;
            if (outline.contains(middle + normal)) normal = -normal;
            final a = project(previous), b = project(next);
            final outward = project(middle + normal * 3) - project(middle);
            if (!covered(middle) && outward.dy > 0) {
              canvas.drawPath(
                Path()..addPolygon([a, b, b + drop, a + drop], true),
                paint,
              );
            }
          }
          previous = next;
        }
      }
    }
  }

  void _paintCinema(Canvas canvas, Size size, Paint paint, Offset drop) {
    final c = cinema!;
    // These are the sand-outline Bézier coordinates in the two ground SVGs.
    final outline = cinemaSize == 2
        ? (Path()
            ..moveTo(14, 128)
            ..cubicTo(12, 100, 23, 71, 42, 50)
            ..cubicTo(64, 26, 86, 15, 117, 16)
            ..cubicTo(147, 7, 172, 14, 196, 28)
            ..cubicTo(223, 42, 237, 65, 235, 90)
            ..cubicTo(247, 119, 238, 153, 221, 177)
            ..cubicTo(210, 207, 183, 222, 153, 226)
            ..cubicTo(124, 237, 93, 227, 70, 219)
            ..cubicTo(40, 208, 19, 183, 16, 160)
            ..close())
        : (Path()
            ..moveTo(6, 58)
            ..cubicTo(8, 36, 24, 20, 40, 14)
            ..cubicTo(58, 6, 80, 9, 93, 14)
            ..cubicTo(110, 19, 120, 31, 121, 46)
            ..cubicTo(129, 64, 122, 88, 108, 101)
            ..cubicTo(95, 114, 80, 118, 62, 116)
            ..cubicTo(44, 120, 26, 110, 16, 99)
            ..cubicTo(7, 88, 2, 72, 6, 58)
            ..close());
    final far = cinemaSize * 128.0;
    final south = cinemaSize == 1 ? 64.0 : 192.0;
    final west = cinemaSize == 1 ? 64.0 : 192.0;
    bool covered(Offset p) =>
        (p.dy < 48 &&
            (p.dx - 64).abs() < 14 &&
            cells.contains(Cell(c.column, c.row - 1))) ||
        (p.dx > far - 48 &&
            (p.dy - 64).abs() < 14 &&
            cells.contains(Cell(c.column + cinemaSize, c.row))) ||
        (p.dy > far - 48 &&
            (p.dx - south).abs() < 14 &&
            cells.contains(
              Cell(c.column + cinemaSize - 1, c.row + cinemaSize),
            )) ||
        (p.dx < 48 &&
            (p.dy - west).abs() < 14 &&
            cells.contains(Cell(c.column - 1, c.row + cinemaSize - 1)));
    Offset project(Offset p) =>
        camera.project(Offset(c.column + p.dx / 128, c.row + p.dy / 128));
    for (final metric in outline.computeMetrics()) {
      var previous = metric.getTangentForOffset(0)!.position;
      for (var distance = 4.0; distance <= metric.length + 4; distance += 4) {
        final next = metric
            .getTangentForOffset(math.min(distance, metric.length))!
            .position;
        if (!covered((previous + next) / 2)) {
          final a = project(previous), b = project(next);
          canvas.drawPath(
            Path()..addPolygon([a, b, b + drop, a + drop], true),
            paint,
          );
        }
        previous = next;
      }
    }
  }

  @override
  bool shouldRepaint(_ShorePainter old) => true;
}
