import 'dart:async';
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
  });
  final bool usePreparedTerrain;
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
  final ForestWorldPreparer _worldPreparer = ForestWorldPreparer();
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
  ForestPreparedScene? _pictureScene;
  MapArtworkTheme _pictureTheme = MapArtworkTheme.classic;
  bool _themeLoading = false;
  int _themeGeneration = 0;
  int? _themeRevision;
  int? _preparingRevision;
  WaterState? _preparingState;
  ForestPreparedScene? _preparingScene;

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
      _pictureScene = null;
      _assetsReady = false;
      _catalogLoading = false;
    }
  }

  @override
  void dispose() {
    _worldPreparer.cancel();
    if (_ownsPictures) _groundPictures?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WaterBoardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.usePreparedTerrain != widget.usePreparedTerrain) {
      _worldPreparer.cancel();
      if (_ownsPictures) {
        _groundPictures?.dispose();
        _groundPictures = ForestPictureCatalog(
          bundle: _pictureBundle,
          maximumPictures: 128,
          scheduled: widget.usePreparedTerrain,
        );
        _pictureScene = null;
        _assetsReady = false;
        _catalogLoading = false;
      }
      _forestCache = ForestBlockCache(incremental: widget.usePreparedTerrain);
      _coastCache = ForestBlockCache(incremental: widget.usePreparedTerrain);
      _forestInput = null;
      _persistentForestInput = null;
      _forestGeometry = null;
      _coastInput = null;
      _coastGeometry = null;
      _sceneInput = null;
    }
    if (oldWidget.requestedTheme != widget.requestedTheme) {
      _themeGeneration++;
      _themeLoading = false;
    }
    if (oldWidget.theme != widget.theme) {
      _worldPreparer.cancel();
      _catalogLoading = false;
      _extrasRevision++;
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
      _pictureScene = null;
      _assetsReady = false;
      _catalogLoading = false;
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
  ForestCatalog? _catalog;
  bool _catalogLoading = false;
  int _extrasRevision = 0;
  bool _assetsReady = false;
  bool _forestError = false;
  String? _failedAsset;
  ForestPreparedScene? _failedScene;
  Object? _sceneInput;
  ForestPreparedScene? _sceneValue;
  WorldScene? _worldSceneValue;
  ForestPreparedScene? _partialScene;
  int? _partialRevision;
  int? _completeRevision;
  WaterState? _partialState;
  WaterState? _completeState;
  WaterState? _geometryState;
  bool _worldComplete = false;
  bool _worldResourcesComplete = false;
  BoardFrame? _latestFrame;
  Widget? _retainedBoard;
  BoardFrame? _retainedFrame;
  final List<(Offset, BoardFrame, MapArtworkTheme, Cell?)> _pendingBoardTaps =
      [];

  bool _sceneVisible(Cell cell, int extent) {
    final visible = _latestFrame?.visibleCells;
    if (visible == null) return true;
    for (var y = 0; y < extent; y++) {
      for (var x = 0; x < extent; x++) {
        if (visible.contains(Cell(cell.column + x, cell.row + y))) return true;
      }
    }
    return false;
  }

  bool _geometryVisible(Cell cell, int extent) {
    final visible = _latestFrame?.visibleCells;
    if (visible == null) return true;
    return visible.any(
      (v) =>
          v.column >= cell.column - 2 &&
          v.column < cell.column + extent + 2 &&
          v.row >= cell.row - 2 &&
          v.row < cell.row + extent + 2,
    );
  }

  ForestPreparedScene _scene(ForestCatalog catalog) {
    final trace = widget.controller.diagnostics;
    final operation = trace?.activeMeasurement;
    final started = operation == null ? null : trace!.now;
    final state = widget.frame?.state ?? widget.controller.state!;
    final preview = widget.frame != null
        ? widget.frame!.previewVariantId
        : widget.controller.previewChoice?.variantId;
    final input = (
      state,
      catalog,
      preview,
      widget.usePreparedTerrain ? null : _latestFrame?.camera,
      _latestFrame?.selection,
      widget.theme,
    );
    void report(bool hit) {
      if (started == null) return;
      trace!.event(
        'board',
        'scene_prepare',
        op: operation,
        data: {
          'duration_us': trace.now - started,
          'hit': hit,
          'worldRevision': state.revision,
          'cameraRevision': widget.controller.cameraChanges.value,
          'visibleCells': _latestFrame?.visibleCells.length,
        },
      );
    }

    if (_sceneInput == input) {
      report(true);
      return _sceneValue!;
    }
    _sceneInput = input;
    if (widget.usePreparedTerrain) {
      _worldSceneValue = WorldScene(
        state: state,
        catalog: catalog,
        preview: preview,
        selection: _latestFrame?.selection,
        selected: _latestFrame?.selected ?? widget.controller.selected,
        initiallyVisible: _latestFrame?.visibleCells.toSet() ?? const {},
        cardAssets: {
          for (final station in state.stations.values)
            station.key: [
              for (final media in widget.controller.stationMedia(station.key))
                media.cardAsset,
            ],
        },
      );
      _sceneValue = _worldSceneValue!.resources;
    } else {
      _worldSceneValue = null;
      _sceneValue = (
        artworks: _sceneArtworkIds(catalog),
        geometry: _geometryArtworkIds(catalog),
        roads: {
          if (!state.extended)
            for (final tile in state.tiles)
              if (widget.usePreparedTerrain ||
                  _sceneVisible(Cell(tile.column, tile.row), 1))
                basicRoadAssets[tile.type]!,
          if (!state.extended &&
              preview != null &&
              _latestFrame?.selection != null &&
              (widget.usePreparedTerrain ||
                  _sceneVisible(_latestFrame!.selection!, 1)))
            basicRoadAssets[_latestFrame!.selected]!,
        },
        cards: _sceneCardAssets(),
        cinema: _legacyCinemaAssets(),
      );
    }
    report(false);
    return _sceneValue!;
  }

  bool _sameScene(ForestPreparedScene? a, ForestPreparedScene b) =>
      identical(a, b) ||
      a != null &&
          setEquals(a.artworks, b.artworks) &&
          setEquals(a.geometry, b.geometry) &&
          setEquals(a.roads, b.roads) &&
          setEquals(a.cards, b.cards) &&
          setEquals(a.cinema, b.cinema);
  Set<String> _sceneArtworkIds(ForestCatalog catalog) {
    final state = widget.frame?.state ?? widget.controller.state!;
    final preview = widget.frame != null
        ? widget.frame!.previewVariantId
        : widget.controller.previewChoice?.variantId;
    return {
      if (widget.usePreparedTerrain && state.extended)
        for (final tile in state.tiles)
          if (_sceneVisible(Cell(tile.column, tile.row), 1) &&
              catalog.artworks.containsKey(tile.variantId))
            tile.variantId,
      if (widget.usePreparedTerrain)
        for (final station in state.stations.values)
          if (_sceneVisible(station.anchor, station.size) &&
              catalog.artworks.containsKey(
                '${station.key}_${station.size}x${station.size}',
              ))
            '${station.key}_${station.size}x${station.size}',
      if (state.extended)
        for (final tile in state.tiles)
          if ((widget.usePreparedTerrain ||
                  _sceneVisible(Cell(tile.column, tile.row), 1)) &&
              catalog.artworks.containsKey(tile.variantId))
            tile.variantId,
      for (final station in state.stations.values)
        if ((widget.usePreparedTerrain ||
                _sceneVisible(station.anchor, station.size)) &&
            catalog.artworks.containsKey(
              '${station.key}_${station.size}x${station.size}',
            ))
          '${station.key}_${station.size}x${station.size}',
      if (state.extended &&
          preview != null &&
          _latestFrame?.selection != null &&
          (widget.usePreparedTerrain ||
              _sceneVisible(_latestFrame!.selection!, 1)) &&
          catalog.artworks.containsKey(preview))
        preview,
    };
  }

  Set<String> _geometryArtworkIds(ForestCatalog catalog) {
    final state = widget.frame?.state ?? widget.controller.state!;
    final preview =
        widget.frame?.previewVariantId ??
        widget.controller.previewChoice?.variantId;
    return {
      if (state.extended)
        for (final tile in state.tiles)
          if ((widget.usePreparedTerrain ||
                  widget.theme == MapArtworkTheme.dusk ||
                  _geometryVisible(Cell(tile.column, tile.row), 1)) &&
              catalog.artworks.containsKey(tile.variantId))
            tile.variantId,
      for (final station in state.stations.values)
        if ((widget.usePreparedTerrain ||
                widget.theme == MapArtworkTheme.dusk ||
                _geometryVisible(station.anchor, station.size)) &&
            catalog.artworks.containsKey(
              '${station.key}_${station.size}x${station.size}',
            ))
          '${station.key}_${station.size}x${station.size}',
      if (state.extended &&
          preview != null &&
          catalog.artworks.containsKey(preview))
        preview,
    };
  }

  Set<String> _sceneCardAssets() {
    final state = widget.frame?.state ?? widget.controller.state!;
    if (!state.showStationCards) return {};
    return {
      for (final station in state.stations.values)
        if (widget.usePreparedTerrain ||
            _sceneVisible(station.anchor, station.size))
          for (final media in widget.controller.stationMedia(station.key))
            media.cardAsset,
    };
  }

  Set<String> _legacyCinemaAssets() {
    final state = widget.frame?.state ?? widget.controller.state!;
    if (state.cinema == null ||
        state.cinemaSize > 2 ||
        (!widget.usePreparedTerrain &&
            !_sceneVisible(state.cinema!, state.cinemaSize))) {
      return {};
    }
    final size = state.cinemaSize;
    return {
      '$_assets/garden_cinema_${size}x${size}_ground.svg',
      '$_assets/garden_cinema_${size}x${size}_screen.svg',
      '$_assets/garden_cinema_${size}x${size}_foreground.svg',
    };
  }

  Future<void> _prepareTheme(ForestCatalog catalog) async {
    await Future<void>.value();
    if (!mounted) return;
    final theme = widget.requestedTheme;
    final generation = ++_themeGeneration;
    final requestRevision = _latestFrame?.state.revision;
    _themeRevision = requestRevision;
    final pictures = _groundPictures;
    if (pictures == null) return;
    bool current() =>
        mounted &&
        generation == _themeGeneration &&
        requestRevision == _latestFrame?.state.revision &&
        widget.requestedTheme == theme &&
        identical(pictures, _groundPictures);
    try {
      final scene = _scene(catalog);
      final grounds = <String>{
        if (scene.roads.isNotEmpty) '$_assets/sand_base.svg',
        ...scene.roads,
        for (final id in scene.artworks) catalog.artworks[id]!.ground,
        for (final id in scene.artworks)
          for (final mark in catalog.artworks[id]!.shoreSlots)
            catalog.sprites[mark.sprite]!.asset,
        for (final asset in scene.cinema)
          if (asset.endsWith('_ground.svg')) asset,
      };
      final wanted = <String>{
        for (final asset in grounds) widget.theme.groundAsset(asset),
        for (final asset in grounds) theme.groundAsset(asset),
      };
      final extras = forestAssetsFor(catalog, scene.artworks);
      final paletteFuture = theme == MapArtworkTheme.dusk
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
          : Future<Map<String, Color>?>.value(null);
      if (theme == MapArtworkTheme.dusk) {
        await _worldPreparer.prepareTemplates(
          catalog,
          {
            ...scene.geometry,
            for (final piece in _allPieces(
              catalog,
              widget.frame?.state ?? widget.controller.state!,
            ))
              piece.artworkId,
          },
          scheduled: widget.usePreparedTerrain,
          current: current,
        );
        {
          await pictures.prepareDuskMaterials();
        }
      }
      if (!mounted || !current()) return;
      final themeJobs = <Future<void> Function()>[
        if (theme.waterAsset != null)
          () => prepareForestSvg(context, theme.waterAsset!),
        for (final asset in extras.svg)
          if (!grounds.contains(asset))
            () => prepareForestSvg(context, theme.asset(asset)),
        for (final asset in scene.cinema)
          if (!asset.endsWith('_ground.svg'))
            () => prepareForestSvg(context, theme.asset(asset)),
      ];
      final Set<String>? failed;
      final Map<String, Color>? palette;
      if (widget.usePreparedTerrain) {
        failed = await pictures.prepareAvailable(wanted);
        palette = await paletteFuture;
        if (!current()) return;
        await _worldPreparer.prepareExtras(
          themeJobs,
          scheduled: true,
          current: current,
        );
      } else {
        final prepared = await Future.wait<Object?>([
          pictures.prepareAvailable(wanted),
          paletteFuture,
          for (final job in themeJobs) job(),
        ]);
        failed = prepared.first as Set<String>?;
        palette = prepared[1] as Map<String, Color>?;
      }
      if (!current()) return;
      if (!_sameScene(scene, _scene(catalog))) {
        _themeLoading = false;
        setState(() {});
        return;
      }
      if (failed == null) {
        _themeLoading = false;
        setState(() {});
        return;
      }
      if (failed.isNotEmpty) throw StateError(failed.first);
      _pictureTheme = theme;
      _themeLoading = false;
      widget.onThemeReady?.call(theme, palette);
    } catch (error) {
      if (!current()) return;
      _themeLoading = false;
      widget.onThemeError?.call(error.toString());
    }
  }

  Future<void> _loadForest() async {
    // This can be started by LayoutBuilder; defer all state updates until its
    // build and layout have finished, even when the catalog is already ready.
    await Future<void>.value();
    if (!mounted) return;
    final extrasRevision = ++_extrasRevision;
    final pictures = _groundPictures;
    final loadTheme = widget.theme;
    final loadScheduled = widget.usePreparedTerrain;
    if (pictures == null) return;
    widget.controller.diagnostics?.openingStage('erőforrások betöltése');
    bool current() =>
        mounted &&
        extrasRevision == _extrasRevision &&
        identical(pictures, _groundPictures) &&
        widget.usePreparedTerrain == loadScheduled &&
        widget.theme == loadTheme;
    ForestPreparedScene? requested;
    final requestTrace = widget.controller.diagnostics;
    final requestOp = requestTrace?.activeMeasurement;
    final requestCapture = requestTrace?.captureId;
    if (requestOp != null) {
      requestTrace!.event('assets', 'asset_request', op: requestOp);
    }
    try {
      final catalog =
          _catalog ??
          widget.preparedCatalog ??
          await (widget.loadCatalog?.call() ?? ForestCatalog.load());
      if (!current()) return;
      if (requestOp != null) {
        requestTrace!.event(
          'assets',
          'catalog_ready',
          op: requestOp,
          captureToken: requestCapture,
        );
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!current()) return;
      ForestBlockCache.prepare(catalog);
      widget.controller.diagnostics?.openingStage('geometria kész');
      if (!identical(_catalog, catalog)) setState(() => _catalog = catalog);
      while (true) {
        if (!mounted || !current()) return;
        requested = _scene(catalog);
        // A running loader may have started before this operation or scene.
        final trace = widget.controller.diagnostics;
        final operation = trace?.activeMeasurement;
        final captureToken = trace?.captureId;
        final requestRevision = _latestFrame?.state.revision;
        final requestState = _latestFrame?.state;
        _preparingRevision = requestRevision;
        _preparingState = requestState;
        _preparingScene = requested;
        _worldResourcesComplete = false;
        bool sceneCurrent() =>
            current() &&
            sameWorldInputs(requestState, _latestFrame?.state) &&
            requestRevision == _latestFrame?.state.revision &&
            _sameScene(requested, _scene(catalog));
        final templateStart = operation == null ? null : trace!.now;
        if (operation != null) {
          trace!.event(
            'assets',
            'asset_request',
            op: operation,
            captureToken: captureToken,
          );
        }
        int? assetStart;
        final preparationsBefore = BoardMetrics.imagePreparations;
        final initialScene = _worldSceneValue?.initialResources ?? requested;
        final preparationKey = (requestRevision, loadTheme, requested);
        final prepared = await _worldPreparer.prepare(
          key: preparationKey,
          catalog: catalog,
          scene: requested,
          initialScene: initialScene,
          pictures: pictures,
          theme: loadTheme,
          scheduled: widget.usePreparedTerrain,
          current: sceneCurrent,
          prepareInitialExtras: () async {
            final extras = forestAssetsFor(catalog, initialScene.artworks);
            final grounds = {
              for (final id in initialScene.artworks)
                catalog.artworks[id]!.ground,
            };
            final jobs = <Future<void> Function()>[
              for (final asset in extras.svg)
                if (!grounds.contains(asset))
                  () => prepareForestSvg(context, loadTheme.asset(asset)),
              for (final asset in extras.images)
                () => prepareForestImage(context, forestScreenImage(asset)),
              for (final asset in initialScene.cinema)
                if (!asset.endsWith('_ground.svg'))
                  () => prepareForestSvg(context, loadTheme.asset(asset)),
              if (initialScene.cinema.isNotEmpty)
                () => prepareForestImage(context, forestScreenImage(_photo)),
            ];
            await _worldPreparer.prepareExtras(
              jobs,
              scheduled: true,
              current: sceneCurrent,
            );
          },
          onUsable: (initial) async {
            if (!sceneCurrent()) return;
            setState(() {
              _partialScene = initialScene;
              _partialRevision = requestRevision;
              _partialState = requestState;
              _worldComplete = false;
              _assetsReady = true;
              _forestError = false;
            });
            await WidgetsBinding.instance.endOfFrame;
          },
          onTemplatesReady: templateStart == null
              ? null
              : () {
                  assetStart = trace!.now;
                  trace.event(
                    'assets',
                    'templates_ready',
                    op: operation,
                    captureToken: captureToken,
                    data: {
                      'duration_us': trace.now - templateStart,
                      'worldRevision': requestRevision,
                    },
                  );
                },
          onTimings: operation == null
              ? null
              : (timings) => trace!.event(
                  'assets',
                  'decode_timings',
                  op: operation,
                  captureToken: captureToken,
                  data: {...timings, 'worldRevision': requestRevision},
                ),
        );
        if (!current()) return;
        if (!sceneCurrent()) continue;
        if (prepared == null) {
          setState(() {
            _catalogLoading = false;
            _forestError = true;
            _failedScene = requested;
          });
          return;
        }
        final failed = prepared.failed;
        if (failed.isNotEmpty) {
          _worldPreparer.fail(preparationKey, StateError(failed.first));
        }
        final groundAssets = prepared.assets;
        final hits = prepared.hits;
        if (operation != null && assetStart != null) {
          trace!.event(
            'assets',
            'ground_ready',
            op: operation,
            captureToken: captureToken,
            data: {
              'wait_us': trace.now - assetStart!,
              'hits': hits,
              'misses': groundAssets.length - hits,
              'failed': failed.length,
              'worldRevision': requestRevision,
            },
          );
        }
        if (!current()) return;
        if (!sceneCurrent()) continue;
        widget.controller.diagnostics?.openingStage(
          failed.isEmpty ? 'pályaképek készek' : 'pályakép hiányzik',
        );
        final snapshot = _latestFrame;
        if (snapshot != null && failed.isNotEmpty) {
          final trace = widget.controller.diagnostics;
          for (final tile in snapshot.state.tiles) {
            final asset = snapshot.state.extended
                ? catalog.artworks[tile.variantId]?.ground
                : basicRoadAssets[tile.type];
            if (asset != null &&
                failed.contains(widget.theme.groundAsset(asset))) {
              trace?.assetFailed([
                tile.column,
                tile.row,
              ], widget.theme.groundAsset(asset));
            }
          }
          for (final station in snapshot.state.stations.values) {
            final asset = catalog
                .artworks['${station.key}_${station.size}x${station.size}']
                ?.ground;
            if (asset != null &&
                failed.contains(widget.theme.groundAsset(asset))) {
              trace?.assetFailed([
                station.anchor.column,
                station.anchor.row,
              ], widget.theme.groundAsset(asset));
            }
          }
          final selection = snapshot.selection;
          if (selection != null) {
            final asset = snapshot.state.extended
                ? catalog.artworks[snapshot.previewVariantId]?.ground
                : basicRoadAssets[snapshot.selected];
            if (asset != null &&
                failed.contains(widget.theme.groundAsset(asset))) {
              trace?.assetFailed([
                selection.column,
                selection.row,
              ], widget.theme.groundAsset(asset));
            }
          }
        }
        catalog.preparedScene = requested;
        _pictureScene = requested;
        _pictureTheme = widget.theme;
        setState(() {
          _worldComplete = !widget.usePreparedTerrain;
          if (!widget.usePreparedTerrain) {
            _completeRevision = requestRevision;
            _completeState = requestState;
          }
          _assetsReady = true;
          _forestError = failed.isNotEmpty;
          _failedAsset = failed.isEmpty ? null : failed.first;
          _failedScene = failed.isEmpty ? null : requested;
        });
        if (widget.preparedCatalog == null) {
          widget.onCatalogReady?.call(catalog);
        }
        final extras = forestAssetsFor(catalog, requested.artworks);
        final grounds = {
          for (final id in requested.artworks) catalog.artworks[id]!.ground,
        };
        final readyScene = requested;
        Future<void> extra(String asset, Future<void> load) async {
          try {
            await load;
          } catch (_) {
            if (!sceneCurrent() ||
                extrasRevision != _extrasRevision ||
                !_sameScene(readyScene, _scene(catalog))) {
              return;
            }
            _worldPreparer.fail(preparationKey, StateError(asset));
            setState(() {
              _forestError = true;
              _failedAsset ??= asset;
              _failedScene = readyScene;
            });
          }
        }

        if (!mounted) return;
        final extraJobs = <Future<void> Function()>[
          for (final asset in extras.svg)
            if (!grounds.contains(asset))
              () => extra(
                widget.theme.asset(asset),
                prepareForestSvg(context, widget.theme.asset(asset)),
              ),
          for (final asset in extras.images)
            () => extra(
              asset,
              prepareForestImage(context, forestScreenImage(asset)),
            ),
          for (final asset in requested.cinema)
            if (!asset.endsWith('_ground.svg'))
              () => extra(
                widget.theme.asset(asset),
                prepareForestSvg(context, widget.theme.asset(asset)),
              ),
          if (requested.cinema.isNotEmpty)
            () => extra(
              _photo,
              prepareForestImage(context, forestScreenImage(_photo)),
            ),
        ];
        final cardJobs = [
          for (final asset in requested.cards)
            () => extra(
              asset,
              prepareForestImage(
                context,
                ResizeImage.resizeIfNeeded(96, 96, AssetImage(asset)),
              ),
            ),
        ];
        if (!widget.usePreparedTerrain) extraJobs.addAll(cardJobs);
        Future<void> prepareRemaining() async {
          await _worldPreparer.prepareExtras(
            extraJobs,
            scheduled: widget.usePreparedTerrain,
            current: sceneCurrent,
          );
          if (!sceneCurrent()) return;
          if (widget.usePreparedTerrain) {
            setState(() {
              _worldComplete = true;
              _completeRevision = requestRevision;
              _completeState = requestState;
            });
          }
          if (widget.usePreparedTerrain) {
            await _worldPreparer.prepareExtras(
              cardJobs,
              scheduled: true,
              current: sceneCurrent,
            );
          }
        }

        final extrasFuture = prepareRemaining();
        if (!widget.usePreparedTerrain) {
          setState(() => _catalogLoading = false);
        }
        unawaited(
          extrasFuture.then((_) {
            if (!sceneCurrent() ||
                extrasRevision != _extrasRevision ||
                !_sameScene(readyScene, _scene(catalog))) {
              if (current() && widget.usePreparedTerrain) {
                setState(() => _catalogLoading = false);
              }
              return;
            }
            if (widget.usePreparedTerrain) {
              if (!_forestError) _worldPreparer.complete(preparationKey);
              setState(() {
                _worldComplete = true;
                _completeRevision = requestRevision;
                _completeState = requestState;
                _catalogLoading = false;
                _worldResourcesComplete = !_forestError;
              });
            } else if (!_forestError) {
              setState(() => _worldResourcesComplete = true);
            }
            if (assetStart != null) {
              trace!.event(
                'assets',
                'ready',
                op: operation,
                captureToken: captureToken,
                data: {
                  'duration_us': trace.now - assetStart!,
                  'imagePreparations':
                      BoardMetrics.imagePreparations - preparationsBefore,
                  'artworks': readyScene.artworks.length,
                  'cards': readyScene.cards.length,
                  'cinema': readyScene.cinema.length,
                },
              );
            }
          }),
        );
        return;
      }
    } catch (error, stack) {
      debugPrint('A pálya grafikájának betöltése sikertelen: $error\n$stack');
      if (!current()) return;
      widget.controller.diagnostics?.openingStage(
        'asset_error',
        error: 'katalógus',
      );
      setState(() {
        _catalogLoading = false;
        _forestError = true;
        _failedScene = requested;
      });
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final controller = widget.controller;
      final diagnostic = controller.diagnostics;
      final diagnosticOperation = diagnostic?.activeMeasurement;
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
      if (_catalogLoading &&
          _preparingRevision != null &&
          (_preparingRevision != state.revision ||
              (widget.usePreparedTerrain &&
                  !sameWorldInputs(_preparingState, state)))) {
        _worldPreparer.cancel();
        _extrasRevision++;
        _preparingRevision = null;
        _preparingState = null;
        _preparingScene = null;
        _catalogLoading = false;
      }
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
      final preparedCatalog = _catalog ?? widget.preparedCatalog;
      final catalog = preparedCatalog;
      if (catalog != null && needsCatalog) {
        if (_themeLoading && _themeRevision != state.revision) {
          _themeGeneration++;
          _themeLoading = false;
        }
        if (widget.requestedTheme != widget.theme && !_themeLoading) {
          _themeLoading = true;
          _worldResourcesComplete = false;
          _prepareTheme(catalog);
        }
        final scene = _scene(catalog);
        if (widget.usePreparedTerrain &&
            _catalogLoading &&
            _preparingScene != null &&
            !_sameScene(_preparingScene, scene)) {
          _worldPreparer.cancel();
          _extrasRevision++;
          _preparingRevision = null;
          _preparingState = null;
          _preparingScene = null;
          _catalogLoading = false;
        }
        if (catalog.preparedScene == null && widget.preparedCatalog != null) {
          catalog.preparedScene = scene;
        }
        if (_sameScene(catalog.preparedScene, scene)) {
          catalog.preparedScene = scene;
        }
        if (_forestError && !_sameScene(_failedScene, scene)) {
          _forestError = false;
          _failedScene = null;
        }
        if (!_catalogLoading &&
            (!_sameScene(catalog.preparedScene, scene) ||
                !_sameScene(_pictureScene, scene) ||
                _pictureTheme != widget.theme) &&
            !_forestError) {
          _catalogLoading = true;
          _loadForest();
        }
      }
      if (needsCatalog && preparedCatalog == null) {
        if (!_catalogLoading && !_forestError) {
          _catalogLoading = true;
          _loadForest();
        }
      }
      final assetsReady = !needsCatalog || _assetsReady;
      final usingPartial =
          widget.usePreparedTerrain &&
          !_worldComplete &&
          sameWorldInputs(_partialState, state) &&
          _partialRevision == state.revision &&
          _partialScene != null;
      final currentSceneReady =
          !widget.usePreparedTerrain ||
          !needsCatalog ||
          (_completeRevision == state.revision &&
              sameWorldInputs(_completeState, state)) ||
          usingPartial;
      final activeGeometry = catalog == null
          ? <String>{}
          : usingPartial
          ? _partialScene!.geometry
          : _scene(catalog).geometry;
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
            'loading': _catalogLoading,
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
                      : (_geometryVisible(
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
          _forestGeometry = _forestCache.resolve(
            catalog,
            _persistentPieces,
            occupied: occupied,
            persistentIdentity: state,
            coverage: widget.usePreparedTerrain
                ? (usingPartial ? _partialScene : null)
                : camera,
            preview:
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
        if (!hit) {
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
                ? _partialScene
                : null,
          );
          _coastInput = input;
        }
        if (started != null) {
          diagnostic!.event(
            'forest',
            'coast_prepare',
            op: diagnosticOperation,
            data: {
              'duration_us': diagnostic.now - started,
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

      bool mediaOpen(String station, String? media) =>
          (frame.stationAccess[station] ?? false) &&
          (media == null || state.earnedRewards.contains(media));
      final cardSpecs = <StationCardSpec>[
        if (state.showStationCards && catalog != null && assetsReady)
          for (final station in state.stations.values)
            if (intersects(station.anchor, station.size))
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
      final cards = _cardLayout.resolve(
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
        for (final prop in projectedProps) {
          objects.add((
            prop.depth,
            'forest-${prop.mark.worldPin}',
            [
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
                  (_worldSceneValue?.initialVisible.containsAll(
                        frame.visibleCells,
                      ) ??
                      false)));
      void tap(Offset p) {
        if (!interactiveReady) {
          _pendingBoardTaps.add((p, frame, widget.theme, camera.cellAt(p)));
          return;
        }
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
          final pending = List<(Offset, BoardFrame, MapArtworkTheme, Cell?)>.of(
            _pendingBoardTaps,
          );
          _pendingBoardTaps.clear();
          for (final (position, captured, theme, cell) in pending) {
            if (captured.camera == frame.camera &&
                theme == widget.theme &&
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
            ignoring: !interactiveReady && !_forestError,
            child: SizedBox(
              width: viewportSize.width,
              height: viewportSize.height,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  const Positioned.fill(
                    child: DecoratedBox(decoration: WaterVisual.background),
                  ),
                  if (widget.theme.waterAsset case final water?)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: SvgPicture.asset(
                          water,
                          fit: BoxFit.cover,
                          alignment: Alignment.topLeft,
                        ),
                      ),
                    ),
                  if ((!assetsReady || !interactiveReady) && !_forestError)
                    Positioned(
                      right: 4,
                      top: 4,
                      child: IgnorePointer(
                        child: Semantics(
                          key: const Key('water-board-loading'),
                          liveRegion: true,
                          label: 'Pálya betöltése',
                          child: const Icon(Icons.hourglass_empty),
                        ),
                      ),
                    ),
                  if (_forestError && needsCatalog)
                    Positioned(
                      left: 8,
                      right: 8,
                      top: 8,
                      child: Material(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'A pálya grafikája nem tölthető be.',
                                  ),
                                  Text(
                                    _failedAsset?.split('/').last ??
                                        'katalógus',
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                _worldPreparer.cancel();
                                final invalidate = widget.invalidateCatalog;
                                if (invalidate == null) {
                                  ForestCatalog.invalidate();
                                } else {
                                  invalidate();
                                }
                                setState(() {
                                  _forestError = false;
                                  _catalogLoading = true;
                                });
                                _loadForest();
                              },
                              child: const Text('Újra'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (widget.theme == MapArtworkTheme.classic &&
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
                          onDrawn: widget.onDrawn == null || !geometryReady
                              ? null
                              : (draws) => widget.onDrawn!(frame, draws),
                          onPaintStats:
                              widget.onPaintStats == null || !geometryReady
                              ? null
                              : (stats) => widget.onPaintStats!(frame, stats),
                          onPictureStats:
                              widget.onPaintStats == null || !geometryReady
                              ? null
                              : (stats) => widget.onPaintStats!(frame, stats),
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
        return !needsCatalog || _worldResourcesComplete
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
            Positioned(
              right: 4,
              top: 4,
              child: Semantics(
                key: Key('water-board-loading'),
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
  );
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

  @override
  void paint(Canvas canvas, Size size) {
    final walls = Path();
    final drop = Offset(
      0,
      camera.calibrationSide *
          camera.zoom /
          7 *
          (theme == MapArtworkTheme.dusk ? .14 : .085),
    );
    if (cinema != null) _paintCinema(walls, drop);
    for (final cell in cells) {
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
    canvas.drawPath(
      walls,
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
      theme != old.theme ||
      themePalette != old.themePalette ||
      !setEquals(cells, old.cells) ||
      !setEquals(skipCells, old.skipCells);
}
