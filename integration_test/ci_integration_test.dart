import 'artwork_test.dart' as artwork;
import 'reset_marker_test.dart' as reset_marker;
import 'application_reset_test.dart' as application_reset;
import 'voice_memos_test.dart' as voice_memos;
import 'editor_ime_test.dart' as editor_ime;
import 'lock_visual_test.dart' as lock_visual;
import 'practice_visual_test.dart' as practice_visual;
import 'v4_milestones_test.dart' as v4_milestones;

void main() {
  editor_ime.main();
  voice_memos.main();
  artwork.main();
  reset_marker.main();
  practice_visual.main();
  lock_visual.main();
  application_reset.main();
  v4_milestones.main();
}
