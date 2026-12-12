import 'world_readiness_builder.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'board_capture_resources.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../application/water_board_store.dart';
import '../application/water_controller.dart';
import '../application/board_diagnostics.dart';
import 'board_diagnostic_console.dart';
import 'board_diagnostic_probe.dart';
import 'board_camera.dart';
import 'board_focus.dart';
import 'board_frame.dart';
import 'board_projection.dart';
import 'forest_catalog.dart';
import 'forest_world_preparer.dart';
import 'forest_picture_catalog.dart';
import 'map_artwork_theme.dart';
import 'forest_terrain.dart' show ForestDraw;
import 'reward_page.dart';
import 'water_board_view.dart';
import 'water_tile_view.dart';

const _names = {
  TileType.straight: 'Egyenes',
  TileType.curve: 'Kanyar',
  TileType.tee: 'Elágazás',
};

const _forestExamples = {
  TileType.straight: 'straight_meadow',
  TileType.curve: 'curve_meadow',
  TileType.tee: 'tee_glade',
};

class WaterPage extends StatefulWidget {
  const WaterPage({
    super.key,
    required this.controller,
    this.diagnostics,
    this.openingOperation,
    this.pictures,
    this.usePreparedTerrain = true,
  });
  final WaterController controller;
  final BoardDiagnostics? diagnostics;
  final int? openingOperation;
  final ForestPictureCatalog? pictures;
  final bool usePreparedTerrain;
  @override
  State<WaterPage> createState() => _WaterPageState();
}

class _WaterPageState extends State<WaterPage> with WidgetsBindingObserver {
  late final BoardDiagnostics _diagnostics;
  bool _decorativeWaterEnabled = true;
  bool _entryReactiveReported = false;
  ({
    int world,
    int camera,
    int edit,
    MapArtworkTheme theme,
    int capture,
    bool empty,
  })?
  _entryDrawProof;

