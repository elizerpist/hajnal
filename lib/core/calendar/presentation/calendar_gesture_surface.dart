import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../application/calendar_navigation.dart';

class CalendarGestureSurface extends StatefulWidget {
  const CalendarGestureSurface({
    super.key,
    required this.onMove,
    required this.child,
    this.enabled = true,
  });

  final ValueChanged<CalendarMove> onMove;
  final Widget child;
  final bool enabled;

  @override
  State<CalendarGestureSurface> createState() => _CalendarGestureSurfaceState();
}

class _CalendarGestureSurfaceState extends State<CalendarGestureSurface> {
  Offset _drag = Offset.zero;

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    behavior: HitTestBehavior.opaque,
    gestures: widget.enabled
        ? {
            _CalendarPanGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  _CalendarPanGestureRecognizer
                >(_CalendarPanGestureRecognizer.new, (recognizer) {
                  recognizer
                    ..dragStartBehavior = DragStartBehavior.down
                    ..gestureSettings = MediaQuery.maybeGestureSettingsOf(
                      context,
                    )
                    ..onDown = (_) {
                      _drag = Offset.zero;
                    }
                    ..onUpdate = (details) {
                      _drag += details.delta;
                    }
                    ..onEnd = (_) {
                      final move = calendarMoveForDrag(_drag.dx, _drag.dy);
                      _drag = Offset.zero;
                      if (move != null) widget.onMove(move);
                    }
                    ..onCancel = () {
                      _drag = Offset.zero;
                    };
                }),
          }
        : const {},
    child: widget.child,
  );
}

class _CalendarPanGestureRecognizer extends PanGestureRecognizer {
  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      // Match directional drag slop so an ancestor pager cannot claim it first.
      globalDistanceMoved.abs() >
      computeHitSlop(pointerDeviceKind, gestureSettings);
}
