import 'package:flutter/services.dart';
import '../../features/sponsor/application/time_picker.dart';

class PlatformTimePicker implements TimePicker {
  static const _channel = MethodChannel('hu.elizerpist.hajnal/time_picker');
  bool _pending = false;

  @override
  Future<TimePickerResult> pick(int minuteOfDay) async {
    if (_pending) return const TimePickCancelled();
    if (minuteOfDay < 0 || minuteOfDay >= 1440) {
      return const TimePickFailed('Érvénytelen időpont');
    }
    _pending = true;
    try {
      final result = await _channel.invokeMapMethod<String, int>('pick', {
        'hour': minuteOfDay ~/ 60,
        'minute': minuteOfDay % 60,
      });
      if (result == null) return const TimePickCancelled();
      final hour = result['hour'], minute = result['minute'];
      if (hour == null ||
          minute == null ||
          hour < 0 ||
          hour > 23 ||
          minute < 0 ||
          minute > 59) {
        return const TimePickFailed('Érvénytelen időpont');
      }
      return TimePicked(hour * 60 + minute);
    } on PlatformException catch (error) {
      return TimePickFailed(error.message ?? error.code);
    } on MissingPluginException catch (error) {
      return TimePickFailed(error.message ?? 'Az időválasztó nem érhető el.');
    } on TypeError {
      return const TimePickFailed('Érvénytelen időpont');
    } on ArgumentError {
      return const TimePickFailed('Érvénytelen időpont');
    } finally {
      _pending = false;
    }
  }
}
