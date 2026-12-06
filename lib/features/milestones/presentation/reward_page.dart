import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/water_visual.dart';

class RewardPage extends StatefulWidget {
  const RewardPage({
    super.key,
    required this.asset,
    this.title,
    this.isSvg = false,
    this.onPresented,
    this.onCloseStarted,
  });

  final String asset;
  final String? title;
  final bool isSvg;
  final VoidCallback? onPresented;
  final VoidCallback? onCloseStarted;

  @override
  State<RewardPage> createState() => RewardPageState();
}

class RewardPageState extends State<RewardPage> {
  bool _presented = false;
  bool _readyImage = false;
  bool _scheduled = false;
  bool _closeStarted = false;
  ModalRoute<dynamic>? _route;
  Animation<double>? _animation;
  AssetBundle? _bundle;
  ImageConfiguration? _configuration;
  Future<Size?>? _sourceSize;
  int _generation = 0;
  static final _recentImages =
      <(ImageProvider<Object>, ImageConfiguration), Object?>{};

  /// Reports only a known cached/pending variant, never guesses a cache miss.
  static String cacheStatus(String asset) {
    for (final entry in _recentImages.entries.toList().reversed) {
      final wrapped = entry.key.$1;
      final provider = wrapped is ResizeImage ? wrapped.imageProvider : wrapped;
      if (provider is! AssetImage || provider.assetName != asset) continue;
      final key = entry.value;
      if (key == null) continue;
      final status = PaintingBinding.instance.imageCache.statusForKey(key);
      if (status.pending) return 'pending_variant';
      if (status.keepAlive || status.live) return 'cached_variant';
    }
    return 'unknown';
  }

  void _loadSourceSize() {
    final bundle = _bundle!;
    final asset = widget.asset;
    final configuration = _configuration!;
    _generation++;
    _readyImage = false;
    _sourceSize = () async {
      try {
        final key = await AssetImage(
          asset,
          bundle: bundle,
        ).obtainKey(configuration);
        final data = await key.bundle.load(key.name);
        final bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
        try {
          final descriptor = await ui.ImageDescriptor.encoded(buffer);
          try {
            return Size(
              descriptor.width.toDouble(),
              descriptor.height.toDouble(),
            );
          } finally {
            descriptor.dispose();
          }
        } finally {
          buffer.dispose();
        }
      } catch (_) {
        return null;
      }
    }();
  }

