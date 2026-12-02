import 'package:drift/drift.dart';

import '../../database/hajnal_database.dart';
import '../application/dictation_settings_store.dart';
import '../domain/dictation_engine.dart';

class DictationSettingsRepository implements DictationSettingsStore {
  DictationSettingsRepository(this._db);
  final HajnalDatabase _db;

  @override
  Future<DictationEngine> load() async {
    final row = await (_db.select(
      _db.dictationSettings,
    )..where((table) => table.id.equals(1))).getSingleOrNull();
    if (row == null) return DictationEngine.whisperBase;
    final engine = DictationEngine.fromId(row.engine);
    if (engine == null) throw StateError('Unknown dictation engine');
    return engine;
  }

  @override
  Future<void> save(DictationEngine engine) => _db
      .into(_db.dictationSettings)
      .insertOnConflictUpdate(
        DictationSettingsCompanion.insert(
          id: const Value(1),
          engine: engine.id,
        ),
      )
      .then((_) {});
}
