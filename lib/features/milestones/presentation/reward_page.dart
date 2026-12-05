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
  }

  bool get _isVisible =>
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
      if (!mounted || presented || !_isVisible) return;
      presented = true;
      widget.onPresented?.call();
    });
  }

  @override
  void dispose() {
    _animation?.removeListener(_schedulePresented);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        if (widget.isSvg)
          SvgPicture.asset(widget.asset, fit: BoxFit.contain)
        else
          Image.asset(
            widget.asset,
            fit: BoxFit.contain,
            frameBuilder: (context, child, frame, _) {
              if (frame != null) {
                _imageReady = true;
                _schedulePresented();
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
                  if (widget.title != null) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: DecoratedBox(
                        decoration: WaterVisual.rewardTitleDecoration,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Text(
                            widget.title!,
                            style: WaterVisual.rewardTitleText,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
