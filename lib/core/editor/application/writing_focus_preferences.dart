enum WritingFocusMode {
  morph('Átalakuló'),
  fixedHeader('Fix fejléc'),
  slideUp('Felcsúszó');

  const WritingFocusMode(this.label);
  final String label;
}

// One app-session preference is shared by all writing owners.
class WritingFocusPreferences {
  WritingFocusMode _mode = WritingFocusMode.morph;
  WritingFocusMode read(Object id) => _mode;
  void write(Object id, WritingFocusMode mode) => _mode = mode;
}

typedef ReflectionFocusMode = WritingFocusMode;
typedef ReflectionFocusPreferences = WritingFocusPreferences;