  void _remember(ImageProvider<Object> provider, ImageConfiguration config) {
    final identity = (provider, config);
    if (_recentImages.containsKey(identity)) {
      final key = _recentImages.remove(identity);
      _recentImages[identity] = key;
    } else {
      _recentImages[identity] = null;
      provider.obtainKey(config).then((key) {
        if (_recentImages.containsKey(identity)) {
          _recentImages[identity] = key;
        } else {
          PaintingBinding.instance.imageCache.evict(key);
        }
      }, onError: (Object _, StackTrace _) {});
    }
    while (_recentImages.length > 3) {
      final oldest = _recentImages.keys.first;
      final key = _recentImages.remove(oldest);
      if (key != null) PaintingBinding.instance.imageCache.evict(key);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bundle = DefaultAssetBundle.of(context);
    final configuration = createLocalImageConfiguration(context);
    if (_bundle != bundle || _configuration != configuration) {
      _bundle = bundle;
      _configuration = configuration;
      if (!widget.isSvg) _loadSourceSize();
    }
    final route = ModalRoute.of(context);
    final animation = route?.animation;
    if (_animation != animation) {
      _animation?.removeListener(_schedulePresented);
      _animation?.removeStatusListener(_routeStatus);
      _animation = animation;
      _animation?.addListener(_schedulePresented);
      _animation?.addStatusListener(_routeStatus);
    }
    _route = route;
    _schedulePresented();
  }

  void _routeStatus(AnimationStatus status) {
    if (status == AnimationStatus.reverse) _notifyClose();
  }

  void _notifyClose() {
    if (_closeStarted) return;
    _closeStarted = true;
    widget.onCloseStarted?.call();
  }

  bool get _canPresent =>
      _readyImage &&
      !_presented &&
      widget.onPresented != null &&
      TickerMode.valuesOf(context).enabled &&
      (_route?.isCurrent ?? true) &&
      (_animation == null ||
          (_animation!.value > 0 &&
              _animation!.status != AnimationStatus.reverse));

  void _schedulePresented() {
    if (_scheduled || !_canPresent) return;
    final asset = widget.asset;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      if (asset != widget.asset || !_canPresent) {
        _schedulePresented();
        return;
      }
      _presented = true;
      widget.onPresented?.call();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didUpdateWidget(covariant RewardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset || oldWidget.isSvg != widget.isSvg) {
      _readyImage = false;
      _presented = false;
      _generation++;
      if (!widget.isSvg) _loadSourceSize();
    }
  }

  Widget _error() {
    _readyImage = false;
    return Semantics(
      label: 'A kép nem tölthető be',
      child: const Center(child: Icon(Icons.broken_image_outlined)),
    );
  }

  Widget _ready(Widget child) {
    _readyImage = true;
    _schedulePresented();
    return child;
  }

  @override
  void dispose() {
    _animation?.removeListener(_schedulePresented);
    _animation?.removeStatusListener(_routeStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _notifyClose();
    },
    child: AnnotatedRegion(
      value: WaterVisual.rewardOverlay,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.isSvg)
              Builder(
                builder: (context) {
                  final generation = _generation;
                  return SvgPicture.asset(
                    widget.asset,
                    fit: BoxFit.cover,
                    semanticsLabel: widget.title,
                    errorBuilder: (_, _, _) => generation == _generation
                        ? _error()
                        : const SizedBox.shrink(),
                    imageBuilder: (_, child) =>
                        generation == _generation ? _ready(child) : child,
                  );
                },
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final generation = _generation;
                  return FutureBuilder<Size?>(
                    future: _sourceSize,
                    builder: (context, snapshot) {
                      if (snapshot.hasError ||
                          (snapshot.connectionState == ConnectionState.done &&
                              !snapshot.hasData)) {
                        return _error();
                      }
                      final source = snapshot.data;
                      if (source == null) return const SizedBox.expand();
                      final dpr = MediaQuery.devicePixelRatioOf(context);
                      final width = constraints.maxWidth * dpr;
                      final height = constraints.maxHeight * dpr;
                      final widthScale = width / source.width;
                      final heightScale = height / source.height;
                      final scale = math.min(
                        1.0,
                        math.max(widthScale, heightScale),
                      );
                      final targetWidth = (source.width * scale).ceil().clamp(
                        1,
                        source.width.toInt(),
                      );
                      final targetHeight = (source.height * scale).ceil().clamp(
                        1,
                        source.height.toInt(),
                      );
                      final base = AssetImage(widget.asset, bundle: _bundle);
                      final ImageProvider<Object> provider = scale >= 1
                          ? base
                          : ResizeImage(
                              base,
                              width: widthScale >= heightScale
                                  ? targetWidth
                                  : null,
                              height: heightScale > widthScale
                                  ? targetHeight
                                  : null,
                            );
                      _remember(
                        provider,
                        createLocalImageConfiguration(context),
                      );
                      return Image(
                        key: ValueKey((
                          widget.asset,
                          targetWidth,
                          targetHeight,
                        )),
                        image: provider,
                        fit: BoxFit.cover,
                        semanticLabel: widget.title,
                        errorBuilder: (_, _, _) => generation == _generation
                            ? _error()
                            : const SizedBox.shrink(),
                        frameBuilder: (context, child, frame, _) =>
                            frame != null && generation == _generation
                            ? _ready(child)
                            : child,
                      );
                    },
                  );
                },
              ),
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Material(
                    color: WaterVisual.rewardBackdrop,
                    shape: const CircleBorder(),
                    child: IconButton(
                      onPressed: () {
                        _notifyClose();
                        Navigator.pop(context);
                      },
                      tooltip: 'Vissza',
                      color: WaterVisual.rewardIcon,
                      icon: const Icon(Icons.arrow_back),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
