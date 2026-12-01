import 'dart:io' show Platform;
import 'package:flutter/services.dart';

final _androidSamples = const EventChannel(
  'hu.elizerpist.hajnal/ime_insets',
).receiveBroadcastStream().map((value) => (value as num?)?.toDouble());

/// Android animation samples are physical pixels; null ends the animation.
Stream<double?>? androidImeInsets() =>
    Platform.isAndroid ? _androidSamples : null;
