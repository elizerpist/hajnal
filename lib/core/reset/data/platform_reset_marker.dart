import 'package:flutter/services.dart';

import '../application/reset_marker.dart';

class PlatformResetMarker implements ResetMarker {
  static const _channel = MethodChannel('hu.elizerpist.hajnal/reset_marker');

  @override
  Future<bool> exists() async {
    final result = await _channel.invokeMethod<bool>('exists');
    if (result == null) throw StateError('Reset marker state unavailable');
    return result;
  }

  @override
  Future<void> create() => _channel.invokeMethod<void>('create');

  @override
  Future<void> clear() => _channel.invokeMethod<void>('clear');
}
