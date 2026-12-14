import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/voice/application/voice_recording_levels.dart';

void main() {
  test(
    'fixed ring rejects silence, invalid, old and over-rate samples; ages to empty',
    () {
      var now = Duration.zero;
      final levels = VoiceRecordingLevels(now: () => now);
      levels.start(1);
      levels.add(1, -80);
      levels.add(1, double.nan);
      levels.add(0, -4);
      expect(levels.bars, isEmpty);
      for (var index = 0; index < 100; index++) {
        levels.add(1, -10);
        levels.add(1, -4);
        now += const Duration(milliseconds: 80);
      }
      expect(levels.bars.length, lessThanOrEqualTo(32));
      final count = levels.bars.length;
      levels.add(1, -80);
      expect(levels.bars.length, count);
      now += const Duration(seconds: 3);
      expect(levels.bars, isEmpty);
      levels.start(2);
      levels.add(1, -4);
      expect(levels.bars, isEmpty);
      levels.add(2, -4);
      expect(levels.bars, hasLength(1));
      levels.clear();
      levels.add(2, -4);
      expect(levels.bars, isEmpty);
      levels.dispose();
    },
  );
}
