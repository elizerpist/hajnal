sealed class TimePickerResult {
  const TimePickerResult();
}

class TimePicked extends TimePickerResult {
  const TimePicked(this.minuteOfDay);
  final int minuteOfDay;
}

class TimePickCancelled extends TimePickerResult {
  const TimePickCancelled();
}

class TimePickFailed extends TimePickerResult {
  const TimePickFailed(this.message);
  final String message;
}

abstract interface class TimePicker {
  Future<TimePickerResult> pick(int minuteOfDay);
}
