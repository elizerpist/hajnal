import 'board_diagnostics.dart';
import 'water_board_store.dart';
import 'water_controller.dart';

/// Owns the one controller/load started for a route entry.
class WaterEntryCoordinator {
  WaterEntryCoordinator(this.store, this.diagnostics, this.operation);
  final WaterBoardStore store;
  final BoardDiagnostics diagnostics;
  final int? operation;
  WaterController? _controller;
  bool _closed = false;

  WaterController? start() {
    if (_closed) return null;
    return _controller ??= WaterController(
      store,
      diagnostics: diagnostics,
      openingOperation: operation,
    );
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    final controller = _controller;
    if (controller != null) {
      await controller.close();
      controller.dispose();
    }
  }
}
