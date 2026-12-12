import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';
import 'board_projection.dart';
import 'board_metrics.dart';
import 'board_camera.dart';
import 'board_frame.dart';
import 'board_land_shapes.dart';
import 'forest_terrain.dart';
import 'forest_picture_catalog.dart';
import 'map_artwork_theme.dart';
import 'station_card.dart';
import 'world_scene.dart';
import 'forest_world_preparer.dart';
import 'forest_world_preparation_session.dart';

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
    this.loadCatalog,
    this.invalidateCatalog,
    this.onCatalogReady,
    this.fullscreen = false,
    this.calibrationSide,
    this.occlusions = const [],
    this.frame,
    this.onDrawn,
    this.onPaintStats,
    this.pictures,
    this.theme = MapArtworkTheme.classic,
    this.requestedTheme = MapArtworkTheme.classic,
    this.themePalette,
    this.onThemeReady,
    this.onThemeError,
    this.usePreparedTerrain = true,
    this.decorativeWaterEnabled = true,
    this.worldPreparer,
  });
  final bool usePreparedTerrain;
  final bool decorativeWaterEnabled;
  final ForestWorldPreparer? worldPreparer;
  final MapArtworkTheme theme, requestedTheme;
  final Map<String, Color>? themePalette;
  final void Function(MapArtworkTheme, Map<String, Color>?)? onThemeReady;
  final ValueChanged<String>? onThemeError;
  final void Function(BoardFrame frame, List<ForestDraw> draws)? onDrawn;
  final void Function(BoardFrame frame, Map<String, Object?> stats)?
  onPaintStats;
  final ForestPictureCatalog? pictures;
  final BoardFrame? frame;
  final bool fullscreen;
  final double? calibrationSide;
  final List<Rect> occlusions;
  final WaterController controller;
  final VoidCallback onOpenCinema;
  final void Function(String stationKey, String? mediaKey)? onOpenStation;
  final VoidCallback? onTargetSelected;
  final ForestCatalog? preparedCatalog;
  final Future<ForestCatalog> Function()? loadCatalog;
  final VoidCallback? invalidateCatalog;
  final ValueChanged<ForestCatalog>? onCatalogReady;

  @override
  State<WaterBoardView> createState() => _WaterBoardViewState();
}

class _WaterBoardViewState extends State<WaterBoardView> {
  late final ForestWorldPreparer _worldPreparer =
      widget.worldPreparer ?? ForestWorldPreparer();
  late ForestBlockCache _forestCache = ForestBlockCache(
    incremental: widget.usePreparedTerrain,
  );
  late ForestBlockCache _coastCache = ForestBlockCache(
    incremental: widget.usePreparedTerrain,
  );
  Object? _allPieceInput;
  List<ForestPiece> _allPieceValue = const [];
  Object? _coastInput;
  ForestGeometry? _coastGeometry;

  List<ForestPiece> _allPieces(ForestCatalog catalog, WaterState state) {
    final input = (catalog, state);
    if (_allPieceInput == input) return _allPieceValue;
    _allPieceInput = input;
    return _allPieceValue = [
      if (state.extended)
        for (final tile in state.tiles)
          if (catalog.artworks.containsKey(tile.variantId))
            ForestPiece(
              Cell(tile.column, tile.row),
              tile.variantId,
              turns: tile.turns,
              seed: tile.visualSeed,
              artVersion: tile.artVersion,
            ),
      for (final station in state.stations.values)
        if (catalog.artworks.containsKey(
          '${station.key}_${station.size}x${station.size}',
        ))
          ForestPiece(
            station.anchor,
            '${station.key}_${station.size}x${station.size}',
          ),
    ];
  }

  final StationCardLayoutCache _cardLayout = StationCardLayoutCache();
  final Map<String, Widget> _propImages = {};
  AssetBundle? _pictureBundle;
  ForestPictureCatalog? _groundPictures;
  bool _ownsPictures = false;
  late final ForestWorldPreparationSession _session =
      ForestWorldPreparationSession(
        _worldPreparer,
        waitForFrame: () => WidgetsBinding.instance.endOfFrame,
        loadSvg: (asset) => prepareForestSvg(context, asset),
        loadImage: (asset) =>
            prepareForestImage(context, forestScreenImage(asset)),
        loadCard: (asset) => prepareForestImage(
          context,
          ResizeImage.resizeIfNeeded(96, 96, AssetImage(asset)),
        ),
        loadPalette: (theme) => theme == MapArtworkTheme.dusk
            ? DefaultAssetBundle.of(context)
                  .loadString(
                    'assets/artwork/milestones/dusk/catalog.json',
                    cache: false,
                  )
                  .then(
                    (raw) => ForestCatalog.fromJson(
                      jsonDecode(raw) as Map<String, dynamic>,
                    ).palette,
                  )
            : Future<Map<String, Color>?>.value(null),
        preparedCatalog: () => widget.preparedCatalog,
        loadCatalog: () => widget.loadCatalog?.call() ?? ForestCatalog.load(),
        invalidateCatalog: () {
          final invalidate = widget.invalidateCatalog;
          if (invalidate == null) {
            ForestCatalog.invalidate();
          } else {
            invalidate();
          }
        },
        onCatalogReady: (catalog) => widget.onCatalogReady?.call(catalog),
        onThemeReady: (theme, palette) =>
            widget.onThemeReady?.call(theme, palette),
        onThemeError: (error) => widget.onThemeError?.call(error),
      );

