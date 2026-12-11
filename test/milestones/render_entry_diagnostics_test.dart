import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_entry_diagnostics.dart';

void main() {
  test('prearmed capture is transferred exactly once with its token', () {
    final settings = WaterEntryDiagnostics(usePreparedTerrain: false);
    final trace = settings.arm({'appSha': 'test'});
    expect(trace.recording, isTrue);
    final token = trace.captureId;
    final transferred = settings.takeArmed();
    expect(transferred, same(trace));
    expect(transferred!.captureId, token);
    final operation = transferred.accept('open');
    expect(operation, isNotNull);
    expect(transferred.activeMeasurement, operation);
    expect(
      transferred.capture.any(
        (event) => event['op'] == operation && event['action'] == 'open',
      ),
      isTrue,
    );
    expect(settings.takeArmed(), isNull);
    expect(settings.usePreparedTerrain, isFalse);
    trace.dispose();
  });
}
