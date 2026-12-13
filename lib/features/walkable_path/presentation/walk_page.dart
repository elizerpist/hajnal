import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/scheduler.dart';
import '../../../core/theme/water_visual.dart';
import '../application/walk_camera_view.dart';
import '../application/walk_controller.dart';
import '../application/walk_tap_sequence.dart';
import 'walk_hud.dart';
import 'walk_painters.dart';

class WalkPage extends StatefulWidget {
  const WalkPage({super.key, required this.controller});
  final WalkController controller;
  @override
  State<WalkPage> createState() => _WalkPageState();
}

class _WalkPageState extends State<WalkPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final camera = TransformationController();
  final taps = WalkTapSequence();
  final menu = MenuController();
  final _hudKey = GlobalKey();
  late final Ticker _walkTicker = createTicker(_tick);
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  Animation<Matrix4>? _zoomMatrix;
  Duration _offset = Duration.zero;
  Size _viewport = Size.zero;
  double _dpr = 0, _minScale = .2, _hudHeight = 152;
  String? _sceneId;
  bool _active = true, _menuOpen = false, _applying = false;
  int _gestureEpoch = 0;
  WalkController get controller => widget.controller;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller.addListener(_changed);
    camera.addListener(_cameraChanged);
    _zoom.addListener(() {
      if (_zoomMatrix != null) camera.value = _zoomMatrix!.value;
    });
    controller.open();
  }

  void _changed() {
    if (!mounted) return;
    if (controller.canAdvance && _active && !_walkTicker.isActive) {
      _offset = controller.movementElapsed;
      _walkTicker.start();
    }
    if (!controller.canAdvance) _walkTicker.stop();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _active) controller.confirmFrame();
    });
  }

  void _tick(Duration elapsed) {
    controller.advance(
      _offset + elapsed,
      reducedMotion: MediaQuery.disableAnimationsOf(context),
    );
    if (!controller.canAdvance) _walkTicker.stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    controller.setBackground(!_active);
    if (!_active) {
      _walkTicker.stop();
      _zoom.stop();
      taps.invalidate();
    } else {
      _changed();
    }
  }

  @override
  void didChangeMetrics() {
    if (!mounted || controller.scene == null) return;
    final view = View.of(context);
    final size = view.physicalSize / view.devicePixelRatio;
    if (size.isEmpty) return;
    // Invalidate a prepared target before transient frame callbacks can commit.
    controller.updateViewport(
      _view(camera.value, viewport: size, dpr: view.devicePixelRatio),
    );
  }

  @override
  void didHaveMemoryPressure() => controller.memoryPressure();
  WalkCameraView _view(Matrix4 matrix, {Size? viewport, double? dpr}) =>
      WalkCameraView(
        scale: matrix.getMaxScaleOnAxis(),
        x: matrix.storage[12],
        y: matrix.storage[13],
        width: (viewport ?? _viewport).width,
        height: (viewport ?? _viewport).height,
        dpr: dpr ?? _dpr,
        top: _hudHeight + MediaQuery.paddingOf(context).top + 8,
      );
  Matrix4 _matrix(WalkCameraView view) => Matrix4.identity()
    ..translateByDouble(view.x, view.y, 0, 1)
    ..scaleByDouble(view.scale, view.scale, view.scale, 1);
  Matrix4 _bounded(Matrix4 matrix) {
    final scene = controller.scene;
    if (scene == null || _viewport == Size.zero) return matrix;
    final view = _view(matrix).bounded(scene.width, scene.height);
    if (view.x == matrix.storage[12] &&
        view.y == matrix.storage[13] &&
        view.scale == matrix.getMaxScaleOnAxis()) {
      return matrix;
    }
    return _matrix(view);
  }

  void _cameraChanged() {
    if (!mounted || _applying || _viewport == Size.zero) return;
    final bounded = _bounded(camera.value);
    if (!identical(bounded, camera.value)) {
      camera.value = bounded;
      return;
    }
    controller.updateViewport(
      _view(camera.value),
      pan: taps.pointerCount == 1,
      pinch: taps.pointerCount > 1,
    );
  }

  void _layout(Size viewport) {
    final scene = controller.scene;
    if (scene == null) return;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final first = _sceneId == null, newScene = _sceneId != scene.id;
    if (!newScene && _viewport == viewport && _dpr == dpr) return;
    _viewport = viewport;
    _dpr = dpr;
    _sceneId = scene.id;
    _minScale = _view(camera.value).minimum(scene.width, scene.height);
    _applying = true;
    if (first) {
      final scale = math.max(_minScale, math.min(1.3, viewport.width / 280));
      camera.value = _matrix(
        WalkCameraView(
          scale: scale,
          x: 0,
          y: 0,
          width: viewport.width,
          height: viewport.height,
          dpr: dpr,
          top: _hudHeight + MediaQuery.paddingOf(context).top + 8,
        ).focus(scene.start, scene.width, scene.height),
      );
    } else if (newScene && controller.currentView != null) {
      camera.value = _matrix(controller.currentView!);
    } else {
      camera.value = _bounded(camera.value);
    }
    _applying = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _cameraChanged();
        controller.confirmFrame();
      }
    });
  }

  void _choose(String id) {
    taps.invalidate();
    _zoom.stop();
    setState(
      () => _gestureEpoch++,
    ); // Recreate only the framework gesture owner to cancel inertia.
    controller.switchMap(id);
  }

  void _zoomBy(double factor) {
    if (controller.scene == null || controller.switching) return;
    final center = _viewport.center(Offset.zero),
        world = camera.toScene(_viewport.center(Offset.zero));
    final scale = (camera.value.getMaxScaleOnAxis() * factor).clamp(
      _minScale,
      4.0,
    );
    final target = _bounded(
      Matrix4.identity()
        ..translateByDouble(
          center.dx - world.dx * scale,
          center.dy - world.dy * scale,
          0,
          1,
        )
        ..scaleByDouble(scale, scale, scale, 1),
    );
    _zoomMatrix = Matrix4Tween(
      begin: camera.value.clone(),
      end: target,
    ).animate(CurvedAnimation(parent: _zoom, curve: Curves.easeOut));
    _zoom.forward(from: 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_changed);
    camera.removeListener(_cameraChanged);
    _walkTicker.dispose();
    _zoom.dispose();
    camera.dispose();
    super.dispose();
  }

  Widget _plane(CustomPainter painter) => IgnorePointer(
    child: RepaintBoundary(child: CustomPaint(painter: painter)),
  );
  @override
  Widget build(BuildContext context) {
    controller.pageBuilds++;
    return PopScope(
      canPop: !_menuOpen,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) controller.beginClose();
        if (!didPop && menu.isOpen) menu.close();
      },
      child: Scaffold(
        backgroundColor: WaterVisual.walkableWater,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            _layout(size);
            final scene = controller.scene;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              final height = _hudKey.currentContext?.size?.height;
              if (height != null && height != _hudHeight) {
                _hudHeight = height;
                _cameraChanged();
              }
            });
            return Stack(
              fit: StackFit.expand,
              children: [
                if (scene != null) ...[
                  IgnorePointer(
                    ignoring: controller.switching,
                    child: Listener(
                      key: const Key('walk-map'),
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) {
                        _zoom.stop();
                        taps.down(
                          e.pointer,
                          e.localPosition.dx,
                          e.localPosition.dy,
                          MediaQuery.gestureSettingsOf(context).touchSlop ??
                              kTouchSlop,
                        );
                      },
                      onPointerMove: (e) =>
                          taps.move(e.localPosition.dx, e.localPosition.dy),
                      onPointerCancel: (e) => taps.cancel(e.pointer),
                      onPointerUp: (e) {
                        if (taps.up(
                              e.pointer,
                              e.localPosition.dx,
                              e.localPosition.dy,
                            ) &&
                            !_menuOpen &&
                            !controller.switching) {
                          final point = camera.toScene(e.localPosition);
                          controller.tap(
                            point.dx,
                            point.dy,
                            camera.value.getMaxScaleOnAxis(),
                          );
                        }
                      },
                      child: InteractiveViewer(
                        key: ValueKey(_gestureEpoch),
                        transformationController: camera,
                        constrained: false,
                        alignment: Alignment.topLeft,
                        minScale: _minScale,
                        maxScale: 4,
                        boundaryMargin: EdgeInsets.all(
                          math.max(size.width, size.height) / _minScale / 2,
                        ),
                        child: SizedBox(
                          width: scene.width,
                          height: scene.height,
                        ),
                      ),
                    ),
                  ),
                  _plane(WalkMapPainter(controller, camera, pixelRatio: _dpr)),
                  _plane(WalkBaseRoadPainter(controller, camera)),
                  _plane(
                    WalkMapPainter(
                      controller,
                      camera,
                      position: 'decoration',
                      pixelRatio: _dpr,
                    ),
                  ),
                  _plane(WalkRoadPainter(controller, camera, scene.painting)),
                  _plane(WalkActorPainter(controller, camera)),
                  _plane(
                    WalkMapPainter(
                      controller,
                      camera,
                      position: 'foreground',
                      pixelRatio: _dpr,
                    ),
                  ),
                ],
                if (!controller.usable && controller.error == null)
                  const IgnorePointer(
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (controller.error != null)
                  Center(
                    child: Material(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Az Ösvény nem tölthető be.\n${controller.error}',
                        ),
                      ),
                    ),
                  ),
                SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: WalkHud(
                        key: _hudKey,
                        controller: controller,
                        menu: menu,
                        onMenuVisibility: (open) {
                          taps.invalidate();
                          if (mounted) setState(() => _menuOpen = open);
                        },
                        onChoose: _choose,
                        onZoom: _zoomBy,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