  void _entryPublicationChanged() {
    if (_entryReactiveReported ||
        !_diagnostics.recording ||
        widget.openingOperation == null ||
        _entryDrawProof == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _reportEntryReactive();
    });
  }

  void _reportEntryReactive() {
    final proof = _entryDrawProof;
    if (_entryReactiveReported ||
        proof == null ||
        !_diagnostics.recording ||
        proof.capture != _diagnostics.captureId ||
        proof.theme != _artworkTheme ||
        proof.world != widget.controller.state?.revision ||
        proof.camera != widget.controller.cameraChanges.value ||
        proof.edit != widget.controller.diagnosticState()['editRevision'] ||
        !_editingReady) {
      return;
    }
    final status = _mapUsability(proof.capture);
    if (status['hitTest'] != true ||
        status['boardReady'] != true ||
        status['matchingWorldPaint'] != true) {
      return;
    }
    _entryReactiveReported = true;
    _diagnostics.event(
      'navigation',
      'entry_map_reactive',
      op: widget.openingOperation,
      captureToken: proof.capture,
      data: {
        ...status,
        'matchingPublication': true,
        'content': proof.empty ? 'empty_board' : 'draw_submitted',
      },
    );
  }

  final BoardFrameGeometryCache _frameGeometry = BoardFrameGeometryCache();
  final ForestWorldPreparer _worldPreparer = ForestWorldPreparer();
  bool get _editingReady =>
      !widget.usePreparedTerrain ||
      (_requestedTheme == _artworkTheme &&
          _worldPreparer.matches(widget.controller, _artworkTheme));

  final GlobalKey _compactBodyKey = GlobalKey();
  final GlobalKey _compactZoomKey = GlobalKey();
  final GlobalKey _compactBoardKey = GlobalKey();
  final GlobalKey _worldProbeKey = GlobalKey();
  Map<String, Object?>? _lastWorldPaint;
  int? _lastWorldPaintCapture;
  int _worldPaintNumber = 0;
  double? _terminalTop;
  Rect? _terminalOnBoard;
  bool _hudScheduled = false;
  bool _surfaceReported = false;
  final BoardCaptureResources _captureResources = BoardCaptureResources();
  final Set<int> _scheduledFrameOps = {};
  void _watchNextFrame(int op) {
    if (!_scheduledFrameOps.add(op)) return;
    final token = _diagnostics.captureId;
    final requested = _diagnostics.now;
    _diagnostics.event('frame', 'frame_requested', op: op);
    WidgetsBinding.instance.scheduleFrameCallback((_) {
      _scheduledFrameOps.remove(op);
      _diagnostics.event(
        'frame',
        'next_frame_begin',
        op: op,
        captureToken: token,
        data: {
          'wait_us': _diagnostics.now - requested,
          'pairing': 'application_scheduler_callback',
        },
      );
    });
  }

  Map<String, Object?> _worldPaintDetails(
    BoardFrame frame,
    int cameraRevision,
    String shell, {
    int? captureToken,
  }) {
    if (_diagnostics.needsDrawReport &&
        frame.state.tiles.isEmpty &&
        frame.state.stations.isEmpty) {
      final editRevision =
          widget.controller.diagnosticState()['editRevision'] as int;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _reportDraws(
          frame,
          cameraRevision,
          editRevision,
          const [],
          captureToken: captureToken,
        ),
      );
    }
    final target = _diagnostics.lastPlacedTarget;
    final cell = target == null ? null : Cell(target[0], target[1]);
    final details = <String, Object?>{
      'worldRevision': frame.state.revision,
      'cameraRevision': cameraRevision,
      'editRevision': widget.controller.diagnosticState()['editRevision'],
      'visibleCells': frame.visibleCells.length,
      'shell': shell,
      'contentAssociation': 'boundary_revision',
      'target': target,
      if (cell != null)
        'targetVisible':
            frame.visibleCells.contains(cell) &&
            frame.state.tiles.any(
              (tile) => tile.column == cell.column && tile.row == cell.row,
            ),
    };
    if (captureToken == null || captureToken == _diagnostics.captureId) {
      _lastWorldPaint = details;
      _lastWorldPaintCapture = captureToken ?? _diagnostics.captureId;
      _worldPaintNumber++;
    }
    return details;
  }

  int? _scrollOperation, _scrollToken, _scrollPaintUs;
  double? _scrollPixels, _scrollPaintPixels;
  Map<String, Object?>? _scrollPaintState;
  bool _scrollEnded = false;
  void _finishScroll(Map<String, Object?> state, int drawUs) {
    final board =
        _compactBoardKey.currentContext?.findRenderObject() as RenderBox?;
    final body =
        _compactBodyKey.currentContext?.findRenderObject() as RenderBox?;
    final visible =
        board != null &&
        body != null &&
        board.hasSize &&
        body.hasSize &&
        (board.localToGlobal(Offset.zero) & board.size).overlaps(
          body.localToGlobal(Offset.zero) & body.size,
        );
    _diagnostics.event(
      'scroll',
      visible ? 'scroll_frame_submitted' : 'outside_view',
      op: _scrollOperation,
      captureToken: _scrollToken,
      data: {
        ...state,
        'draw_us': drawUs,
        'boardVisible': visible,
        'contentAssociation':
            'actual viewport child paint at final scroll offset; retained layers may be reused',
        'physicalVisibility': 'unknown',
      },
    );
    _scrollOperation = null;
    _scrollEnded = false;
  }

  Widget _scrollViewport(Widget child) => BoardDiagnosticProbe(
    session: _diagnostics,
    source: 'scroll',
    kind: 'viewport_paint',
    operation: () => _scrollOperation,
    details: () {
      final state = widget.controller.diagnosticState();
      _scrollPaintUs = _diagnostics.now;
      _scrollPaintPixels = _scrollPixels;
      _scrollPaintState = state;
      if (_scrollEnded) _finishScroll(state, _scrollPaintUs!);
      return state;
    },
    child: child,
  );
  bool _scrollTrace(ScrollNotification notification) {
    _updateHud();
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      if (_scrollOperation != null) {
        _diagnostics.event(
          'operation',
          'superseded',
          op: _scrollOperation,
          captureToken: _scrollToken,
        );
      }
      _scrollEnded = false;
      _scrollPaintUs = null;
      _scrollPaintState = null;
      _scrollPaintPixels = null;
      _scrollPixels = notification.metrics.pixels;
      _scrollOperation = _diagnostics.accept('scroll');
      _scrollToken = _diagnostics.captureId;
      _diagnostics.event(
        'input',
        'gesture_start',
        op: _scrollOperation,
        captureToken: _scrollToken,
        data: {
          ...widget.controller.diagnosticState(),
          'pixels': notification.metrics.pixels,
        },
      );
    } else if (_scrollOperation != null &&
        notification is ScrollUpdateNotification) {
      _scrollPixels = notification.metrics.pixels;
      _diagnostics.event(
        'input',
        'gesture_update',
        op: _scrollOperation,
        captureToken: _scrollToken,
        data: {
          'pixels': notification.metrics.pixels,
          'delta': notification.scrollDelta,
        },
      );
    } else if (_scrollOperation != null &&
        notification is ScrollEndNotification) {
      final op = _scrollOperation, token = _scrollToken;
      _diagnostics.event(
        'input',
        'gesture_end',
        op: op,
        captureToken: token,
        data: {'pixels': notification.metrics.pixels},
      );
      _scrollPixels = notification.metrics.pixels;
      _scrollEnded = true;
      if (_scrollPaintUs != null &&
          _scrollPaintPixels == _scrollPixels &&
          _scrollPaintState != null) {
        _finishScroll(_scrollPaintState!, _scrollPaintUs!);
      }
    }
    return false;
  }

  void _updateHud() {
    if (_hudScheduled || _fullscreen) return;
    _hudScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _hudScheduled = false;
      if (!mounted || _fullscreen) return;
      final body =
          _compactBodyKey.currentContext?.findRenderObject() as RenderBox?;
      final zoom =
          _compactZoomKey.currentContext?.findRenderObject() as RenderBox?;
      final board =
          _compactBoardKey.currentContext?.findRenderObject() as RenderBox?;
      if (body == null ||
          zoom == null ||
          board == null ||
          !body.hasSize ||
          !zoom.hasSize ||
          !board.hasSize) {
        return;
      }
      final zoomTop = body.globalToLocal(zoom.localToGlobal(Offset.zero)).dy;
      final bottom =
          body.size.height - 48 - MediaQuery.paddingOf(context).bottom - 8;
      final visible = zoomTop >= 56 && zoomTop + 48 <= body.size.height;
      final top = (visible ? zoomTop - 56 : bottom).clamp(
        0.0,
        bottom.clamp(0.0, body.size.height),
      );
      final global = body.localToGlobal(Offset(8, top));
      final local = board.globalToLocal(global);
      final occlusion = Rect.fromLTWH(local.dx, local.dy, 48, 48);
      if (_terminalTop != top || _terminalOnBoard != occlusion) {
        setState(() {
          _terminalTop = top;
          _terminalOnBoard = occlusion;
        });
      }
    });
  }

  void _startCapture() {
    if (_diagnostics.manualRecording) return;
    final size = MediaQuery.sizeOf(context);
    _diagnostics.startLagCapture({
      'appSha': const String.fromEnvironment(
        'HAJNAL_BUILD_SHA',
        defaultValue: 'unknown',
      ),
      'buildMode': kProfileMode
          ? 'profile'
          : kReleaseMode
          ? 'release'
          : 'debug',
      'platform': defaultTargetPlatform.name,
      'renderer': widget.usePreparedTerrain ? 'prepared' : 'legacy',
      'decorativeWaterEnabled': _decorativeWaterEnabled,
      'artworkTheme': _artworkTheme.name,
      'model': 'unknown',
      'osVersion': 'unknown',
      'refreshRate': View.of(context).display.refreshRate,
      'vsyncBudget_us': (1000000 / View.of(context).display.refreshRate)
          .round(),
      'screenDp': [size.width, size.height],
      'shell': _fullscreen ? 'fullscreen' : 'compact',
      'mapState': widget.controller.diagnosticState(),
    }, onStopped: _endCaptureResources);
    _diagnostics.onFrameRequested = _watchNextFrame;
    _scheduledFrameOps.clear();
    _captureResources.start(_diagnostics);
  }

  void _stopCapture() {
    if (!_diagnostics.recording) return;
    _diagnostics.stop();
  }

  void _endCaptureResources() => _captureResources.stop();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _diagnostics.event('lifecycle', state.name);
  }

  void _openDiagnostics() {
    final op = _diagnostics.accept('panel_open');
    _diagnostics.event('panel', 'open_request', op: op);
    showDialog<void>(
      context: context,
      builder: (_) => BoardDiagnosticConsole(
        session: _diagnostics,
        start: _startCapture,
        stop: _stopCapture,
        openOperation: op,
        decorativeWaterEnabled: _decorativeWaterEnabled,
        onDecorativeWaterChanged: (value) => setState(() {
          _decorativeWaterEnabled = value;
          _diagnostics.environment['decorativeWaterEnabled'] = value;
        }),
      ),
    );
  }

  Widget _terminalButton() => ListenableBuilder(
    listenable: _diagnostics,
    builder: (context, _) => Material(
      shape: WaterVisual.diagnosticButtonShape,
      color: Theme.of(context).colorScheme.surface,
      child: Stack(
        children: [
          _TracedControl(
            controller: widget.controller,
            action: 'panel_open',
            child: IconButton(
              tooltip: 'Diagnosztikai terminál',
              onPressed: _openDiagnostics,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: const Icon(Icons.terminal),
            ),
          ),
          if (_diagnostics.recording)
            const Positioned(
              right: 6,
              top: 6,
              child: CircleAvatar(
                radius: 4,
                backgroundColor: WaterVisual.diagnosticRecording,
              ),
            ),
        ],
      ),
    ),
  );
  bool _dialogOpen = false;
  bool _rewardOpen = false;
  bool _fullscreen = false;
  MapArtworkTheme _artworkTheme = MapArtworkTheme.classic;
  MapArtworkTheme _requestedTheme = MapArtworkTheme.classic;
  Map<String, Color>? _artworkPalette;
  String? _panel;
  Future<ForestCatalog>? _catalog;
  ForestCatalog? _preparedCatalog;
  AssetBundle? _pictureBundle;
  ForestPictureCatalog? _pictures;
  Object? _actionTextMetricsKey;
  Size? _actionTextMetrics;

  Future<ForestCatalog> _loadCatalog() => _catalog ??= ForestCatalog.load();

  Widget _themeControl() => Semantics(
    label: 'Térképgrafika',
    child: SizedBox(
      width: (108 * MediaQuery.textScalerOf(context).scale(1)).clamp(108, 216),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: SegmentedButton<MapArtworkTheme>(
          style: SegmentedButton.styleFrom(
            padding: EdgeInsets.zero,
            textStyle: Theme.of(context).textTheme.labelMedium,
          ),
          segments: const [
            ButtonSegment(value: MapArtworkTheme.classic, label: Text('Régi')),
            ButtonSegment(value: MapArtworkTheme.dusk, label: Text('Alkony')),
          ],
          selected: {_requestedTheme},
          showSelectedIcon: false,
          onSelectionChanged: (value) =>
              setState(() => _requestedTheme = value.single),
        ),
      ),
    ),
  );

  void _themeReady(MapArtworkTheme theme, Map<String, Color>? palette) {
    if (!mounted || theme != _requestedTheme) return;
    setState(() {
      _artworkTheme = theme;
      _artworkPalette = palette;
    });
  }

  void _themeError(String error) {
    if (!mounted) return;
    setState(() => _requestedTheme = _artworkTheme);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('A térképgrafika nem tölthető be: $error')),
    );
  }

  void _invalidateCatalog() {
    ForestCatalog.invalidate();
    _catalog = null;
  }

  void _acceptCatalog(ForestCatalog catalog) {
    if (!mounted) return;
    setState(() {
      _preparedCatalog = catalog;
      _catalog = Future.value(catalog);
    });
  }

  Size _measureActionText(
    BuildContext context,
    List<String> labels,
    TextStyle style,
    double maxWidth,
  ) {
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final key = (labels[0], labels[1], style, direction, scaler, maxWidth);
    if (_actionTextMetricsKey == key) return _actionTextMetrics!;
    var measuredWidth = 0.0;
    var measuredHeight = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: direction,
        textScaler: scaler,
      )..layout(maxWidth: maxWidth - 12);
      if (painter.width > measuredWidth) measuredWidth = painter.width;
      if (painter.height > measuredHeight) measuredHeight = painter.height;
      painter.dispose();
    }
    _actionTextMetricsKey = key;
    return _actionTextMetrics = Size(measuredWidth, measuredHeight);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    if (!identical(bundle, _pictureBundle)) {
      if (widget.pictures == null) _pictures?.dispose();
      _pictureBundle = bundle;
      _pictures =
          widget.pictures ??
          ForestPictureCatalog(
            bundle: bundle,
            maximumPictures: 128,
            scheduled: widget.usePreparedTerrain,
          );
    }
  }

  @override
  void initState() {
    super.initState();
    _diagnostics = widget.diagnostics ?? BoardDiagnostics();
    if (!widget.usePreparedTerrain && widget.openingOperation != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _diagnostics.event(
          'navigation',
          'shell_ready',
          op: widget.openingOperation,
        );
      });
    }
    WidgetsBinding.instance.addObserver(this);
    widget.controller.diagnostics = _diagnostics;
    _diagnostics.onFrameRequested = _watchNextFrame;
    widget.controller.addListener(_syncPanel);
    _worldPreparer.addListener(_entryPublicationChanged);
  }

  Map<String, Object?> _mapUsability(int token) {
    final box = _worldProbeKey.currentContext?.findRenderObject() as RenderBox?;
    var hit = false;
    if (box != null &&
        box.attached &&
        box.hasSize &&
        ModalRoute.of(context)?.isCurrent == true) {
      final result = HitTestResult();
      RendererBinding.instance.hitTestInView(
        result,
        box.localToGlobal(box.size.center(Offset.zero)),
        View.of(context).viewId,
      );
      hit = result.path.any((entry) => identical(entry.target, box));
    }
    var boardReady = false;
    void checkBoard(Element element) {
      if (element.widget.key == const Key('water-board')) {
        boardReady = true;
      } else if (!boardReady) {
        element.visitChildElements(checkBoard);
      }
    }

    _worldProbeKey.currentContext?.visitChildElements(checkBoard);
    final state = widget.controller.diagnosticState();
    final paint = _lastWorldPaint;
    final matchesPaint =
        _lastWorldPaintCapture == token &&
        paint != null &&
        paint['worldRevision'] == state['worldRevision'] &&
        paint['cameraRevision'] == state['cameraRevision'] &&
        paint['editRevision'] == state['editRevision'];
    return {
      ...state,
      'boardReady': boardReady,
      'hitTest': hit,
      'matchingWorldPaint': matchesPaint,
      if (matchesPaint) 'worldPaintNumber': _worldPaintNumber,
      'physicalVisibility': 'unknown',
    };
  }

  void _reportDraws(
    BoardFrame frame,
    int cameraRevision,
    int editRevision,
    List<ForestDraw> draws, {
    int? captureToken,
    int? operation,
  }) {
    if (captureToken != null && captureToken != _diagnostics.captureId) return;
    if (!mounted ||
        widget.controller.state?.revision != frame.state.revision ||
        widget.controller.cameraChanges.value != cameraRevision ||
        widget.controller.diagnosticState()['editRevision'] != editRevision) {
      return;
    }
    _diagnostics.event(
      'frame',
      'post_frame_report',
      op: operation,
      captureToken: captureToken,
      data: {
        'worldRevision': frame.state.revision,
        'cameraRevision': cameraRevision,
        'editRevision': editRevision,
      },
    );
    if (!_entryReactiveReported &&
        widget.openingOperation != null &&
        (draws.isNotEmpty ||
            (frame.state.tiles.isEmpty && frame.state.stations.isEmpty))) {
      _entryDrawProof = (
        world: frame.state.revision,
        camera: cameraRevision,
        edit: editRevision,
        theme: _artworkTheme,
        capture: captureToken ?? _diagnostics.captureId,
        empty: draws.isEmpty,
      );
      _reportEntryReactive();
    }
    _diagnostics.submittedFrame(
      preparationOperation: operation,
      worldRevision: frame.state.revision,
      cameraRevision: cameraRevision,
      editRevision: editRevision,
      roads: frame.state.tiles.length,
      stations: frame.state.stations.length,
      visibleCells: [
        for (final cell in frame.visibleCells) [cell.column, cell.row],
      ],
      draws: [
        for (final draw in draws)
          {
            'cell': [draw.cell.column, draw.cell.row],
            'kind': draw.kind,
            'asset': draw.asset,
            'preview': draw.preview,
          },
      ],
    );
  }

  void _reportPaintStats(
    BoardFrame frame,
    int cameraRevision,
    int editRevision,
    Map<String, Object?> stats, {
    int? operation,
    int? captureToken,
  }) {
    final op = operation;
    if (!mounted ||
        op == null ||
        widget.controller.state?.revision != frame.state.revision ||
        widget.controller.cameraChanges.value != cameraRevision ||
        widget.controller.diagnosticState()['editRevision'] != editRevision) {
      return;
    }
    _diagnostics.event(
      'renderer',
      stats['phase'] == 'retained' ? 'retained_counts' : 'paint_counts',
      op: op,
      captureToken: captureToken,
      data: {
        ...stats,
        'worldRevision': frame.state.revision,
        'cameraRevision': cameraRevision,
        'editRevision': editRevision,
        'camera':
            '${frame.camera.worldFocus.dx},${frame.camera.worldFocus.dy}'
            '/${frame.camera.viewport.width}x${frame.camera.viewport.height}',
        'zoom': frame.camera.zoom,
        'selection': frame.selection == null
            ? null
            : [frame.selection!.column, frame.selection!.row],
        'turns': frame.turns,
        'previewVariant': frame.previewVariantId,
        'previewSeed': frame.previewSeed,
      },
    );
  }

  void _syncPanel() {
    final controller = widget.controller;
    final next =
        controller.placedSelection != null ||
            (_panel == 'road' && controller.target == null)
        ? null
        : _panel;
    if (mounted) setState(() => _panel = next);
  }

  @override
  void didUpdateWidget(covariant WaterPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.diagnostics = null;
      widget.controller.diagnostics = _diagnostics;
      oldWidget.controller.stationFocusResolver = null;
      oldWidget.controller.cameraMoveResolver = null;
      oldWidget.controller.cameraVisibilityResolver = null;
      oldWidget.controller.removeListener(_syncPanel);
      widget.controller.addListener(_syncPanel);
    }
  }

  @override
  void dispose() {
    _stopCapture();
    _worldPreparer.cancel();
    _worldPreparer.removeListener(_entryPublicationChanged);
    _worldPreparer.dispose();
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.diagnostics = null;
    _diagnostics.dispose();
    if (widget.pictures == null) _pictures?.dispose();
    widget.controller.stationFocusResolver = null;
    widget.controller.cameraMoveResolver = null;
    widget.controller.cameraVisibilityResolver = null;
    widget.controller.removeListener(_syncPanel);
    super.dispose();
  }

  void _useCamera(BoardFrame frame) {
    final camera = frame.camera;
    widget.controller.cameraVisibilityResolver = (origin, cell) {
      final focused = BoardCamera(
        viewport: camera.viewport,
        calibrationSide: camera.calibrationSide,
        worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
        viewportFocus: camera.viewportFocus,
        projection: camera.projection,
        zoom: widget.controller.zoom,
        worldBounds: camera.worldBounds,
      );
      return !focused.clippedCellPath(cell).getBounds().isEmpty;
    };
    widget.controller.cameraMoveResolver = (origin, dx, dy) {
      final current = camera.effectiveFocusFor(
        Offset(origin.column + 3.5, origin.row + 3.5),
      );
      final desired = current + Offset(dx.toDouble(), dy.toDouble());
      final effective = camera.effectiveFocusFor(desired);
      if ((effective - current).distance < .000001) return null;
      final next = Cell(
        (desired.dx - 3.5).round().clamp(-3, 10),
        (desired.dy - 3.5).round().clamp(-3, 10),
      );
      final actual = camera.effectiveFocusFor(
        Offset(next.column + 3.5, next.row + 3.5),
      );
      return (actual - current).distance < .000001 ? null : next;
    };
    widget.controller.stationFocusResolver = (station, origin) =>
        focusBoardOnStation(
          camera: frame.camera,
          origin: origin,
          station: station,
        );
  }

  Future<void> _openStation(
    String key, {
    bool fromBoard = true,
    String? mediaKey,
  }) async {
    final controller = widget.controller;
    final requestedOp = _diagnostics.accept('photo_open');
    final requestedToken = _diagnostics.captureId;
    _diagnostics.event(
      'photo',
      'access_begin',
      op: requestedOp,
      data: {'station': key, ...controller.diagnosticState()},
    );
    if (_rewardOpen || (fromBoard && !controller.canOpenStation(key))) {
      _diagnostics.event(
        'photo',
        'rejected',
        op: requestedOp,
        data: {'reason': 'busy_or_locked'},
      );
      return;
    }
    _rewardOpen = true;
    int? routeOpenOp, routeCloseOp, captureToken;
    var imagePresented = false;
    var imageFailed = false;
    try {
      final media = controller.stationMedia(key);
      final selected =
          media.where((item) => item.key == mediaKey).firstOrNull ??
          (mediaKey == null ? media.firstOrNull : null);
      if (!mounted || selected == null) {
        _diagnostics.event(
          'photo',
          'rejected',
          op: requestedOp,
          data: {'reason': 'no_media_or_unmounted'},
        );
        return;
      }
      if (fromBoard && !controller.canOpenStation(key)) {
        _diagnostics.event(
          'photo',
          'rejected',
          op: requestedOp,
          data: {'reason': 'access_changed'},
        );
        return;
      }
      final rewardKey = selected.key;
      if ((!fromBoard && rewardKey == null) ||
          (rewardKey != null &&
              controller.state?.earnedRewards.contains(rewardKey) != true)) {
        _diagnostics.event(
          'photo',
          'rejected',
          op: requestedOp,
          data: {'reason': 'unearned_reward'},
        );
        return;
      }
      final openOp = requestedOp;
      final token = requestedToken;
      _diagnostics.event(
        'photo',
        'access_end',
        op: openOp,
        captureToken: token,
      );
      routeOpenOp = openOp;
      captureToken = token;
      _diagnostics.event(
        'photo',
        'navigator_push',
        op: openOp,
        captureToken: token,
      );
      _diagnostics.event(
        'photo',
        'route_start',
        op: openOp,
        data: {
          ...controller.diagnosticState(),
          'asset': selected.asset,
          'reward': rewardKey,
          'cache': RewardPageState.cacheStatus(
            selected.asset,
            configuration: createLocalImageConfiguration(context),
          ),
        },
      );
      int? closeOp;
      final route = _RewardRoute(
        builder: (_) => RewardPage(
          asset: selected.asset,
          title: selected.label,
          isSvg: selected.asset.endsWith('.svg'),
          onTrace: (stage, data) => _diagnostics.event(
            'photo',
            stage,
            op: openOp,
            captureToken: token,
            data: data,
          ),
          wrapImage: (child) => BoardDiagnosticProbe(
            session: _diagnostics,
            source: 'photo',
            kind: 'image_content_submit',
            operation: () => openOp,
            captureToken: token,
            details: () => {
              'asset': selected.asset,
              'physicalVisibility': 'unknown',
            },
            child: child,
          ),
          onVariantResolved: (data) {
            _diagnostics.event(
              'photo',
              'variant_resolved',
              op: openOp,
              captureToken: token,
              data: data,
            );
          },
          wrapCloseButton: (button) => _TracedControl(
            controller: controller,
            action: 'photo_close',
            hud: false,
            child: button,
          ),
          onLoadError: () {
            if (imageFailed) return;
            imageFailed = true;
            _diagnostics.event(
              'photo',
              'image_error',
              op: openOp,
              captureToken: token,
            );
          },
          onPresented: () {
            imagePresented = true;
            _diagnostics.event(
              'photo',
              'image_presented',
              op: openOp,
              captureToken: token,
              data: controller.diagnosticState(),
            );
            if (rewardKey != null) {
              unawaited(controller.markNamedRewardShown(rewardKey));
            }
          },
          onCloseStarted: () {
            if (_diagnostics.captureId != token) return;
            if (!imagePresented && !imageFailed) {
              _diagnostics.event(
                'photo',
                'closed_before_presented',
                op: openOp,
                captureToken: token,
              );
            }
            closeOp = _diagnostics.accept('photo_close');
            routeCloseOp = closeOp;
            _diagnostics.event(
              'photo',
              'close_started',
              op: closeOp,
              captureToken: token,
              data: controller.diagnosticState(),
            );
          },
        ),
      );
      await Navigator.of(context).push(route);
      await route.completed;
      if (mounted && closeOp != null) {
        _diagnostics.event(
          'photo',
          'transition_end',
          op: closeOp,
          captureToken: token,
          data: controller.diagnosticState(),
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final status = _mapUsability(token);
          _diagnostics.event(
            'photo',
            status['hitTest'] == true &&
                    status['boardReady'] == true &&
                    status['matchingWorldPaint'] == true
                ? 'map_usable'
                : 'map_frame_unknown',
            op: closeOp,
            captureToken: token,
            data: status,
          );
        });
        WidgetsBinding.instance.ensureVisualUpdate();
      }
    } catch (_) {
      _diagnostics.event(
        'photo',
        'route_error',
        op: routeCloseOp ?? routeOpenOp,
        captureToken: captureToken,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('A képet most nem sikerült megnyitni.')),
        );
      }
    } finally {
      _rewardOpen = false;
    }
  }

  Future<void> _askReset() async {
    final state = widget.controller.state;
    if (state == null || widget.controller.saving) return;
    final accepted = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Visszaállítod a pályát?',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              Text(
                'A ${state.tiles.length} lerakott lapka visszakerül a készletedbe, az állomások helye felszabadul. A már megszerzett képek megmaradnak.',
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Mégse'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Pálya visszaállítása'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (accepted == true && mounted) {
      await widget.controller.reset(state.revision);
    }
  }

  void _askAboutOldBoard() {
    if (_dialogOpen) return;
    _dialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !widget.controller.incompatible) {
        _dialogOpen = false;
        return;
      }
      final count = widget.controller.state!.tiles.length;
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            'A korábbi próbatábládon $count útlapka van. A lapkák visszakerülnek a készletedbe, a helyszínek lekerülnek a pályáról. A megszerzett képek megmaradnak.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Később'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Visszaveszem a lapkákat'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (accepted == true) {
        await widget.controller.reclaim();
        _dialogOpen = false;
        if (mounted && widget.controller.incompatible) setState(() {});
      } else {
        Navigator.of(context).pop();
      }
    });
  }

  void _back() {
    if (widget.controller.placedSelection != null) {
      widget.controller.closeSelection();
    } else if (_panel != null) {
      setState(() => _panel = null);
    } else if (_fullscreen) {
      setState(() => _fullscreen = false);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _toggleFullscreen() => setState(() => _fullscreen = !_fullscreen);

  Future<void> _chooseStation(String key) async {
    final controller = widget.controller;
    if (controller.state?.stations.containsKey(key) == true) {
      setState(() => _panel = null);
      await controller.deployStation(key);
      return;
    }
    if (!_editingReady) return;
    controller.closeSelection();
    setState(() => _panel = _panel == key ? null : key);
  }

  Widget _sizeButtons(String key) {
    final availability = widget.controller.stationAvailability(key);
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final size in widget.controller.stationAllowedSizes(key))
          _TracedControl(
            controller: widget.controller,
            action: 'deploy_station',
            child: SizedBox(
              width: 56,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 72),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                onPressed:
                    !_editingReady ||
                        availability[size]?.fits != true ||
                        widget.controller.saving
                    ? null
                    : () async {
                        await widget.controller.deployStation(
                          key,
                          requestedSize: size,
                        );
                        if (mounted &&
                            widget.controller.state?.stations.containsKey(
                                  key,
                                ) ==
                                true) {
                          setState(() => _panel = null);
                        }
                      },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(
                      dimension: 32,
                      child: FutureBuilder<ForestCatalog>(
                        future: _loadCatalog(),
                        builder: (context, snapshot) {
                          final art =
                              snapshot.data?.artworks['${key}_${size}x$size'];
                          final preview = _artworkTheme.stationPreview(
                            key,
                            size,
                            art?.preview,
                          );
                          return preview == null
                              ? const SizedBox.shrink()
                              : Image.asset(preview);
                        },
                      ),
                    ),
                    FittedBox(child: Text('$size×$size')),
                    FittedBox(
                      child: Text(
                        widget.controller.stationSizeStatus(key, size),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _fullscreenIcon(
    BuildContext context,
    IconData value,
    String label,
    VoidCallback? action,
  ) => IconButton(
    tooltip: label,
    style: WaterVisual.cameraButton(HajnalStyle.of(context)),
    onPressed: action,
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    icon: Icon(value),
  );

  Widget _fullscreenStationControls(BuildContext context, WaterState state) {
    final controller = widget.controller;
    final stationNames = controller.stationNames;
    return Column(
      children: [
        for (final entry in stationNames.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: IconButton(
              tooltip: entry.value,
              style: WaterVisual.cameraButton(HajnalStyle.of(context)),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed:
                  (!_editingReady && !state.stations.containsKey(entry.key)) ||
                      controller.saving ||
                      controller.incompatible ||
                      (entry.key != 'lookout' && state.lookout == null)
                  ? null
                  : () {
                      controller.closeSelection();
                      if (state.stations.containsKey(entry.key)) {
                        controller.deployStation(entry.key);
                        setState(() => _panel = null);
                      } else {
                        setState(
                          () => _panel = _panel == entry.key ? null : entry.key,
                        );
                      }
                    },
              icon: FutureBuilder<ForestCatalog>(
                future: _loadCatalog(),
                builder: (context, snapshot) {
                  final size = controller.stationSize(entry.key);
                  final art =
                      snapshot.data?.artworks['${entry.key}_${size}x$size'];
                  final preview = _artworkTheme.stationPreview(
                    entry.key,
                    size,
                    art?.preview,
                  );
                  return preview != null
                      ? Image.asset(preview)
                      : entry.key == 'garden_cinema'
                      ? SvgPicture.asset(
                          _artworkTheme.asset(
                            'assets/artwork/milestones/sea/garden_cinema.svg',
                          ),
                        )
                      : const Icon(Icons.place_outlined);
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _fullscreenStockControls(BuildContext context, WaterState state) {
    final controller = widget.controller;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final type in TileType.values)
          _TracedControl(
            controller: controller,
            action: 'select_type',
            child: IconButton(
              style: WaterVisual.cameraButton(HajnalStyle.of(context)),
              tooltip: '${_names[type]} ×${state.counts[type] ?? 0}',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: !_editingReady || state.lookout == null
                  ? null
                  : () {
                      controller.selectType(type);
                      setState(
                        () =>
                            _panel = controller.target == null ? null : 'road',
                      );
                    },
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  SizedBox.square(
                    dimension: 28,
                    child: state.extended
                        ? FutureBuilder<ForestCatalog>(
                            future: _loadCatalog(),
                            builder: (context, snapshot) {
                              final art = snapshot
                                  .data
                                  ?.artworks[_forestExamples[type]];
                              return art == null
                                  ? const SizedBox.shrink()
                                  : Image.asset(
                                      _artworkTheme.asset(art.preview),
                                    );
                            },
                          )
                        : WaterTileView(
                            type: type,
                            turns: 0,
                            theme: _artworkTheme,
                          ),
                  ),
                  Positioned(
                    right: -5,
                    bottom: -5,
                    child: Text('${state.counts[type] ?? 0}'),
                  ),
                ],
              ),
            ),
          ),
        _TracedControl(
          controller: controller,
          action: 'add_stock',
          child: _fullscreenIcon(
            context,
            Icons.add,
            '+1 lapka',
            _editingReady ? () => controller.add() : null,
          ),
        ),
      ],
    );
  }

  Widget _fullscreenBoard(
    BuildContext context,
    WaterState state,
    Widget stationControls,
    Widget stockControls,
  ) {
    final controller = widget.controller;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final compactSide = (width - 32).clamp(1.0, height - 32);
        final railHeight =
            (height -
                    MediaQuery.paddingOf(context).top -
                    MediaQuery.paddingOf(context).bottom -
                    128)
                .clamp(0.0, controller.stationNames.length * 60.0);
        final origin = controller.origin;
        final projection = state.perspective
            ? BoardProjection.perspective()
            : BoardProjection.flat();
        final inset = MediaQuery.paddingOf(context);
        final panelIndex = controller.stationNames.keys.toList().indexOf(
          _panel ?? '',
        );
        // The size and fit status occupy two scaled text rows below the preview.
        final panelHeight = (MediaQuery.textScalerOf(context).scale(48) + 104)
            .clamp(132.0, height - inset.top - inset.bottom);
        final panelWidth = (MediaQuery.textScalerOf(context).scale(108) + 16)
            .clamp(
              204.0,
              (width - inset.left - inset.right - 74).clamp(204.0, width),
            );
        final hasActions =
            _panel == 'road' || controller.placedSelection != null;
        final actionLabels = controller.placedSelection != null
            ? const ['Bezárás', 'Törlés']
            : const ['Forgatás', 'Lerakás'];
        final actionStyle = Theme.of(context).textTheme.labelLarge!;
        final maxActionWidth = (width - inset.left - inset.right - 16).clamp(
          96.0,
          width,
        );
        final actionTextSize = hasActions
            ? _measureActionText(
                context,
                actionLabels,
                actionStyle,
                maxActionWidth,
              )
            : Size.zero;
        final actionWidth = (actionTextSize.width + 12).ceilToDouble().clamp(
          96.0,
          maxActionWidth,
        );
        final actionHeight = (actionTextSize.height + 12).ceilToDouble().clamp(
          48.0,
          height,
        );
        final verticalActions = actionWidth > 96 || actionHeight > 48;
        final actionBlockWidth = verticalActions ? actionWidth : 196.0;
        final actionBlockHeight = verticalActions ? actionHeight * 2 : 48.0;
        final baseCameraBottom = width < 360 ? 64.0 : 8.0;
        final clearActionsBottom = 56 + actionBlockHeight + 8;
        final cameraBottom =
            hasActions &&
                verticalActions &&
                clearActionsBottom > baseCameraBottom
            ? clearActionsBottom
            : baseCameraBottom;
        final zoomBottom = cameraBottom + 152;
        final panelMinTop = inset.top + 66;
        final panelLeft = width - inset.right - 66 - panelWidth;
        final aboveHud = height - inset.bottom - zoomBottom - 112 - panelHeight;
        final panelMaxTop =
            panelLeft < inset.left + 152 && aboveHud >= panelMinTop
            ? aboveHud
            : (height - inset.bottom - panelHeight).clamp(panelMinTop, height);
        final panelTop = (panelMinTop + (panelIndex < 0 ? 0 : panelIndex * 54))
            .clamp(panelMinTop, panelMaxTop);
        final frameOperation = _diagnostics.activeMeasurement;
        final frameToken = _diagnostics.captureId;
        final frameCameraRevision = controller.cameraChanges.value;
        final frameEditRevision =
            controller.diagnosticState()['editRevision'] as int;
        final frame = BoardFrame.capture(
          controller,
          compactSide,
          geometryCache: _frameGeometry,
          camera: BoardCamera(
            viewport: Offset.zero & Size(width, height),
            calibrationSide: compactSide,
            worldFocus: Offset(origin.column + 3.5, origin.row + 3.5),
            viewportFocus: Offset(width / 2, height * .425),
            projection: projection,
            zoom: controller.zoom,
            occlusions: [
              Rect.fromLTWH(
                inset.left + 8,
                inset.top + 4,
                (width - inset.left - inset.right - 16).clamp(0, width),
                48,
              ),
              Rect.fromLTWH(
                width - inset.right - 62,
                inset.top + 64,
                54,
                railHeight,
              ),
              Rect.fromLTWH(
                inset.left + 8,
                height - inset.bottom - cameraBottom - 144,
                144,
                144,
              ),
              Rect.fromLTWH(
                inset.left + 8,
                height - inset.bottom - zoomBottom - 48,
                104,
                48,
              ),
              Rect.fromLTWH(
                inset.left + 8,
                height - inset.bottom - zoomBottom - 104,
                48,
                48,
              ),
              Rect.fromLTWH(
                width - inset.right - 200,
                height - inset.bottom - 56,
                192,
                48,
              ),
              if (hasActions)
                Rect.fromLTWH(
                  width - inset.right - 8 - actionBlockWidth,
                  height - inset.bottom - 56 - actionBlockHeight,
                  actionBlockWidth,
                  actionBlockHeight,
                ),
              if (_panel != null && _panel != 'road')
                Rect.fromLTWH(
                  width - inset.right - 66 - panelWidth,
                  panelTop,
                  panelWidth,
                  panelHeight,
                ),
            ],
          ),
        );
        _useCamera(frame);
        Widget actionButton(
          String label,
          VoidCallback? action, {
          bool primary = false,
        }) => SizedBox(
          width: verticalActions ? actionWidth : 96,
          height: actionHeight,
          child: primary
              ? FilledButton(
                  onPressed: action,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    textStyle: actionStyle,
                  ),
                  child: Text(label),
                )
              : OutlinedButton(
                  onPressed: action,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    textStyle: actionStyle,
                  ),
                  child: Text(label),
                ),
        );
        Widget actionPair(Widget first, Widget second) => verticalActions
            ? Column(mainAxisSize: MainAxisSize.min, children: [first, second])
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [first, const SizedBox(width: 4), second],
              );
        final stationNames = controller.stationNames;
        return Stack(
          children: [
            Positioned.fill(
              child: _TracedControl(
                controller: controller,
                action: 'board_select',
                hud: false,
                child: RepaintBoundary(
                  key: const ValueKey('water-world-repaint-boundary'),
                  child: BoardDiagnosticProbe(
                    key: _worldProbeKey,
                    session: _diagnostics,
                    kind: 'world_boundary',
                    operation: () => frameOperation,
                    captureToken: frameToken,
                    details: () => _worldPaintDetails(
                      frame,
                      frameCameraRevision,
                      'fullscreen',
                      captureToken: frameToken,
                    ),
                    child: WaterBoardView(
                      decorativeWaterEnabled: _decorativeWaterEnabled,
                      usePreparedTerrain: widget.usePreparedTerrain,
                      worldPreparer: _worldPreparer,
                      controller: controller,
                      onOpenCinema: () => _openStation('garden_cinema'),
                      onOpenStation: (station, media) =>
                          _openStation(station, mediaKey: media),
                      onTargetSelected: () => setState(() => _panel = 'road'),
                      preparedCatalog: _preparedCatalog,
                      pictures: _pictures,
                      theme: _artworkTheme,
                      requestedTheme: _requestedTheme,
                      themePalette: _artworkPalette,
                      onThemeReady: _themeReady,
                      onThemeError: _themeError,
                      onPaintStats: _diagnostics.activeMeasurement == null
                          ? null
                          : (painted, stats) => _reportPaintStats(
                              painted,
                              frameCameraRevision,
                              frameEditRevision,
                              stats,
                              operation: frameOperation,
                              captureToken: frameToken,
                            ),
                      onDrawn: !_diagnostics.needsDrawReport
                          ? null
                          : (painted, draws) => _reportDraws(
                              painted,
                              frameCameraRevision,
                              frameEditRevision,
                              draws,
                              captureToken: frameToken,
                              operation: frameOperation,
                            ),
                      loadCatalog: _loadCatalog,
                      invalidateCatalog: _invalidateCatalog,
                      onCatalogReady: _acceptCatalog,
                      fullscreen: true,
                      calibrationSide: compactSide,
                      frame: frame,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: inset.top + 4,
              left: inset.left + 8,
              right: inset.right + 8,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: (width - inset.left - inset.right - 16).clamp(
                      0,
                      width,
                    ),
                  ),
                  child: IntrinsicWidth(
                    child: Row(
                      children: [
                        _fullscreenIcon(
                          context,
                          Icons.arrow_back,
                          'Vissza',
                          _back,
                        ),
                        _fullscreenIcon(
                          context,
                          state.showStationCards
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          state.showStationCards
                              ? 'Képkártyák elrejtése'
                              : 'Képkártyák mutatása',
                          controller.toggleStationCards,
                        ),
                        _themeControl(),
                        const Spacer(),
                        _fullscreenIcon(
                          context,
                          Icons.restart_alt,
                          'Pálya visszaállítása',
                          _askReset,
                        ),
                        _fullscreenIcon(
                          context,
                          state.extended
                              ? Icons.terrain
                              : Icons.landscape_outlined,
                          state.extended
                              ? 'Extended, váltás Basic módra'
                              : 'Basic, váltás Extended módra',
                          controller.toggleTileEngine,
                        ),
                        _fullscreenIcon(
                          context,
                          state.perspective
                              ? Icons.view_in_ar
                              : Icons.grid_view,
                          state.perspective
                              ? '3D, váltás 2D-re'
                              : '2D, váltás 3D-re',
                          controller.togglePerspective,
                        ),
                        _fullscreenIcon(
                          context,
                          Icons.fullscreen_exit,
                          'Kompakt térkép',
                          _toggleFullscreen,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: inset.right + 8,
              top: inset.top + 64,
              width: 54,
              height: railHeight,
              child: SingleChildScrollView(child: stationControls),
            ),
            if (_panel != null && stationNames.containsKey(_panel))
              Positioned(
                right: inset.right + 66,
                top: panelTop,
                child: SizedBox(
                  width: panelWidth,
                  height: panelHeight,
                  child: Material(
                    shape: WaterVisual.panelShape(HajnalStyle.of(context)),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            child: Text(
                              stationNames[_panel]!,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          _sizeButtons(_panel!),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (controller.message != null)
              Positioned(
                left: inset.left + 72,
                right: inset.right + 72,
                top: height * .57,
                child: Semantics(
                  liveRegion: true,
                  child: Material(
                    elevation: 2,
                    shape: WaterVisual.miniMapShape,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        controller.message!,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: inset.left + 8,
              bottom: inset.bottom + zoomBottom + 56,
              child: _terminalButton(),
            ),
            Positioned(
              left: inset.left + 8,
              bottom: inset.bottom + zoomBottom,
              child: _ZoomControls(controller: controller),
            ),
            Positioned(
              left: inset.left + 8,
              bottom: inset.bottom + cameraBottom,
              child: _FullCamera(
                controller: controller,
                stations: state.stations.values.toList(),
                frame: frame,
              ),
            ),
            Positioned(
              right: inset.right + 8,
              bottom: inset.bottom + 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ListenableBuilder(
                    listenable: _worldPreparer,
                    builder: (context, _) {
                      if (controller.placedSelection != null) {
                        return actionPair(
                          actionButton('Bezárás', controller.closeSelection),
                          actionButton(
                            'Törlés',
                            _editingReady ? controller.deleteSelection : null,
                            primary: true,
                          ),
                        );
                      }
                      if (_panel == 'road') {
                        return actionPair(
                          _TracedControl(
                            controller: controller,
                            action: 'rotate',
                            child: actionButton(
                              'Forgatás',
                              _editingReady && controller.canRotate
                                  ? controller.rotate
                                  : null,
                            ),
                          ),
                          _TracedControl(
                            controller: controller,
                            action: 'place',
                            child: actionButton(
                              'Lerakás',
                              _editingReady && controller.canPlace
                                  ? controller.confirm
                                  : null,
                              primary: true,
                            ),
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),
                  stockControls,
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => WorldReadinessBuilder(
    changes: _worldPreparer,
    isReady: () => _editingReady,
    builder: _buildReadyPage,
  );

  Widget _buildReadyPage(BuildContext context) {
    final controller = widget.controller;
    final style = HajnalStyle.of(context);
    _diagnostics.environment = {
      'theme': _artworkTheme.label,
      'renderer': widget.usePreparedTerrain ? 'prepared' : 'legacy',
      'decorativeWaterEnabled': _decorativeWaterEnabled,
      'shell': _fullscreen ? 'fullscreen' : 'compact',
      if (controller.state != null)
        'projection': controller.state!.perspective ? '3D' : '2D',
      if (controller.state != null)
        'board': controller.state!.extended ? 'Extended' : 'Basic',
    };
    return PopScope<Object?>(
      canPop:
          !_fullscreen && _panel == null && controller.placedSelection == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: _fullscreen
            ? null
            : AppBar(
                leading: const BackButton(),
                title: const Text('Mérföldkövek'),
                centerTitle: true,
                actions: [
                  Tooltip(
                    message: 'Pálya visszaállítása',
                    child: TextButton.icon(
                      onPressed: _editingReady ? _askReset : null,
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                  ),
                ],
              ),
        body: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final state = controller.state;
            if (state == null) {
              if (controller.message == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(controller.message!),
                    TextButton(
                      onPressed: controller.refresh,
                      child: const Text('Újra'),
                    ),
                  ],
                ),
              );
            }
            if (!_surfaceReported) {
              _surfaceReported = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _diagnostics.event(
                    'navigation',
                    'surface_ready',
                    op: widget.openingOperation,
                    data: {'result': 'felület használható'},
                  );
                }
              });
            }
            if (controller.incompatible) _askAboutOldBoard();
            if (_fullscreen) {
              final stationControls = _fullscreenStationControls(
                context,
                state,
              );
              final stockControls = _fullscreenStockControls(context, state);
              return ListenableBuilder(
                listenable: controller.cameraChanges,
                builder: (context, _) => _fullscreenBoard(
                  context,
                  state,
                  stationControls,
                  stockControls,
                ),
              );
            }
            final selected = controller.selected;
            _updateHud();
            return Stack(
              key: _compactBodyKey,
              children: [
                Positioned.fill(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _scrollTrace,
                    child: SingleChildScrollView(
                      child: _scrollViewport(
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            72 + MediaQuery.viewPaddingOf(context).bottom,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final title = Text(
                                    'Víztábla  $waterBoardSize × $waterBoardSize',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  );
                                  final camera = OutlinedButton.icon(
                                    onPressed: controller.togglePerspective,
                                    icon: const Icon(Icons.layers_outlined),
                                    label: Text(
                                      'Nézet · ${state.perspective ? '3D' : '2D'}',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                    ),
                                  );
                                  final viewActions = Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton.outlined(
                                        tooltip: state.showStationCards
                                            ? 'Képkártyák elrejtése'
                                            : 'Képkártyák mutatása',
                                        onPressed:
                                            controller.toggleStationCards,
                                        icon: Icon(
                                          state.showStationCards
                                              ? Icons.visibility_outlined
                                              : Icons.visibility_off_outlined,
                                        ),
                                      ),
                                      IconButton.outlined(
                                        tooltip: 'Teljes képernyős térkép',
                                        onPressed: () {
                                          setState(() => _fullscreen = true);
                                        },
                                        icon: const Icon(Icons.fullscreen),
                                      ),
                                    ],
                                  );
                                  if (constraints.maxWidth < 300 ||
                                      MediaQuery.textScalerOf(
                                            context,
                                          ).scale(16) >
                                          20) {
                                    return Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [title, camera, viewActions],
                                    );
                                  }
                                  return Row(
                                    children: [
                                      Expanded(child: title),
                                      camera,
                                      viewActions,
                                    ],
                                  );
                                },
                              ),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('Lapkák'),
                                    const SizedBox(width: 8),
                                    SegmentedButton<bool>(
                                      segments: const [
                                        ButtonSegment(
                                          value: false,
                                          label: Text('Basic'),
                                        ),
                                        ButtonSegment(
                                          value: true,
                                          label: Text('Extended'),
                                        ),
                                      ],
                                      selected: {state.extended},
                                      showSelectedIcon: false,
                                      onSelectionChanged: controller.saving
                                          ? null
                                          : (selected) {
                                              if (selected.single !=
                                                  state.extended) {
                                                controller.toggleTileEngine();
                                              }
                                            },
                                    ),
                                    const SizedBox(width: 8),
                                    _themeControl(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 2),
                              ListenableBuilder(
                                listenable: controller.cameraChanges,
                                builder: (context, _) => LayoutBuilder(
                                  builder: (context, constraints) {
                                    final compactSide = constraints.maxWidth
                                        .clamp(
                                          1.0,
                                          MediaQuery.sizeOf(context).height -
                                              32,
                                        );
                                    final frameOperation =
                                        _diagnostics.activeMeasurement;
                                    final frameToken = _diagnostics.captureId;
                                    final frameCameraRevision =
                                        controller.cameraChanges.value;
                                    final frameEditRevision =
                                        controller
                                                .diagnosticState()['editRevision']
                                            as int;
                                    final projection = state.perspective
                                        ? BoardProjection.perspective()
                                        : BoardProjection.flat();
                                    final frame = BoardFrame.capture(
                                      controller,
                                      compactSide,
                                      geometryCache: _frameGeometry,
                                      camera: BoardCamera(
                                        viewport:
                                            Offset.zero &
                                            Size.square(compactSide),
                                        calibrationSide: compactSide,
                                        worldFocus: Offset(
                                          controller.origin.column + 3.5,
                                          controller.origin.row + 3.5,
                                        ),
                                        viewportFocus:
                                            projection.project(
                                              const Offset(.5, .5),
                                            ) *
                                            compactSide,
                                        projection: projection,
                                        zoom: controller.zoom,
                                        occlusions: _terminalOnBoard == null
                                            ? const []
                                            : [_terminalOnBoard!],
                                      ),
                                    );
                                    _useCamera(frame);
                                    return Column(
                                      children: [
                                        Center(
                                          child: SizedBox(
                                            key: _compactBoardKey,
                                            width: compactSide,
                                            child: _TracedControl(
                                              controller: controller,
                                              action: 'board_select',
                                              hud: false,
                                              child: RepaintBoundary(
                                                key: const ValueKey(
                                                  'water-world-repaint-boundary',
                                                ),
                                                child: BoardDiagnosticProbe(
                                                  key: _worldProbeKey,
                                                  session: _diagnostics,
                                                  kind: 'world_boundary',
                                                  operation: () =>
                                                      frameOperation,
                                                  captureToken: frameToken,
                                                  details: () =>
                                                      _worldPaintDetails(
                                                        frame,
                                                        frameCameraRevision,
                                                        'compact',
                                                        captureToken:
                                                            frameToken,
                                                      ),
                                                  child: WaterBoardView(
                                                    decorativeWaterEnabled:
                                                        _decorativeWaterEnabled,
                                                    usePreparedTerrain: widget
                                                        .usePreparedTerrain,
                                                    worldPreparer:
                                                        _worldPreparer,
                                                    controller: controller,
                                                    onOpenCinema: () =>
                                                        _openStation(
                                                          'garden_cinema',
                                                        ),
                                                    onOpenStation:
                                                        (station, media) =>
                                                            _openStation(
                                                              station,
                                                              mediaKey: media,
                                                            ),
                                                    onTargetSelected: () =>
                                                        setState(
                                                          () => _panel = 'road',
                                                        ),
                                                    preparedCatalog:
                                                        _preparedCatalog,
                                                    pictures: _pictures,
                                                    theme: _artworkTheme,
                                                    requestedTheme:
                                                        _requestedTheme,
                                                    themePalette:
                                                        _artworkPalette,
                                                    onThemeReady: _themeReady,
                                                    onThemeError: _themeError,
                                                    onPaintStats:
                                                        _diagnostics
                                                                .activeMeasurement ==
                                                            null
                                                        ? null
                                                        : (
                                                            painted,
                                                            stats,
                                                          ) => _reportPaintStats(
                                                            painted,
                                                            frameCameraRevision,
                                                            frameEditRevision,
                                                            stats,
                                                            operation:
                                                                frameOperation,
                                                            captureToken:
                                                                frameToken,
                                                          ),
                                                    onDrawn:
                                                        !_diagnostics
                                                            .needsDrawReport
                                                        ? null
                                                        : (
                                                            painted,
                                                            draws,
                                                          ) => _reportDraws(
                                                            painted,
                                                            frameCameraRevision,
                                                            frameEditRevision,
                                                            draws,
                                                            operation:
                                                                frameOperation,
                                                            captureToken:
                                                                frameToken,
                                                          ),
                                                    loadCatalog: _loadCatalog,
                                                    invalidateCatalog:
                                                        _invalidateCatalog,
                                                    onCatalogReady:
                                                        _acceptCatalog,
                                                    frame: frame,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Align(
                                          key: _compactZoomKey,
                                          alignment: Alignment.centerLeft,
                                          child: _ZoomControls(
                                            controller: controller,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        _CameraRow(
                                          controller: controller,
                                          stations: state.stations.values
                                              .toList(),
                                          frame: frame,
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                              if (controller.message != null) ...[
                                const SizedBox(height: 8),
                                Semantics(
                                  liveRegion: true,
                                  child: Text(controller.message!),
                                ),
                              ],
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 7,
                                    child: FittedBox(
                                      alignment: Alignment.centerLeft,
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        children: [
                                          Text(
                                            'Készlet',
                                            style: Theme.of(
                                              context,
                                            ).textTheme.headlineSmall,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '${state.counts.values.fold(0, (a, b) => a + b)} lapka',
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 3,
                                    child: _TracedControl(
                                      controller: controller,
                                      action: 'add_stock',
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 48),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                        ),
                                        onPressed:
                                            !_editingReady ||
                                                controller.saving ||
                                                controller.incompatible
                                            ? null
                                            : () => controller.add(),
                                        child: const FittedBox(
                                          child: Text('+1 lapka'),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  for (final type in TileType.values)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        child: _TracedControl(
                                          controller: controller,
                                          action: 'select_type',
                                          child: OutlinedButton(
                                            onPressed:
                                                !_editingReady ||
                                                    controller.saving ||
                                                    controller.incompatible
                                                ? null
                                                : () => controller.selectType(
                                                    type,
                                                  ),
                                            style: WaterVisual.tileButton(
                                              style,
                                              type == selected,
                                            ),
                                            child: Column(
                                              children: [
                                                SizedBox.square(
                                                  dimension: 42,
                                                  child: state.extended
                                                      ? FutureBuilder<
                                                          ForestCatalog
                                                        >(
                                                          future:
                                                              _loadCatalog(),
                                                          builder: (context, snapshot) {
                                                            final id =
                                                                type == selected
                                                                ? controller
                                                                          .previewChoice
                                                                          ?.variantId ??
                                                                      _forestExamples[type]!
                                                                : _forestExamples[type]!;
                                                            final art = snapshot
                                                                .data
                                                                ?.artworks[id];
                                                            return art == null
                                                                ? const SizedBox.shrink()
                                                                : RotatedBox(
                                                                    quarterTurns:
                                                                        type ==
                                                                            selected
                                                                        ? controller
                                                                              .turns
                                                                        : 0,
                                                                    child: Image.asset(
                                                                      _artworkTheme
                                                                          .asset(
                                                                            art.preview,
                                                                          ),
                                                                    ),
                                                                  );
                                                          },
                                                        )
                                                      : WaterTileView(
                                                          type: type,
                                                          theme: _artworkTheme,
                                                          turns:
                                                              type == selected
                                                              ? controller.turns
                                                              : 0,
                                                        ),
                                                ),
                                                const SizedBox(height: 8),
                                                FittedBox(
                                                  child: Text(
                                                    '${_names[type]} ×${state.counts[type] ?? 0}',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: _TracedControl(
                                      controller: controller,
                                      action: 'rotate',
                                      child: OutlinedButton.icon(
                                        onPressed:
                                            _editingReady &&
                                                controller.canRotate
                                            ? controller.rotate
                                            : null,
                                        icon: const Icon(Icons.rotate_left),
                                        label: const FittedBox(
                                          child: Text('Forgatás'),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 3,
                                    child: _TracedControl(
                                      controller: controller,
                                      action: 'place',
                                      child: FilledButton(
                                        onPressed:
                                            _editingReady && controller.canPlace
                                            ? controller.confirm
                                            : null,
                                        child: const FittedBox(
                                          child: Text('Lerakom a lapkát'),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              if (controller.placedSelection != null)
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: controller.closeSelection,
                                        child: const Text('Bezárás'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: _editingReady
                                            ? controller.deleteSelection
                                            : null,
                                        child: const Text('Törlés'),
                                      ),
                                    ),
                                  ],
                                ),
                              for (final MapEntry(key: key, value: name)
                                  in controller.stationNames.entries) ...[
                                OutlinedButton(
                                  onPressed:
                                      (_editingReady ||
                                              state.stations.containsKey(
                                                key,
                                              )) &&
                                          !controller.saving &&
                                          !controller.incompatible &&
                                          (key == 'lookout' ||
                                              state.lookout != null)
                                      ? () => _chooseStation(key)
                                      : null,
                                  child: Text(
                                    '$name ${state.stations.containsKey(key) ? 'mutatása' : 'lerakása'}',
                                  ),
                                ),
                                if (_panel == key) _sizeButtons(key),
                                const SizedBox(height: 8),
                              ],
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final station
                                      in controller.stationNames.keys)
                                    for (final media in controller.stationMedia(
                                      station,
                                    ))
                                      if (media.key != null &&
                                          state.earnedRewards.contains(
                                            media.key,
                                          ))
                                        OutlinedButton(
                                          onPressed: () => _openStation(
                                            station,
                                            fromBoard: false,
                                            mediaKey: media.key,
                                          ),
                                          child: Text(media.label),
                                        ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  top: _terminalTop ?? 8,
                  child: _terminalButton(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TracedControl extends StatelessWidget {
  const _TracedControl({
    required this.controller,
    required this.action,
    required this.child,
    this.hud = true,
  });
  final WaterController controller;
  final String action;
  final Widget child;
  final bool hud;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) {
      final trace = controller.diagnostics;
      if (trace?.tracesAction(action) == true) {
        trace!.pointerDown(
          action,
          event.pointer,
          event.timeStamp,
          controller.diagnosticState(),
        );
      }
    },
    onPointerUp: (event) =>
        controller.diagnostics?.pointerUp(event.pointer, event.timeStamp),
    onPointerCancel: (event) => controller.diagnostics?.pointerUp(
      event.pointer,
      event.timeStamp,
      cancelled: true,
    ),
    child: controller.diagnostics == null || !hud
        ? child
        : BoardDiagnosticProbe(
            session: controller.diagnostics!,
            kind: 'hud_boundary',
            operation: () => controller.diagnostics?.pendingPointerFor(action),
            details: () => {'action': action, 'pressedState': 'unknown'},
            child: child,
          ),
  );
}

class _ZoomControls extends StatelessWidget {
  const _ZoomControls({required this.controller});

  final WaterController controller;

  @override
  Widget build(BuildContext context) => Semantics(
    value: '${controller.zoom}×',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _TracedControl(
          controller: controller,
          action: 'zoom',
          child: IconButton.outlined(
            tooltip: 'Kicsinyítés',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: controller.canZoomOut ? controller.zoomOut : null,
            icon: const Icon(Icons.remove),
          ),
        ),
        const SizedBox(width: 8),
        _TracedControl(
          controller: controller,
          action: 'zoom',
          child: IconButton.outlined(
            tooltip: 'Nagyítás',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: controller.canZoomIn ? controller.zoomIn : null,
            icon: const Icon(Icons.add),
          ),
        ),
      ],
    ),
  );
}

class _FullCamera extends StatelessWidget {
  const _FullCamera({
    required this.controller,
    required this.stations,
    required this.frame,
  });
  final WaterController controller;
  final List<StationState> stations;
  final BoardFrame frame;

  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    Widget arrow(IconData value, String label, int dx, int dy) =>
        _TracedControl(
          controller: controller,
          action: 'pan',
          child: IconButton(
            tooltip: label,
            onPressed: controller.canMove(dx, dy)
                ? () => controller.move(dx, dy)
                : null,
            icon: Icon(value),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          ),
        );
    return Material(
      shape: WaterVisual.panelShape(style),
      child: SizedBox.square(
        dimension: 144,
        child: Stack(
          children: [
            Positioned(
              left: 48,
              top: 0,
              child: arrow(Icons.keyboard_arrow_up, 'Nézet felfelé', 0, -1),
            ),
            Positioned(
              left: 0,
              top: 48,
              child: arrow(Icons.keyboard_arrow_left, 'Nézet balra', -1, 0),
            ),
            Positioned(
              left: 96,
              top: 48,
              child: arrow(Icons.keyboard_arrow_right, 'Nézet jobbra', 1, 0),
            ),
            Positioned(
              left: 48,
              top: 96,
              child: arrow(Icons.keyboard_arrow_down, 'Nézet lefelé', 0, 1),
            ),
            Positioned(
              left: 50,
              top: 50,
              width: 44,
              height: 44,
              child: CustomPaint(
                painter: _MapPainter(
                  controller.origin,
                  stations,
                  style.color('accent'),
                  style.color('surface'),
                  frame: frame,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraRow extends StatelessWidget {
  const _CameraRow({
    required this.controller,
    required this.stations,
    required this.frame,
  });
  final WaterController controller;
  final List<StationState> stations;
  final BoardFrame frame;
  @override
  Widget build(BuildContext context) {
    final style = HajnalStyle.of(context);
    final origin = controller.origin;
    Widget arrow(IconData icon, String label, int dx, int dy, bool enabled) =>
        _TracedControl(
          controller: controller,
          action: 'pan',
          child: IconButton.outlined(
            style: WaterVisual.cameraButton(style),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            tooltip: label,
            onPressed: enabled ? () => controller.move(dx, dy) : null,
            icon: Icon(icon),
          ),
        );
    final map = SizedBox(
      width: 44,
      height: 44,
      child: CustomPaint(
        painter: _MapPainter(
          origin,
          stations,
          style.color('accent'),
          style.color('surface'),
          frame: frame,
        ),
      ),
    );
    final visible = frame.visibleWorldPath.getBounds();
    final label = Text(
      visible.isEmpty
          ? 'Nincs látható mező'
          : '${visible.left.floor().clamp(0, waterBoardSize - 1) + 1}–${visible.right.ceil().clamp(1, waterBoardSize)}. oszlop\n'
                '${visible.top.floor().clamp(0, waterBoardSize - 1) + 1}–${visible.bottom.ceil().clamp(1, waterBoardSize)}. sor',
    );
    final arrows = [
      arrow(Icons.arrow_back, 'Nézet balra', -1, 0, controller.canMove(-1, 0)),
      arrow(
        Icons.arrow_upward,
        'Nézet felfelé',
        0,
        -1,
        controller.canMove(0, -1),
      ),
      arrow(
        Icons.arrow_downward,
        'Nézet lefelé',
        0,
        1,
        controller.canMove(0, 1),
      ),
      arrow(
        Icons.arrow_forward,
        'Nézet jobbra',
        1,
        0,
        controller.canMove(1, 0),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 270) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  map,
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: label,
                    ),
                  ),
                ],
              ),
              Wrap(children: arrows),
            ],
          );
        }
        return Row(
          children: [
            map,
            const SizedBox(width: 8),
            Expanded(
              child: FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: label,
              ),
            ),
            ...arrows,
          ],
        );
      },
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter(
    this.origin,
    this.stations,
    this.accent,
    this.background, {
    required this.frame,
  });
  final Cell origin;
  final List<StationState> stations;
  final Color accent, background;
  final BoardFrame frame;
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / waterBoardSize;
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    canvas.drawPath(
      frame.visibleWorldPath.transform(
        (Matrix4.identity()..scaleByDouble(unit, unit, 1, 1)).storage,
      ),
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final station in stations) {
      canvas.drawRect(
        Rect.fromLTWH(
          station.anchor.column * unit,
          station.anchor.row * unit,
          station.size * unit,
          station.size * unit,
        ),
        Paint()..color = accent,
      );
    }
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.origin != origin ||
      old.frame != frame ||
      old.stations != stations ||
      old.accent != accent ||
      old.background != background;
}

class _RewardRoute extends MaterialPageRoute<void> {
  _RewardRoute({required super.builder});

  @override
  Duration get transitionDuration => const Duration(milliseconds: 150);

  @override
  Duration get reverseTransitionDuration => Duration.zero;
}
