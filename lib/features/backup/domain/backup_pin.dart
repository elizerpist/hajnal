final _pinPattern = RegExp(r'[0-9]{6,64}');

bool validBackupPin(String pin) =>
    _pinPattern.matchAsPrefix(pin)?.end == pin.length;
