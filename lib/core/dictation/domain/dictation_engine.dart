enum DictationEngine {
  system('system'),
  whisperBase('whisper_base'),
  whisperSmall('whisper_small'),
  parakeetV3('parakeet_v3');

  const DictationEngine(this.id);
  final String id;

  static DictationEngine? fromId(String id) {
    for (final engine in values) {
      if (engine.id == id) return engine;
    }
    return null;
  }
}
