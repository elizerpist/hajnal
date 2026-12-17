import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Presentation only: a drag previews pages; the feature decides whether to commit.
class WritingPagerController {
  static bool hitBox(GlobalKey key, PointerEvent event) {
    final box = key.currentContext?.findRenderObject();
    return box is RenderBox &&
        box.attached &&
        box.hasSize &&
        // Kept-alive offscreen boxes can have a non-invertible transform.
        box.getTransformTo(null).determinant() != 0 &&
        (Offset.zero & box.size).contains(box.globalToLocal(event.position));
  }

  WritingPagerController({
    required int initialPage,
    required this.pageCount,
    this.onSettling,
  }) : _index = initialPage,
       pages = PageController(initialPage: initialPage);

  PageController pages;
  final int pageCount;
  final ValueChanged<bool>? onSettling;
  int _index;
  int? _pointer;
  double _distance = 0;
  bool _blocked = false, _selecting = false, _disposed = false;
  bool _disableAnimations = false;
  int _selection = 0;

  void sync(int index) {
    if (index == _index) return;
    if (!pages.hasClients) {
      pages.dispose();
      pages = PageController(initialPage: index);
    }
    _index = index;
    // A committed presentation change releases navigation even if its write waits.
    _selection++;
    _selecting = false;
    reset(settle: false);
    settle(index);
  }

  void settle(int index) {
    if (_disposed || !pages.hasClients) return;
    onSettling?.call(true);
    if (_disableAnimations) {
      pages.jumpToPage(index);
      onSettling?.call(false);
    } else {
      unawaited(
        pages
            .animateToPage(
              index,
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
            )
            .whenComplete(() {
              if (!_disposed) onSettling?.call(false);
            }),
      );
    }
  }

  void reset({bool settle = true, bool immediate = false}) {
    _pointer = null;
    _distance = 0;
    _blocked = false;
    if (!settle || _disposed || !pages.hasClients) return;
    if (immediate) {
      pages.jumpToPage(_index);
    } else {
      this.settle(_index);
    }
  }

  Widget view(List<Widget> children) => PageView(
    controller: pages,
    physics: const NeverScrollableScrollPhysics(),
    children: children,
  );

  /// Decorations use exactly the content page offset without another animation.
  Widget translate(int index, Widget child) => ClipRect(
    child: AnimatedBuilder(
      animation: pages,
      child: child,
      builder: (context, child) {
        final offset =
            index -
            (pages.hasClients
                ? pages.page ?? _index.toDouble()
                : _index.toDouble());
        if (offset <= -1 || offset >= 1) return const SizedBox.expand();
        return FractionalTranslation(
          translation: Offset(offset, 0),
          child: child,
        );
      },
    ),
  );

  Widget wrap(
    BuildContext context,
    Widget child, {
    Key? key,
    required bool Function() blocked,
    required Future<bool> Function(int) onSelected,
    bool Function(PointerEvent)? excludesStart,
    bool Function(int)? canPreview,
    void Function(int code, int? pointer, int? owner, bool? hitbox)? trace,
  }) {
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    return RawGestureDetector(
      key: key,
      behavior: HitTestBehavior.translucent,
      gestures: {
        _WritingHorizontalDragRecognizer:
            GestureRecognizerFactoryWithHandlers<
              _WritingHorizontalDragRecognizer
            >(
              () => _WritingHorizontalDragRecognizer(),
              (recognizer) => recognizer
                ..screenWidth = MediaQuery.sizeOf(context).width
                ..excludesStart = excludesStart
                ..onPointerDecision = (event, owner) {
                  trace?.call(0, event.pointer, owner, owner == 2);
                }
                ..onPointerStart = (event) {
                  reset(immediate: true);
                  if (!_selecting) _pointer = event.pointer;
                }
                ..onStart = (details) {
                  if (_pointer == null) return;
                  trace?.call(1, _pointer, 1, null);
                  _distance = details.globalPosition.dx - recognizer.startX;
                  _blocked = blocked();
                }
                ..onUpdate = (details) {
                  if (_pointer == null) return;
                  _distance += details.primaryDelta ?? 0;
                  _blocked = _blocked || blocked();
                  trace?.call(2, _pointer, 1, null);
                  final next = _index + (_distance < 0 ? 1 : -1);
                  if (!_blocked && pages.hasClients) {
                    final width = pages.position.viewportDimension;
                    final allowed =
                        next >= 0 &&
                        next < pageCount &&
                        (canPreview?.call(next) ?? true);
                    pages.jumpTo(
                      allowed
                          ? (_index * width - _distance).clamp(
                              0.0,
                              (pageCount - 1) * width,
                            )
                          : _index * width,
                    );
                  }
                }
                ..onCancel = () {
                  trace?.call(4, _pointer, 3, null);
                  reset();
                }
                ..onEnd = (_) {
                  if (_pointer == null) return;
                  trace?.call(3, _pointer, 1, null);
                  final next = _index + (_distance < 0 ? 1 : -1);
                  if (_blocked ||
                      blocked() ||
                      _distance.abs() < 40 ||
                      next < 0 ||
                      next >= pageCount ||
                      !(canPreview?.call(next) ?? true)) {
                    reset();
                    return;
                  }
                  reset(settle: false);
                  settle(next);
                  _selecting = true;
                  final selection = ++_selection;
                  unawaited(() async {
                    try {
                      await onSelected(next);
                    } finally {
                      if (!_disposed && selection == _selection) {
                        _selecting = false;
                        settle(_index);
                      }
                    }
                  }());
                },
            ),
      },
      child: Listener(
        onPointerCancel: (event) {
          if (event.pointer != _pointer) return;
          trace?.call(4, _pointer, 1, null);
          reset(immediate: true);
        },
        child: child,
      ),
    );
  }

  void dispose() {
    _disposed = true;
    pages.dispose();
  }
}

class _WritingHorizontalDragRecognizer extends HorizontalDragGestureRecognizer {
  double screenWidth = 0, startX = 0;
  bool Function(PointerEvent)? excludesStart;
  ValueChanged<PointerDownEvent>? onPointerStart;
  void Function(PointerEvent, int)? onPointerDecision;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    startX = event.position.dx;
    onPointerStart?.call(event);
    super.addAllowedPointer(event);
  }

  @override
  bool isPointerAllowed(PointerEvent event) {
    final seek = excludesStart?.call(event) ?? false;
    final edge = event.position.dx < 24 || event.position.dx > screenWidth - 24;
    onPointerDecision?.call(
      event,
      seek
          ? 2
          : edge
          ? 4
          : 1,
    );
    return !seek && !edge && super.isPointerAllowed(event);
  }
}

class WritingPagerPage extends StatefulWidget {
  const WritingPagerPage({super.key, required this.child});
  final Widget child;
  @override
  State<WritingPagerPage> createState() => _WritingPagerPageState();
}

class _WritingPagerPageState extends State<WritingPagerPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
