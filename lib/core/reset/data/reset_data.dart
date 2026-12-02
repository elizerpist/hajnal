import 'dart:io';
import 'package:path/path.dart' as p;

class ResetData {
  ResetData(this.directory, {required this.clearPins});
  final Directory directory;
  final Future<void> Function() clearPins;

  Future<void> erase() async {
    await clearPins();
    for (final name in [
      'hajnal.sqlite',
      'hajnal.sqlite-wal',
      'hajnal.sqlite-shm',
      'hajnal.sqlite-journal',
      'voice',
      'voice_staging',
      'artwork',
    ]) {
      final path = p.join(directory.path, name);
      final type = await FileSystemEntity.type(path, followLinks: false);
      if (type == FileSystemEntityType.notFound) continue;
      if (type == FileSystemEntityType.directory) {
        await Directory(path).delete(recursive: true);
      } else if (type == FileSystemEntityType.link) {
        await Link(path).delete();
      } else {
        await File(path).delete();
      }
    }
  }
}
