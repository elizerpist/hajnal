import 'package:flutter/services.dart';

import '../../features/sponsor/application/contact_picker.dart';

/// One instance belongs to one screen session; disposed sessions ignore results.
class PlatformContactPicker implements ContactPicker {
  static const _channel = MethodChannel('hu.elizerpist.hajnal/contact_picker');
  bool _pending = false;
  bool _disposed = false;

  @override
  Future<SelectedContact?> pick() async {
    if (_pending || _disposed) return null;
    _pending = true;
    try {
      final value = await _channel.invokeMapMethod<String, Object?>('pick');
      if (_disposed || value == null) return null;
      final name = value['name'];
      final phone = value['phone'];
      if (name is! String || phone is! String || phone.trim().isEmpty) {
        throw PlatformException(code: 'invalid_contact');
      }
      return SelectedContact(name: name, phone: phone);
    } on MissingPluginException {
      if (_disposed) return null;
      throw PlatformException(code: 'unavailable');
    } on PlatformException {
      if (_disposed) return null;
      rethrow;
    } on TypeError {
      if (_disposed) return null;
      throw PlatformException(code: 'invalid_contact');
    } finally {
      _pending = false;
    }
  }

  @override
  void dispose() => _disposed = true;
}