  void _preparationChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _worldPreparer.claimView(this);
    _session.addListener(_preparationChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (!identical(bundle, _pictureBundle)) {
      if (_ownsPictures) _groundPictures?.dispose();
      _pictureBundle = bundle;
      _groundPictures =
          widget.pictures ??
          ForestPictureCatalog(
            bundle: bundle,
            maximumPictures: 128,
            scheduled: widget.usePreparedTerrain,
          );
      _ownsPictures = widget.pictures == null;
      _session.replaceResources(_groundPictures!);
    }
  }

  @override
  void dispose() {
    _session.removeListener(_preparationChanged);
    _session.dispose();
    _worldPreparer.releaseView(this);
    if (widget.worldPreparer == null) {
      _worldPreparer.dispose();
    }
    if (_ownsPictures) _groundPictures?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WaterBoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.usePreparedTerrain != widget.usePreparedTerrain) {
      _session.cancel();
      if (_ownsPictures) {
        _groundPictures?.dispose();
        _groundPictures = ForestPictureCatalog(
          bundle: _pictureBundle,
          maximumPictures: 128,
          scheduled: widget.usePreparedTerrain,
        );
        _session.replaceResources(_groundPictures!);
      }
      _forestCache = ForestBlockCache(incremental: widget.usePreparedTerrain);
      _coastCache = ForestBlockCache(incremental: widget.usePreparedTerrain);
      _forestInput = null;
      _persistentForestInput = null;
      _forestGeometry = null;
      _coastInput = null;
      _coastGeometry = null;
    }
    if (oldWidget.requestedTheme != widget.requestedTheme ||
        oldWidget.theme != widget.theme) {
      _session.cancel();
    }
    if (!identical(oldWidget.pictures, widget.pictures)) {
      if (_ownsPictures) _groundPictures?.dispose();
      _groundPictures =
          widget.pictures ??
          ForestPictureCatalog(
            bundle: _pictureBundle,
            maximumPictures: 128,
            scheduled: widget.usePreparedTerrain,
          );
      _ownsPictures = widget.pictures == null;
      _session.replaceResources(_groundPictures!);
    }
  }

  Object? _forestInput;
  Object? _persistentForestInput;
  ForestCatalog? _pieceCatalog;
  Set<Cell> _persistentOccupied = const {};
  List<ForestPiece> _persistentPieces = const [];
  ForestGeometry? _forestGeometry;
  int? _geometryRevision;
  bool _geometryHadPreview = false;
  WaterState? _geometryState;
  BoardFrame? _latestFrame;
  Widget? _retainedBoard;
  // The same render element moves into the retained shell during preparation;
  // its terrain, native pictures and spatial index keep their sole lifetime.
  final _renderedBoardKey = GlobalKey();
  BoardFrame? _retainedFrame;
  final List<(Offset, BoardFrame, MapArtworkTheme, Cell?, int, int)>
  _pendingBoardTaps = [];

  Widget _preparationErrorPanel() => Material(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('A pálya grafikája nem tölthető be.'),
              Text(_session.view.failedAsset?.split('/').last ?? 'katalógus'),
            ],
          ),
        ),
        TextButton(onPressed: _session.retry, child: const Text('Újra')),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final controller = widget.controller;
      final diagnostic = controller.diagnostics;
      final diagnosticOperation = diagnostic?.activeMeasurement;
      // Retained painters may report after a rebuild disables diagnostics.
      // Keep each report bound to the callback and frame that produced it.
      final onDrawn = widget.onDrawn;
      final onPaintStats = widget.onPaintStats;
      final buildStarted = diagnosticOperation == null ? null : diagnostic!.now;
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
            zoom: controller.zoom,
            occlusions: widget.occlusions,
          );
      final unit = side / 7;
      final screenUnit = unit * camera.zoom;
      final frame =
          widget.frame ?? BoardFrame.capture(controller, side, camera: camera);
      _latestFrame = frame;
      final needsCatalog =
          state.extended ||
          state.stations.isNotEmpty ||
          state.tiles.isNotEmpty ||
          frame.previewVariantId != null ||
          widget.requestedTheme != widget.theme;
      final preparation = _session.update(
        ForestWorldRequest(
          frame: frame,
          theme: widget.theme,
          requestedTheme: widget.requestedTheme,
          scheduled: widget.usePreparedTerrain,
          cameraRevision: controller.cameraChanges.value,
          diagnostics: controller.diagnostics,
          cardAssets: {
            for (final station in state.stations.values)
              station.key: [
                for (final media in controller.stationMedia(station.key))
                  media.cardAsset,
              ],
          },
        ),
        needsCatalog: needsCatalog,
      );
      final catalog = preparation.catalog;
      final assetsReady = !needsCatalog || preparation.assetsReady;
      final usingPartial = preparation.usingPartial;
      final currentSceneReady = !needsCatalog || preparation.sceneReady;
      final activeGeometry = preparation.scene?.geometry ?? <String>{};
      final geometryReady =
          currentSceneReady &&
          (catalog == null ||
              catalog.templateArchives == null ||
              activeGeometry.every(catalog.templateArchives!.containsKey));
      if (diagnosticOperation != null) {
        diagnostic!.event(
          'assets',
          'asset_readiness',
          op: diagnosticOperation,
          data: {
            'ready': assetsReady && geometryReady,
            'worldRevision': state.revision,
            'cameraRevision': controller.cameraChanges.value,
            'loading': preparation.loading,
          },
        );
      }
      final projection = frame.projection;
      final style = HajnalStyle.of(context);
      final targets = frame.targets;
      final active = frame.stationAccess['garden_cinema'] ?? false;
      final cinema = state.cinema;
      final size = state.cinemaSize;
      final screenSurface = assetsReady
          ? catalog?.artworks['garden_cinema_${size}x$size']?.screenSurface
          : null;
      final legacyCinema = assetsReady && size <= 2 && screenSurface == null;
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
      final screenPin = size == 1
          ? const Offset(64, 64)
          : const Offset(141, 123);
      final foregroundPin = size == 1
          ? const Offset(64, 107)
          : const Offset(132, 178);
      bool artworkIntersects(Cell c, int extent) {
        if (intersects(c, extent)) return true;
        if (!state.perspective) return false;
        final world = anchor(c);
        for (final pin in [screenPin, foregroundPin]) {
          final topLeft = camera.uprightPoint(world, pin, Offset.zero);
          final side = camera.uprightScale(world + pin / 128) * extent * 128;
          if (side.isFinite &&
              side > 0 &&
              (topLeft & Size.square(side)).overlaps(camera.viewport)) {
            return true;
          }
        }
        return false;
      }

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

      final photoQuad =
          cinema == null || (!legacyCinema && screenSurface == null)
          ? <Offset>[]
          : screenSurface == null
          ? screenPoints.map((p) => assetPoint(p, screenPin)).toList()
          : screenSurface.quadLocal.map((p) {
              final sprite = catalog!.sprites[screenSurface.sprite]!;
              final worldPin = anchor(cinema) + screenSurface.worldPin / 128;
              final delta = (p - sprite.pin) * screenSurface.scale;
              return state.perspective
                  ? camera.project(worldPin) +
                        delta * camera.uprightScale(worldPin)
                  : camera.project(worldPin + delta / 128);
            }).toList();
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
      final persistentForestInput = (
        state,
        catalog,
        usingPartial,
        widget.usePreparedTerrain ? null : camera,
      );
      final persistentStarted = diagnosticOperation == null
          ? null
          : diagnostic!.now;
      final persistentHit = _persistentForestInput == persistentForestInput;
      if (_persistentForestInput != persistentForestInput) {
        _persistentForestInput = persistentForestInput;
        final retained = {
          if (identical(_pieceCatalog, catalog))
            for (final piece in _persistentPieces)
              (piece.cell, piece.artworkId),
        };
        _pieceCatalog = catalog;
        _persistentOccupied = {
          ...state.roadOwners.keys,
          ...state.stationOwners.keys,
        };
        _persistentPieces = catalog == null
            ? const []
            : [
                for (final piece in _allPieces(catalog, state))
                  if (widget.usePreparedTerrain
                      ? (!usingPartial ||
                            activeGeometry.contains(piece.artworkId))
                      : (_session.geometryVisible(
                              piece.cell,
                              catalog.artworks[piece.artworkId]!.extent,
                            ) ||
                            retained.contains((piece.cell, piece.artworkId))))
                    piece,
              ];
      }
      final occupied = _persistentOccupied;
      if (persistentStarted != null) {
        diagnostic!.event(
          'forest',
          'persistent_prepare',
          op: diagnosticOperation,
          data: {
            'duration_us': diagnostic.now - persistentStarted,
            'hit': persistentHit,
            'pieces': _persistentPieces.length,
            'worldRevision': state.revision,
            'cameraRevision': controller.cameraChanges.value,
          },
        );
      }
      int? sharedCoastPrepareUs;
      final forestInput = (
        state,
        catalog,
        frame.selection,
        frame.turns,
        frame.previewVariantId,
        frame.previewSeed,
        usingPartial,
        widget.usePreparedTerrain ? null : camera,
      );
      if (catalog != null &&
          assetsReady &&
          geometryReady &&
          forestInput != _forestInput) {
        final trace = controller.diagnostics;
        final before = BoardMetrics.worldBuilds;
        final localBefore = BoardMetrics.localBuilds;
        final operation = trace?.activeMeasurement;
        final started = operation == null ? null : trace!.now;
        final previousGeometry = _forestGeometry;
        final previousRevision = _geometryRevision;
        final hadPreview = _geometryHadPreview;
        final previousMetrics = BoardMetrics.enabled;
        if (operation != null) BoardMetrics.enabled = true;
        try {
          ForestGeometry resolve(ForestPiece? preview) => _forestCache.resolve(
            catalog,
            _persistentPieces,
            occupied: occupied,
            persistentIdentity: state,
            coverage: widget.usePreparedTerrain
                ? (usingPartial ? preparation.scene : null)
                : camera,
            preview: preview,
          );
          // One cache owns both the persistent scene and its preview delta.
          // Resolve the base first so a committed preview keeps its identity
          // when it becomes the coast; the terrain cache can promote it too.
          if (widget.usePreparedTerrain) {
            final coastStarted = started == null ? null : trace!.now;
            _coastGeometry = resolve(null);
            sharedCoastPrepareUs = coastStarted == null
                ? null
                : trace!.now - coastStarted;
          }
          _forestGeometry = resolve(
            state.extended &&
                    frame.selection != null &&
                    frame.previewVariantId != null
                ? ForestPiece(
                    frame.selection!,
                    frame.previewVariantId!,
                    turns: frame.turns,
                    seed: frame.previewSeed,
                  )
                : null,
          );
        } finally {
          BoardMetrics.enabled = previousMetrics;
        }
        if (started != null) {
          trace!.event(
            'forest',
            'geometry_cache',
            op: operation,
            data: {
              'duration_us': trace.now - started,
              'persistent_geometry_us': ?sharedCoastPrepareUs,
              'includes_persistent_coast': widget.usePreparedTerrain,
              'result':
                  hadPreview &&
                      previousRevision != state.revision &&
                      identical(previousGeometry, _forestGeometry)
                  ? 'promoted'
                  : BoardMetrics.worldBuilds > before
                  ? 'full'
                  : BoardMetrics.localBuilds > localBefore
                  ? 'local'
                  : 'hit',
              'worldBuilds': BoardMetrics.worldBuilds - before,
              'localBuilds': BoardMetrics.localBuilds - localBefore,
              'worldRevision': state.revision,
              'pieces': _persistentPieces.length,
              'visibleCells': frame.visibleCells.length,
              'addedFragments': _forestGeometry!.addedFragments.length,
              'removedFragments': _forestGeometry!.removedFragments.length,
              'frameAssociation': 'unknown',
            },
          );
        }
        _geometryRevision = state.revision;
        _geometryState = state;
        _geometryHadPreview =
            state.extended &&
            frame.selection != null &&
            frame.previewVariantId != null;
        _forestInput = forestInput;
      }
      if (catalog != null &&
          assetsReady &&
          geometryReady &&
          widget.theme == MapArtworkTheme.dusk) {
        final input = (catalog, state, usingPartial);
        final started = diagnosticOperation == null ? null : diagnostic!.now;
        final hit = _coastInput == input;
        if (!hit && !widget.usePreparedTerrain) {
          _coastGeometry = _coastCache.resolve(
            catalog,
            [
              for (final piece in _allPieces(catalog, state))
                if (!usingPartial || activeGeometry.contains(piece.artworkId))
                  piece,
            ],
            occupied: occupied,
            persistentIdentity: state,
            coverage: widget.usePreparedTerrain && usingPartial
                ? preparation.scene
                : null,
          );
        }
        _coastInput = input;
        if (started != null) {
          diagnostic!.event(
            'forest',
            'coast_prepare',
            op: diagnosticOperation,
            data: {
              'duration_us': widget.usePreparedTerrain
                  ? sharedCoastPrepareUs ?? 0
                  : diagnostic.now - started,
              if (widget.usePreparedTerrain) ...{
                'owner': 'shared_forest_cache',
                'duration_scope': 'persistent_scene; nested in geometry_cache',
              },
              'hit': hit,
              'worldRevision': state.revision,
            },
          );
        }
      }
      final forest = catalog == null || !assetsReady ? null : _forestGeometry;
      Offset pinFor(Cell c, Offset pin) => point(
        c.column - origin.column + pin.dx / 128,
        c.row - origin.row + pin.dy / 128,
      );
      Rect labelBounds(Cell c, int extent) {
        final p = point(
          c.column - origin.column + extent / 2,
          c.row - origin.row + extent.toDouble(),
        );
        return Rect.fromLTWH(
          p.dx - screenUnit * .46,
          p.dy,
          screenUnit * .92,
          22,
        );
      }

      bool cardCandidate(StationState station) {
        if (intersects(station.anchor, station.size)) return true;
        final pin = pinFor(
          station.anchor,
          catalog
                  ?.artworks['${station.key}_${station.size}x${station.size}']
                  ?.cardPin ??
              (station.size == 1
                  ? const Offset(110, 14)
                  : const Offset(210, 30)),
        );
        return _cardLayout.cachedPlacements.any((card) {
          if (card.spec.key != station.key) return false;
          // Card rectangles stay upright at fixed dp size; only their anchor
          // follows the full camera projection, including perspective/zoom.
          final delta = pin - card.spec.pin;
          return card.visual.shift(delta).overlaps(camera.viewport) ||
              card.hit.shift(delta).overlaps(camera.viewport);
        });
      }

      bool mediaOpen(String station, String? media) =>
          (frame.stationAccess[station] ?? false) &&
          (media == null || state.earnedRewards.contains(media));
      final cardSpecs = <StationCardSpec>[
        if (state.showStationCards && catalog != null && assetsReady)
          for (final station in state.stations.values)
            if (cardCandidate(station))
              for (final media in controller.stationMedia(station.key))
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
                  media.cardAsset,
                  mediaOpen(station.key, media.key),
                  '${controller.stationNames[station.key]}${controller.stationMedia(station.key).length > 1 ? ', ${media.label}' : ''} jutalomkártya, ${mediaOpen(station.key, media.key) ? 'megnyitás' : 'zárolva'}',
                  mediaKey: media.key,
                ),
      ];
      final cardTrace = controller.diagnostics;
      final cardStart = cardTrace?.measuring == true ? cardTrace!.now : null;
      final fallbackBefore = BoardMetrics.cardFallbacks;
      final layoutsBefore = _cardLayout.layoutCount;
      final cardMetrics = cardStart == null ? null : StationCardLayoutMetrics();
      final cards = cardSpecs.isEmpty
          ? <StationCardPlacement>[]
          : _cardLayout.resolve(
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
                if (cinema != null && intersects(cinema, size))
                  screenSemanticsBounds,

                for (final station in state.stations.values)
                  if (intersects(station.anchor, station.size))
                    labelBounds(station.anchor, station.size),
              ],
              specs: cardSpecs,
              metrics: cardMetrics,
            );
      if (cardStart != null) {
        cardTrace!.event(
          'board',
          'card_layout',
          op: diagnosticOperation,
          data: {
            'duration_us': cardTrace.now - cardStart,
            'cards': cards.length,
            'cardFallbacks': BoardMetrics.cardFallbacks - fallbackBefore,
            'layouts': _cardLayout.layoutCount - layoutsBefore,
            ...cardMetrics!.toMap(),
            'frameAssociation': 'unknown',
          },
        );
      }
      void openStation(StationCardSpec card) {
        final callback = widget.onOpenStation;
        if (callback != null) {
          callback(card.key, card.mediaKey);
        } else if (card.key == 'garden_cinema') {
          onOpenCinema();
        }
      }

      bool firstCard(StationCardPlacement card) => identical(
        cards.firstWhere((other) => other.spec.key == card.spec.key),
        card,
      );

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
            width: screenUnit * extent,
            height: screenUnit * extent,
            child: SvgPicture.asset(
              widget.theme.asset('$_assets/$asset'),
              fit: BoxFit.fill,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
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
          child: SvgPicture.asset(
            widget.theme.asset('$_assets/$asset'),
            fit: BoxFit.fill,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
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
            child: Image(
              image: forestScreenImage(screenSurface?.contentAsset ?? _photo),
              fit: BoxFit.fill,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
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
          left: p.dx - screenUnit * .46,
          top: p.dy,
          width: screenUnit * .92,
          child: Center(
            child: DecoratedBox(
              decoration: WaterVisual.lookoutLabel(style),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    maxLines: 1,
                    style: WaterVisual.lookoutText(style, screenUnit),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      final objects = <(double, String, List<Widget>)>[];
      if (cinema != null && legacyCinema && artworkIntersects(cinema, size)) {
        final layers = <Widget>[];
        layers.add(
          upright(
            'garden_cinema_${size}x${size}_screen.svg',
            screenPin,
            extent: size,
          ),
        );
        layers.add(photo());
        layers.add(
          upright(
            'garden_cinema_${size}x${size}_foreground.svg',
            foregroundPin,
            extent: size,
          ),
        );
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
      if (cinema != null && screenSurface != null && intersects(cinema, size)) {
        objects.add((
          camera.project(anchor(cinema) + Offset(size / 2, size.toDouble())).dy,
          'label-garden_cinema',
          [label(cinema, 'Kertmozi', extent: size)],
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
              controller.stationNames[station.key] ?? station.key,
              extent: station.size,
            ),
          ],
        ));
      }
      if (forest != null) {
        final projectedProps = forestProjectedProps(
          forest,
          origin,
          projection,
          side,
          camera: camera,
        );
        if (controller.diagnostics?.measuring == true) {
          controller.diagnostics!.event(
            'forest',
            'visible_props',
            op: diagnosticOperation,
            data: {
              'count': projectedProps.length,
              'worldRevision': state.revision,
              'cameraRevision': controller.cameraChanges.value,
            },
          );
        }
        for (final group in forestProjectedPropGroups(projectedProps)) {
          objects.add((
            group.depth,
            'forest-${group.sortPin}',
            [
              for (final prop in group.props) ...[
                prop.widget(
                  image: _propImages.putIfAbsent(
                    widget.theme.asset(prop.mark.sprite.asset),
                    () => SvgPicture.asset(
                      widget.theme.asset(prop.mark.sprite.asset),
                      fit: BoxFit.fill,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                if (cinema != null &&
                    screenSurface != null &&
                    prop.mark.sprite.asset ==
                        catalog!.sprites[screenSurface.sprite]!.asset &&
                    prop.mark.worldPin ==
                        anchor(cinema) * 128 + screenSurface.worldPin)
                  photo(),
              ],
            ],
          ));
        }
      }
      objects.sort((a, b) {
        final depth = a.$1.compareTo(b.$1);
        return depth == 0 ? a.$2.compareTo(b.$2) : depth;
      });

      final interactiveReady =
          !widget.usePreparedTerrain ||
          !needsCatalog ||
          (geometryReady &&
              sameWorldInputs(_geometryState, state) &&
              (!usingPartial ||
                  preparation.initiallyVisible.containsAll(
                    frame.visibleCells,
                  )));
      final publishedCameraRevision = controller.cameraChanges.value;
      final publishedEditRevision =
          controller.diagnosticState()['editRevision'] as int;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(_latestFrame, frame)) return;
        _worldPreparer.publish(
          frame,
          widget.theme,
          publishedCameraRevision,
          publishedEditRevision,
          usable: interactiveReady && !preparation.hasError,
        );
      });
      bool selectTarget(Offset p) {
        // A visible target owns its ground polygon even below an overhanging prop.
        for (final target in activeTargets) {
          if (polygon(target.polygon).contains(p)) {
            controller.select(target.cell);
            widget.onTargetSelected?.call();
            return true;
          }
        }
        return false;
      }

      void tap(Offset p) {
        if (!radius.toRRect(camera.viewport).contains(p) ||
            camera.occlusions.any((r) => r.contains(p))) {
          return;
        }
        if (!interactiveReady) {
          // Initial target outlines already use this immutable camera/frame;
          // selecting one needs no artwork. Retained old worlds stay gated.
          if (_retainedBoard == null && selectTarget(p)) return;
          _pendingBoardTaps.add((
            p,
            frame,
            widget.theme,
            camera.cellAt(p),
            controller.diagnosticState()['editRevision'] as int,
            _session.themeGeneration,
          ));
          return;
        }
        if (selectTarget(p)) return;
        for (final card in cards) {
          if (card.hit.contains(p)) {
            if (card.spec.active) openStation(card.spec);
            return;
          }
        }
        if (cinema != null &&
            active &&
            !photoBounds.isEmpty &&
            (screenSurface == null
                ? screenSemanticsBounds.contains(p)
                : photoPath.contains(p))) {
          onOpenCinema();
          return;
        }
        final cell = camera.cellAt(p);
        if (cell != null) controller.selectPlaced(cell);
      }

      if (interactiveReady && _pendingBoardTaps.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !identical(_latestFrame, frame)) return;
          final pending =
              List<(Offset, BoardFrame, MapArtworkTheme, Cell?, int, int)>.of(
                _pendingBoardTaps,
              );
          _pendingBoardTaps.clear();
          for (final (
                position,
                captured,
                theme,
                cell,
                editRevision,
                themeGeneration,
              )
              in pending) {
            if (captured.camera == frame.camera &&
                theme == widget.theme &&
                themeGeneration == _session.themeGeneration &&
                editRevision == controller.diagnosticState()['editRevision'] &&
                cell == camera.cellAt(position) &&
                sameWorldInputs(captured.state, frame.state) &&
                captured.state.revision == frame.state.revision &&
                captured.selection == frame.selection &&
                captured.selected == frame.selected &&
                captured.turns == frame.turns &&
                captured.previewVariantId == frame.previewVariantId) {
              tap(position);
            }
          }
        });
      }

      if (buildStarted != null) {
        diagnostic!.event(
          'board',
          'board_prepare',
          op: diagnosticOperation,
          data: {
            'duration_us': diagnostic.now - buildStarted,
            'worldRevision': state.revision,
            'cameraRevision': controller.cameraChanges.value,
          },
        );
      }
      final result = ClipRRect(
        borderRadius: radius,
        child: GestureDetector(
          key: Key(
            assetsReady && interactiveReady
                ? 'water-board'
                : 'water-board-pending',
          ),
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (details) => tap(details.localPosition),
          child: IgnorePointer(
            key: _renderedBoardKey,
            ignoring: !interactiveReady && !preparation.hasError,
            child: SizedBox(
              width: viewportSize.width,
              height: viewportSize.height,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  const Positioned.fill(
                    child: DecoratedBox(decoration: WaterVisual.background),
                  ),
                  if (widget.decorativeWaterEnabled &&
                      widget.theme.waterAsset != null)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: SvgPicture.asset(
                          widget.theme.waterAsset!,
                          key: const Key('decorative-water-background'),
                          fit: BoxFit.cover,
                          alignment: Alignment.topLeft,
                        ),
                      ),
                    ),
                  if ((!assetsReady || !interactiveReady) &&
                      !preparation.hasError)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: IgnorePointer(
                        child: Semantics(
                          key: const Key('water-board-loading'),
                          container: true,
                          liveRegion: true,
                          label: 'Pálya betöltése',
                          child: const Icon(Icons.hourglass_empty),
                        ),
                      ),
                    ),
                  if (preparation.hasError && needsCatalog)
                    Positioned(
                      left: 8,
                      right: 8,
                      top: 8,
                      child: _preparationErrorPanel(),
                    ),
                  if (widget.decorativeWaterEnabled &&
                      widget.theme == MapArtworkTheme.classic &&
                      (!state.extended || forest == null))
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Transform(
                          alignment: Alignment.topLeft,
                          transform: groundMatrix,
                          child: const CustomPaint(painter: WaterWaves()),
                        ),
                      ),
                    ),
                  if (forest != null)
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: ForestGround(
                          key: const Key('forest-ground'),
                          usePreparedTerrain: widget.usePreparedTerrain,
                          geometry: forest,
                          shoreGeometry: widget.theme == MapArtworkTheme.dusk
                              ? _coastGeometry
                              : null,
                          camera: camera,
                          origin: origin,
                          projection: projection,
                          perspective: state.perspective,
                          theme: widget.theme,
                          themePalette: widget.themePalette,
                          showBackground:
                              state.extended &&
                              widget.theme == MapArtworkTheme.classic,
                          svgPictures: _groundPictures,
                          diagnosticNow: diagnosticOperation == null
                              ? null
                              : () => diagnostic!.now,
                          previewCell: state.extended ? frame.selection : null,
                          onDrawn: onDrawn == null || !geometryReady
                              ? null
                              : (draws) => onDrawn(frame, draws),
                          onPaintStats: onPaintStats == null || !geometryReady
                              ? null
                              : (stats) => onPaintStats(frame, stats),
                          onPictureStats: onPaintStats == null || !geometryReady
                              ? null
                              : (stats) => onPaintStats(frame, stats),
                          basicPreviewDecoration: WaterVisual.previewFill(
                            style,
                          ),
                          legacyCinemaGround: cinema != null && legacyCinema
                              ? (
                                  cell: cinema,
                                  extent: size,
                                  asset:
                                      '$_assets/garden_cinema_${size}x${size}_ground.svg',
                                )
                              : null,
                          shoreUnderlay:
                              state.perspective &&
                                  widget.theme == MapArtworkTheme.classic
                              ? _ShorePainter(
                                  camera,
                                  origin,
                                  occupied,
                                  legacyCinema ? cinema : null,
                                  size,
                                  {
                                    for (final station in state.stations.values)
                                      if (station.key != 'garden_cinema' ||
                                          !legacyCinema)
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
                                  widget.theme,
                                  widget.themePalette,
                                  widget.usePreparedTerrain,
                                  frame.visibleCells,
                                )
                              : null,
                          basicPieces: [
                            if (!state.extended)
                              for (final tile in state.tiles)
                                (
                                  cell: Cell(tile.column, tile.row),
                                  road: basicRoadAssets[tile.type]!,
                                  turns: tile.turns,
                                  preview: false,
                                ),
                            if (!state.extended &&
                                frame.selection != null &&
                                frame.previewVariantId != null)
                              (
                                cell: frame.selection!,
                                road: basicRoadAssets[frame.selected]!,
                                turns: frame.turns,
                                preview: true,
                              ),
                          ],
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
                            for (final target in activeTargets)
                              if (target.cell == frame.selection &&
                                  frame.previewVariantId != null)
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
                                        ),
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
                      key: firstCard(card)
                          ? ValueKey(('station-card', card.spec.key))
                          : ValueKey(('station-card', card.spec.identity)),
                      card: card,
                      style: style,
                    ),
                  for (final target in activeTargets)
                    Positioned.fill(
                      key: ValueKey(('target', target.cell)),
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: TargetOutlinePainter(
                            target.dashedOutline,
                            style.color('accent'),
                            preDashed: true,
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
                          left: center.dx - screenUnit * .19,
                          top: center.dy - screenUnit * .19,
                          child: DecoratedBox(
                            decoration: selected
                                ? BoxDecoration(
                                    color: style.color('accent'),
                                    shape: BoxShape.circle,
                                  )
                                : WaterVisual.targetMarker(style),
                            child: Icon(
                              Icons.add,
                              size: screenUnit * .38,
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
                        final occupied = state.roadOwners.containsKey(c);
                        final onCinema =
                            cinema != null &&
                            c.column >= cinema.column &&
                            c.column < cinema.column + size &&
                            c.row >= cinema.row &&
                            c.row < cinema.row + size;
                        final station = state.stationOwners[c];
                        final description = station != null
                            ? (controller.stationNames[station.key] ??
                                      'helyszín')
                                  .toLowerCase()
                            : occupied
                            ? 'foglalt'
                            : onCinema
                            ? 'kertmozi'
                            : c == frame.selection &&
                                  frame.previewVariantId != null
                            ? 'előnézet'
                            : targets.containsKey(c)
                            ? (controller.targetHasStock(c)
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
                            enabled:
                                !targets.containsKey(c) ||
                                controller.targetHasStock(c),
                            label:
                                '${c.row + 1}. sor, ${c.column + 1}. oszlop, $description${gateDirection(c)}',
                            onTap:
                                targets.containsKey(c) &&
                                    !controller.targetHasStock(c)
                                ? null
                                : () {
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
                      key: ValueKey((
                        'station-card-semantics',
                        card.spec.identity,
                      )),
                      rect: card.hit,
                      child: KeyedSubtree(
                        key: firstCard(card)
                            ? ValueKey((
                                'station-card-semantics',
                                card.spec.key,
                              ))
                            : null,
                        child: Semantics(
                          label: card.spec.label,
                          button: card.spec.active,
                          onTap: card.spec.active
                              ? () => openStation(card.spec)
                              : null,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  if (cinema != null &&
                      !photoBounds.isEmpty &&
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
        ),
      );
      if (buildStarted != null) {
        diagnostic!.event(
          'board',
          'board_widget_build',
          op: diagnosticOperation,
          data: {
            'duration_us': diagnostic.now - buildStarted,
            'worldRevision': state.revision,
            'cameraRevision': controller.cameraChanges.value,
          },
        );
      }
      if (interactiveReady) {
        _retainedBoard = ClipRRect(
          borderRadius: radius,
          child: (result.child! as GestureDetector).child,
        );
        _retainedFrame = frame;
        return !needsCatalog || preparation.resourcesComplete
            ? KeyedSubtree(
                key: const Key('water-world-complete'),
                child: result,
              )
            : result;
      }
      final retained = _retainedBoard;
      final retainedFrame = _retainedFrame;
      if (retained == null || retainedFrame == null) return result;
      // Keep the entire previously published rendering together while a new
      // world is prepared. Its controls cannot act on the newer controller.
      return GestureDetector(
        key: const Key('water-board-pending'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final position = details.localPosition;
          final oldTargets = retainedFrame.visibleTargets
              .where((target) => polygon(target.polygon).contains(position))
              .map((target) => target.cell)
              .toSet();
          final newTargets = frame.visibleTargets
              .where((target) => polygon(target.polygon).contains(position))
              .map((target) => target.cell)
              .toSet();
          if (retainedFrame.camera == frame.camera &&
              oldTargets.length == 1 &&
              newTargets.length == 1 &&
              oldTargets.single == newTargets.single) {
            tap(position);
          }
        },
        child: Stack(
          children: [
            IgnorePointer(child: retained),
            if (preparation.hasError && needsCatalog)
              Positioned(
                left: 8,
                right: 8,
                top: 8,
                child: _preparationErrorPanel(),
              )
            else
              Positioned(
                right: 4,
                top: 4,
                child: Semantics(
                  key: const Key('water-board-loading'),
                  container: true,
                  liveRegion: true,
                  label: 'Pálya betöltése',
                  child: const Icon(Icons.hourglass_empty),
                ),
              ),
          ],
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
    this.theme,
    this.themePalette,
    this.usePreparedFrame,
    Iterable<Cell> visibleCells,
  ) : _visibleCells = {
        for (final cell in visibleCells)
          for (var y = -1; y <= 1; y++)
            for (var x = -1; x <= 1; x++) Cell(cell.column + x, cell.row + y),
      } {
    if (usePreparedFrame) _preparedWalls = _prepareWalls();
  }
  final bool usePreparedFrame;
  final Set<Cell> _visibleCells;
  Path? _preparedWalls;
  final BoardCamera camera;
  final Cell origin;
  final Set<Cell> cells;
  final Cell? cinema;
  final int cinemaSize;
  final Set<Cell> skipCells;
  final MapArtworkTheme theme;
  final Map<String, Color>? themePalette;
  static final _tileSegments = _segments(basicShoreOutline());
  static final _cinemaOneSegments = _segments(legacyCinemaOutline(false));
  static final _cinemaTwoSegments = _segments(legacyCinemaOutline(true));

  static List<({Offset a, Offset b, Offset middle, Offset outward})> _segments(
    Path outline,
  ) {
    final result = <({Offset a, Offset b, Offset middle, Offset outward})>[];
    for (final metric in outline.computeMetrics()) {
      var previous = metric.getTangentForOffset(0)!.position;
      for (var distance = 4.0; distance <= metric.length + 4; distance += 4) {
        final next = metric
            .getTangentForOffset(math.min(distance, metric.length))!
            .position;
        final tangent = next - previous;
        if (tangent.distance > 0) {
          final middle = (previous + next) / 2;
          var outward = Offset(-tangent.dy, tangent.dx) / tangent.distance;
          if (outline.contains(middle + outward)) outward = -outward;
          result.add((a: previous, b: next, middle: middle, outward: outward));
        }
        previous = next;
      }
    }
    return List.unmodifiable(result);
  }

  Path _prepareWalls() {
    final walls = Path();
    final drop = Offset(
      0,
      camera.calibrationSide *
          camera.zoom /
          7 *
          (theme == MapArtworkTheme.dusk ? .14 : .085),
    );
    if (cinema != null) _paintCinema(walls, drop);
    final visible = usePreparedFrame
        ? _visibleCells.where(cells.contains)
        : cells;
    for (final cell in visible) {
      if (skipCells.contains(cell)) continue;
      if (cinema != null &&
          cell.column >= cinema!.column &&
          cell.column < cinema!.column + cinemaSize &&
          cell.row >= cinema!.row &&
          cell.row < cinema!.row + cinemaSize) {
        continue;
      }
      Offset project(Offset p) => camera.project(
        Offset(cell.column + p.dx / 128, cell.row + p.dy / 128),
      );
      bool covered(Offset p) =>
          (p.dx < 25 && cells.contains(Cell(cell.column - 1, cell.row))) ||
          (p.dx > 103 && cells.contains(Cell(cell.column + 1, cell.row))) ||
          (p.dy < 25 && cells.contains(Cell(cell.column, cell.row - 1))) ||
          (p.dy > 99 && cells.contains(Cell(cell.column, cell.row + 1)));
      for (final segment in _tileSegments) {
        final middle = segment.middle;
        final outward = project(middle + segment.outward * 3) - project(middle);
        if (!covered(middle) && outward.dy > 0) {
          final a = project(segment.a), b = project(segment.b);
          walls.addPolygon([a, b, b + drop, a + drop], true);
        }
      }
    }
    return walls;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      _preparedWalls ?? _prepareWalls(),
      Paint()..color = themePalette?['bankShade'] ?? WaterVisual.shoreSide,
    );
  }

  void _paintCinema(Path walls, Offset drop) {
    final c = cinema!;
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
    final segments = cinemaSize == 2 ? _cinemaTwoSegments : _cinemaOneSegments;
    for (final segment in segments) {
      if (!covered(segment.middle)) {
        final a = project(segment.a), b = project(segment.b);
        walls.addPolygon([a, b, b + drop, a + drop], true);
      }
    }
  }

  @override
  bool shouldRepaint(_ShorePainter old) =>
      !listEquals(camera.matrix.storage, old.camera.matrix.storage) ||
      origin != old.origin ||
      cinema != old.cinema ||
      cinemaSize != old.cinemaSize ||
      usePreparedFrame != old.usePreparedFrame ||
      theme != old.theme ||
      themePalette != old.themePalette ||
      !setEquals(cells, old.cells) ||
      !setEquals(skipCells, old.skipCells);
}
