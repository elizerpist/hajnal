import 'artwork_test.dart' as artwork;
import 'voice_memos_test.dart' as voice_memos;
import 'dictation_native_test.dart' as dictation_native;
import 'editor_ime_test.dart' as editor_ime;
import 'lock_visual_test.dart' as lock_visual;
import 'practice_visual_test.dart' as practice_visual;

void main() {
  editor_ime.main();
  voice_memos.main();
  dictation_native.main();
  artwork.main();
  practice_visual.main();
  lock_visual.main();
}
