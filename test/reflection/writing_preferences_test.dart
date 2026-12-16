import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/application/writing_focus_preferences.dart';

void main() {
  test(
    'the global writing mode is shared by reflection practice and panic owners',
    () {
      final preferences = WritingFocusPreferences();
      preferences.write(1, WritingFocusMode.slideUp);
      expect(preferences.read(('panic', 2)), WritingFocusMode.slideUp);
      preferences.write(('practice', 3), WritingFocusMode.fixedHeader);
      expect(preferences.read(1), WritingFocusMode.fixedHeader);
    },
  );
}
