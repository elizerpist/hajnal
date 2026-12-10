import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/water_visual.dart';
import 'reward_image_sizes.dart';

class RewardPage extends StatefulWidget {
  const RewardPage({
    super.key,
    required this.asset,
    this.title,
    this.isSvg = false,
    this.onPresented,
    this.onCloseStarted,
    this.onVariantResolved,
    this.onLoadError,
    this.wrapCloseButton,
    this.wrapImage,
    this.onTrace,
  });

  final String asset;
  final String? title;
  final bool isSvg;
  final VoidCallback? onPresented;
  final VoidCallback? onCloseStarted;
  final ValueChanged<Map<String, Object?>>? onVariantResolved;
  final VoidCallback? onLoadError;
  final Widget Function(Widget)? wrapCloseButton;
  final Widget Function(Widget)? wrapImage;
  final void Function(String, Map<String, Object?>)? onTrace;

  @override
  State<RewardPage> createState() => RewardPageState();
}

class RewardPageState extends State<RewardPage> {
  bool _built = false;
  bool _presented = false;
  bool _readyImage = false;
  bool _scheduled = false;
  bool _closeStarted = false;
  ModalRoute<dynamic>? _route;
  Animation<double>? _animation;
  AssetBundle? _bundle;
  ImageConfiguration? _configuration;
  Future<AssetBundleImageKey>? _assetKey;
  Object? _reportedVariant;
  int _generation = 0;
  int? _errorReportedGeneration;
  static final _recentImages =
      <(ImageProvider<Object>, ImageConfiguration), Object?>{};

  /// Reports only a known cached/pending variant, never guesses a cache miss.
  static String cacheStatus(String asset, {ImageConfiguration? configuration}) {
    if (configuration == null) return 'unknown';
    for (final entry in _recentImages.entries.toList().reversed) {
      if (entry.key.$2 != configuration) continue;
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

  void _resolveAsset() {
    _generation++;
    _readyImage = false;
    _reportedVariant = null;
    widget.onTrace?.call('asset_resolution_start', {'asset': widget.asset});
    _assetKey = AssetImage(
      widget.asset,
      bundle: _bundle!,
    ).obtainKey(_configuration!);
  }

  void _reportVariant(AssetBundleImageKey key, ImageProvider<Object> provider) {
    if (widget.onVariantResolved == null ||
        _reportedVariant == (key, provider)) {
      return;
    }
    _reportedVariant = (key, provider);
    widget.onTrace?.call('provider_load_start', {
      'variant': key.name,
      'decodeWidth': provider is ResizeImage ? provider.width : null,
      'decodeHeight': provider is ResizeImage ? provider.height : null,
      'cache': 'unknown_until_key_observed',
    });
    final generation = _generation;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || generation != _generation || _closeStarted) return;
      Object cacheKey;
      try {
        cacheKey = await provider.obtainKey(_configuration!);
      } catch (_) {
        return;
      }
      if (!mounted || generation != _generation || _closeStarted) return;
      final status = PaintingBinding.instance.imageCache.statusForKey(cacheKey);
      widget.onVariantResolved?.call({
        'variant': key.name,
        'assetScale': key.scale,
        'bundle': key.bundle.toString(),
        'devicePixelRatio': _configuration!.devicePixelRatio,
        'decodeWidth': provider is ResizeImage ? provider.width : null,
        'decodeHeight': provider is ResizeImage ? provider.height : null,
        'cache': status.pending
            ? 'pending_variant'
            : status.keepAlive || status.live
            ? 'cached_variant'
            : 'unknown',
      });
    });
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
      if (!widget.isSvg) _resolveAsset();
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
    if (status == AnimationStatus.completed) {
      widget.onTrace?.call('open_animation_end', const {});
    }
  }

  void _notifyClose() {
    if (_closeStarted) return;
    _closeStarted = true;
    widget.onCloseStarted?.call();
  }

  bool get _canPresent =>
      _readyImage &&
      !_closeStarted &&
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
    final generation = _generation;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      if (asset != widget.asset || generation != _generation || !_canPresent) {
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
      if (!widget.isSvg) _resolveAsset();
    }
  }

  Widget _error() {
    _readyImage = false;
    if (_errorReportedGeneration != _generation) {
      final generation = _generation;
      _errorReportedGeneration = generation;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _generation && !_closeStarted) {
          widget.onLoadError?.call();
        }
      });
    }
    return Semantics(
      label: 'A kép nem tölthető be',
      child: const Center(child: Icon(Icons.broken_image_outlined)),
    );
  }

  Widget _ready(Widget child) {
    if (!_readyImage) {
      widget.onTrace?.call(widget.isSvg ? 'svg_ready' : 'first_image_frame', {
        'asset': widget.asset,
        'meaning': 'provider frame ready; not decode duration',
      });
    }
    _readyImage = true;
    _schedulePresented();
    return widget.wrapImage?.call(child) ?? child;
  }

  @override
  void dispose() {
    _animation?.removeListener(_schedulePresented);
    _animation?.removeStatusListener(_routeStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_built) {
      _built = true;
      widget.onTrace?.call('route_builder', const {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onTrace?.call('first_route_frame', const {});
      });
    }
    return PopScope<Object?>(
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
                    return FutureBuilder<AssetBundleImageKey>(
                      future: _assetKey,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const SizedBox.expand();
                        }
                        if (snapshot.hasError) return _error();
                        final key = snapshot.data;
                        if (key == null) return const SizedBox.expand();
                        // Packaged dimensions describe rootBundle, not replacement bundles.
                        final source = identical(key.bundle, rootBundle)
                            ? rewardImageSizes[key.name]
                            : null;
                        final dpr = MediaQuery.devicePixelRatioOf(context);
                        final width = constraints.maxWidth * dpr;
                        final height = constraints.maxHeight * dpr;
                        final widthScale = source == null
                            ? 1.0
                            : width / source.width;
                        final heightScale = source == null
                            ? 1.0
                            : height / source.height;
                        final scale = math.min(
                          1.0,
                          math.max(widthScale, heightScale),
                        );
                        final targetWidth = source == null
                            ? null
                            : (source.width * scale).ceil().clamp(
                                1,
                                source.width.toInt(),
                              );
                        final targetHeight = source == null
                            ? null
                            : (source.height * scale).ceil().clamp(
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
                        _remember(provider, _configuration!);
                        _reportVariant(key, provider);
                        return Image(
                          key: ValueKey((key, targetWidth, targetHeight)),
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
                      child: Builder(
                        builder: (context) {
                          final button = IconButton(
                            onPressed: () {
                              _notifyClose();
                              Navigator.pop(context);
                            },
                            tooltip: 'Vissza',
                            color: WaterVisual.rewardIcon,
                            icon: const Icon(Icons.arrow_back),
                          );
                          return widget.wrapCloseButton?.call(button) ?? button;
                        },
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
}
