import 'package:flutter/widgets.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';

// Model the real UIKit WILL target before tests drive Flutter frame metrics.
Widget withImeTarget(Widget child, double physicalTarget) => HajnalImeInsets(
  stream: Stream<Object?>.value({
    'stage': 'metrics',
    'generation': 1,
    'target': physicalTarget,
  }),
  child: child,
);
