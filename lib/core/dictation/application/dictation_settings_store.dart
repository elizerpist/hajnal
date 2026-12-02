import '../domain/dictation_engine.dart';

abstract interface class DictationSettingsStore {
  Future<DictationEngine> load();
  Future<void> save(DictationEngine engine);
}
