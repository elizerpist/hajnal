import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'navigation receives capture armed before input, rather than starting it on open',
    () {
      final source = File('lib/app/hajnal_app.dart').readAsStringSync();
      final begin = source.indexOf('  void _openWater()');
      final end = source.indexOf('  bool _reflectionOpen', begin);
      expect(begin, greaterThanOrEqualTo(0));
      expect(end, greaterThan(begin));
      final open = source.substring(begin, end);
      expect(open.contains('..startPlacementTrace('), isFalse);
      expect(open.contains('_entryDiagnostics'), isTrue);
    },
  );
  test(
    'baseline keeps eager route creation and original parallel decode mode',
    () {
      final app = File('lib/app/hajnal_app.dart').readAsStringSync();
      final catalog = File(
        'lib/features/milestones/presentation/forest_picture_catalog.dart',
      ).readAsStringSync();
      expect(
        app.contains('scheduled: _entryDiagnostics.usePreparedTerrain'),
        isTrue,
      );
      expect(app.contains('coordinator.start()'), isTrue);
      expect(catalog.contains('this.scheduled = true'), isTrue);
    },
  );
}
