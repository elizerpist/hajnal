import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/reset/data/reset_data.dart';

void main() {
  test(
    'erases only app-owned private data and tolerates repeated reset',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'hajnal-reset-test',
      );
      addTearDown(() => directory.delete(recursive: true));
      for (final name in [
        'hajnal.sqlite',
        'hajnal.sqlite-wal',
        'hajnal.sqlite-shm',
        'hajnal.sqlite-journal',
      ]) {
        await File('${directory.path}/$name').writeAsString('private');
      }
      for (final name in ['voice', 'voice_staging', 'artwork']) {
        final sub = await Directory('${directory.path}/$name').create();
        await File('${sub.path}/file').writeAsString('private');
      }
      final marker = await File(
        '${directory.path}/marker',
      ).writeAsString('marker');
      final unrelated = await File(
        '${directory.path}/hajnal.sqlite-other',
      ).writeAsString('keep');
      var pinsCleared = 0;
      final data = ResetData(
        directory,
        clearPins: () async {
          pinsCleared++;
        },
      );
      await data.erase();
      await data.erase();
      expect(await marker.exists(), isTrue);
      expect(await unrelated.exists(), isTrue);
      expect((await directory.list().length), 2);
      expect(pinsCleared, 2);
    },
  );
}
