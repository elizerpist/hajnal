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
  });
  final String asset;
  final String? title;
  final bool isSvg;
  final VoidCallback? onPresented;
  @override
  State<RewardPage> createState() => RewardPageState();
}

class RewardPageState extends State<RewardPage> {
  bool presented = false;
  bool _imageReady = false;
  bool _scheduled = false;
  ModalRoute<dynamic>? _route;
  Animation<double>? _animation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    final animation = route?.animation;
    if (_animation != animation) {
      _animation?.removeListener(_schedulePresented);
      _animation = animation;
      _animation?.addListener(_schedulePresented);
    }
    _route = route;
    _schedulePresented();
  }

  bool get _isVisible =>
      TickerMode.valuesOf(context).enabled &&
      (_route?.isCurrent ?? true) &&
      (_animation == null ||
          (_animation!.value > 0 &&
              _animation!.status != AnimationStatus.reverse));

  void _schedulePresented() {
    if (!_imageReady ||
        presented ||
        _scheduled ||
        widget.onPresented == null ||
        !_isVisible) {
      return;
    }
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted || !_imageReady || presented || !_isVisible) return;
      presented = true;
      widget.onPresented?.call();
    });
  }

  @override
  void didUpdateWidget(covariant RewardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset || oldWidget.isSvg != widget.isSvg) {
      _imageReady = false;
      presented = false;
    }
  }

  Widget _error(BuildContext context, Object error, StackTrace? stack) {
    _imageReady = false;
    return Semantics(
      label: 'A kép nem tölthető be',
      child: Center(child: Icon(Icons.broken_image_outlined)),
    );
  }

  Widget _ready(Widget child) {
    _imageReady = true;
    _schedulePresented();
    return child;
  }

  @override
  void dispose() {
    _animation?.removeListener(_schedulePresented);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: WaterVisual.rewardOverlay,
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (widget.isSvg)
            SvgPicture.asset(
              widget.asset,
              fit: BoxFit.cover,
              semanticsLabel: widget.title,
              errorBuilder: _error,
              imageBuilder: (_, child) => _ready(child),
            )
          else
            Image.asset(
              widget.asset,
              fit: BoxFit.cover,
              semanticLabel: widget.title,
              errorBuilder: _error,
              frameBuilder: (context, child, frame, _) {
                if (frame != null) {
                  return _ready(child);
                }
                return child;
              },
            ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Material(
                      color: WaterVisual.rewardBackdrop,
                      shape: const CircleBorder(),
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        tooltip: 'Vissza',
                        color: WaterVisual.rewardIcon,
                        icon: const Icon(Icons.arrow_back),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
