import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/theme/water_visual.dart';
import '../domain/water_view_data.dart';

class RewardPage extends StatefulWidget {
  const RewardPage({
    super.key,
    required this.asset,
    this.title,
    this.isSvg = false,
    this.onPresented,
  }) : media = const [],
       initialIndex = 0,
       onPagePresented = null;

  RewardPage.gallery({
    super.key,
    required this.media,
    this.initialIndex = 0,
    this.onPagePresented,
  }) : assert(media.isNotEmpty),
       assert(initialIndex >= 0 && initialIndex < media.length),
       asset = media[initialIndex].asset,
       title = null,
       isSvg = false,
       onPresented = null;

  final String asset;
  final String? title;
  final bool isSvg;
  final VoidCallback? onPresented;
  final List<MilestoneMedia> media;
  final int initialIndex;
  final ValueChanged<int>? onPagePresented;

  @override
  State<RewardPage> createState() => RewardPageState();
}

class RewardPageState extends State<RewardPage> {
  final Set<int> _presented = {};
  final Set<int> _readyImages = {};
  bool _scheduled = false;
  bool _scrolling = false;
  late int _current;
  PageController? _pages;
  ModalRoute<dynamic>? _route;
  Animation<double>? _animation;

  @override
  void initState() {
    super.initState();
    _configurePages();
  }

  void _configurePages() {
    _current = widget.initialIndex;
    if (widget.media.isNotEmpty) {
      _pages = PageController(initialPage: _current);
    }
  }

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

  bool _canPresent(int index) {
    if (!_readyImages.contains(index) ||
        _presented.contains(index) ||
        index != _current ||
        _scrolling ||
        !_isVisible) {
      return false;
    }
    final pages = _pages;
    if (pages != null && pages.hasClients) {
      final page = pages.page;
      if (pages.position.isScrollingNotifier.value ||
          page == null ||
          (page - index).abs() > 0.0001) {
        return false;
      }
    }
    return widget.onPresented != null || widget.onPagePresented != null;
  }

  void _schedulePresented() {
    final index = _current;
    if (_scheduled || !_canPresent(index)) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      if (!_canPresent(index)) {
        _schedulePresented();
        return;
      }
      _presented.add(index);
      widget.onPresented?.call();
      widget.onPagePresented?.call(index);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didUpdateWidget(covariant RewardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset ||
        oldWidget.isSvg != widget.isSvg ||
        oldWidget.media != widget.media ||
        oldWidget.initialIndex != widget.initialIndex) {
      _readyImages.clear();
      _presented.clear();
      _pages?.dispose();
      _pages = null;
      _scrolling = false;
      _configurePages();
    }
  }

  Widget _error(int index) {
    _readyImages.remove(index);
    return Semantics(
      label: 'A kép nem tölthető be',
      child: const Center(child: Icon(Icons.broken_image_outlined)),
    );
  }

  Widget _ready(int index, Widget child) {
    _readyImages.add(index);
    _schedulePresented();
    return child;
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      _scrolling = true;
    } else if (notification is ScrollEndNotification) {
      final page = _pages?.page;
      if (page != null && (page - page.round()).abs() < 0.0001) {
        _scrolling = false;
        final index = page.round();
        if (_current != index) setState(() => _current = index);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _schedulePresented();
        });
      }
    }
    return false;
  }

  void _movePage(int delta) {
    final target = _current + delta;
    if (target < 0 || target >= widget.media.length) return;
    _pages!.animateToPage(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  Widget _image(int index) {
    final media = widget.media.isEmpty ? null : widget.media[index];
    final asset = media?.asset ?? widget.asset;
    final title = media?.label ?? widget.title;
    final Widget image;
    if (widget.media.isEmpty && widget.isSvg) {
      image = SvgPicture.asset(
        asset,
        fit: BoxFit.cover,
        semanticsLabel: title,
        errorBuilder: (_, _, _) => _error(index),
        imageBuilder: (_, child) => _ready(index, child),
      );
    } else {
      image = Image.asset(
        asset,
        fit: BoxFit.cover,
        semanticLabel: title,
        errorBuilder: (_, _, _) => _error(index),
        frameBuilder: (context, child, frame, _) =>
            frame != null ? _ready(index, child) : child,
      );
    }
    return _ImageLifetime(
      key: ValueKey('$index:$asset'),
      onDispose: () => _readyImages.remove(index),
      child: image,
    );
  }

  @override
  void dispose() {
    _animation?.removeListener(_schedulePresented);
    _pages?.dispose();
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
          if (widget.media.isEmpty)
            _image(0)
          else
            Semantics(
              label: 'Képnéző',
              value: '${_current + 1}. kép a ${widget.media.length}-ból',
              increasedValue: _current + 1 < widget.media.length
                  ? '${_current + 2}. kép a ${widget.media.length}-ból'
                  : null,
              decreasedValue: _current > 0
                  ? '$_current. kép a ${widget.media.length}-ból'
                  : null,
              onIncrease: _current + 1 < widget.media.length
                  ? () => _movePage(1)
                  : null,
              onDecrease: _current > 0 ? () => _movePage(-1) : null,
              child: NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: PageView.builder(
                  controller: _pages,
                  itemCount: widget.media.length,
                  itemBuilder: (_, index) => _image(index),
                ),
              ),
            ),
          if (widget.media.isNotEmpty && widget.media.length > 1)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: DecoratedBox(
                    decoration: WaterVisual.rewardPageIndicatorDecoration,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (
                            var index = 0;
                            index < widget.media.length;
                            index++
                          )
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: Icon(
                                Icons.circle,
                                size: 6,
                                color: WaterVisual.rewardIcon.withValues(
                                  alpha: index == _current ? 1 : .45,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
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

class _ImageLifetime extends StatefulWidget {
  const _ImageLifetime({
    super.key,
    required this.onDispose,
    required this.child,
  });
  final VoidCallback onDispose;
  final Widget child;

  @override
  State<_ImageLifetime> createState() => _ImageLifetimeState();
}

class _ImageLifetimeState extends State<_ImageLifetime> {
  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
