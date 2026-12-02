abstract interface class ResetMarker {
  Future<bool> exists();
  Future<void> create();
  Future<void> clear();
}
