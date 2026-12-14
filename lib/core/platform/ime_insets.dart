import 'dart:io' show Platform;
import 'package:flutter/services.dart';

final _platformSamples = const EventChannel(
  'hu.elizerpist.hajnal/ime_insets',
).receiveBroadcastStream();

/// Android emits generation-tagged physical samples; iOS emits UIKit metadata.
/// A null event marks completion and leaves geometry to Flutter window metrics.
Stream<Object?>? platformImeInsets() =>
    Platform.isAndroid || Platform.isIOS ? _platformSamples : null;
