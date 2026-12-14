import 'dart:io' show Platform;
import 'package:flutter/services.dart';

final _platformSamples = const EventChannel(
  'hu.elizerpist.hajnal/ime_insets',
).receiveBroadcastStream().map((value) => (value as num?)?.toDouble());

/// Android emits physical inset samples; iOS emits only UIKit DID completions.
/// A null event marks completion and leaves geometry to Flutter window metrics.
Stream<double?>? platformImeInsets() =>
    Platform.isAndroid || Platform.isIOS ? _platformSamples : null;
