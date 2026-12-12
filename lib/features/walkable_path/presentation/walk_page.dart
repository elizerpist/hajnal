import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/scheduler.dart';
import '../../../core/theme/hajnal_theme.dart';
import '../../../core/theme/water_visual.dart';
import '../application/walk_controller.dart';
import '../application/walk_tap_sequence.dart';
import 'walk_diagnostics_dialog.dart';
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
  late final Ticker _walkTicker = createTicker(_tick);
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  Animation<Matrix4>? _zoomMatrix;
  Duration _offset = Duration.zero;
  Size _viewport = Size.zero;
  WalkPainting? _geometry;
  bool _active = true;
  double _minScale = .2;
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
    if (controller.moving && _active && !_walkTicker.isActive) {
      _offset = controller.movementElapsed;
      _walkTicker.start();
    }
    if (!controller.moving) _walkTicker.stop();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) controller.confirmFrame();
    });
  }

  void _tick(Duration elapsed) {
    controller.advance(
      _offset + elapsed,
      reducedMotion: MediaQuery.disableAnimationsOf(context),
    );
    if (!controller.moving) _walkTicker.stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (!_active) {
      _walkTicker.stop();
      _zoom.stop();
    } else if (controller.moving && !_walkTicker.isActive) {
      _offset = controller.movementElapsed;
      _walkTicker.start();
    }
  }

  void _cameraChanged() {
    if (!mounted || _viewport == Size.zero) return;
    final bounded = _bounded(camera.value);
    if (!identical(bounded, camera.value)) {
      camera.value = bounded;
      return;
    }
  }

  void _layout(Size viewport) {
    final scene = controller.scene;
    if (scene == null) return;
    final first = _geometry == null;
    if (first) {
      _geometry = WalkPainting(scene);
      controller.staticCreations++;
    }
    if (_viewport == viewport && !first) return;
    _viewport = viewport;
    _minScale = math.min(
      viewport.width / scene.width,
      viewport.height / scene.height,
    );
    if (first) {
      final scale = math.max(_minScale, math.min(1.3, viewport.width / 280));
      camera.value = Matrix4.identity()
        ..translateByDouble(
          viewport.width / 2 - scene.start.x * scale,
          viewport.height * .58 - scene.start.y * scale,
          0,
          1,
        )
        ..scaleByDouble(scale, scale, 1, 1);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _cameraChanged();
        controller.confirmFrame();
      }
    });
  }

  Matrix4 _bounded(Matrix4 matrix) {
    final scene = controller.scene;
    if (scene == null || _viewport == Size.zero) return matrix;
    final scale = matrix.getMaxScaleOnAxis();
    final x = matrix.storage[12].clamp(
      _viewport.width / 2 - scene.width * scale,
      _viewport.width / 2,
    );
    final y = matrix.storage[13].clamp(
      _viewport.height / 2 - scene.height * scale,
      _viewport.height / 2,
    );
    if (x == matrix.storage[12] && y == matrix.storage[13]) return matrix;
    return matrix.clone()..setTranslationRaw(x, y, 0);
  }

  void _zoomBy(double factor) {
    if (controller.scene == null) return;
    final center = _viewport.center(Offset.zero);
    final world = camera.toScene(center);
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
        ..scaleByDouble(scale, scale, 1, 1),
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

  @override
  Widget build(BuildContext context) {
    controller.pageBuilds++;
    final style = HajnalStyle.of(context);
    return Scaffold(
      backgroundColor: WaterVisual.walkableWater,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          _layout(size);
          final scene = controller.scene;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (scene != null) ...[
                Listener(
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
                    )) {
                      final point = camera.toScene(e.localPosition);
                      controller.tap(
                        point.dx,
                        point.dy,
                        camera.value.getMaxScaleOnAxis(),
                      );
                    }
                  },
                  child: InteractiveViewer(
                    transformationController: camera,
                    constrained: false,
                    alignment: Alignment.topLeft,
                    minScale: _minScale,
                    maxScale: 4,
                    boundaryMargin: EdgeInsets.all(
                      math.max(size.width, size.height) / _minScale / 2,
                    ),
                    child: SizedBox(width: scene.width, height: scene.height),
                  ),
                ),
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      willChange: true,
                      painter: WalkMapPainter(controller, camera),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      willChange: true,
                      painter: WalkRoadPainter(controller, camera, _geometry!),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      willChange: true,
                      painter: WalkActorPainter(controller, camera),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      willChange: true,
                      painter: WalkMapPainter(
                        controller,
                        camera,
                        foreground: true,
                      ),
                    ),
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
                    child: Material(
                      color: style.color('surface'),
                      shape: WaterVisual.panelShape(style),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                BackButton(),
                                Expanded(
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      'Ösvény · ${controller.balance} lépés',
                                      key: const Key('walk-balance'),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Ösvény diagnosztika',
                                  onPressed: () => showWalkDiagnostics(
                                    context,
                                    controller.diagnostics,
                                  ),
                                  icon: const Icon(Icons.speed),
                                ),
                              ],
                            ),
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                FilledButton(
                                  onPressed: controller.usable
                                      ? controller.addStep
                                      : null,
                                  child: const Text('+1 lépés'),
                                ),
                                IconButton(
                                  tooltip: 'Kicsinyítés',
                                  style: WaterVisual.cameraButton(style),
                                  onPressed: () => _zoomBy(1 / 1.3),
                                  icon: const Icon(Icons.remove),
                                ),
                                IconButton(
                                  tooltip: 'Nagyítás',
                                  style: WaterVisual.cameraButton(style),
                                  onPressed: () => _zoomBy(1.3),
                                  icon: const Icon(Icons.add),
                                ),
                              ],
                            ),
                            if (controller.lastPrice > 0)
                              Text(
                                '${controller.moving ? 'Séta' : 'Utolsó út'}: ${controller.lastPrice} lépés',
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
