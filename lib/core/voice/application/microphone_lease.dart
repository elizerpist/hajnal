/// A microphone reservation acquired before requesting permission.
class MicrophoneLease {
  Object? _owner;

  MicrophoneReservation? tryAcquire() {
    if (_owner != null) return null;
    final token = Object();
    _owner = token;
    return MicrophoneReservation._(() {
      if (identical(_owner, token)) _owner = null;
    });
  }
}

class MicrophoneReservation {
  MicrophoneReservation._(this._release);
  final void Function() _release;

  void release() => _release();
}
