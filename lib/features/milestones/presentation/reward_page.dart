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
  bool _presented = false;
  bool _readyImage = false;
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
              errorBuilder: (_, _, _) => _error(),
              imageBuilder: (_, child) => _ready(child),
            )
          else
            Image.asset(
              widget.asset,
              fit: BoxFit.cover,
              semanticLabel: widget.title,
              errorBuilder: (_, _, _) => _error(),
              frameBuilder: (context, child, frame, _) =>
                  frame != null ? _ready(child) : child,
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
                    onPressed: () => Navigator.pop(context),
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
  );
}
