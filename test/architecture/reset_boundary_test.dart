import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'reset coordinator owns orchestration without platform or UI imports',
    () {
      final code = File(
        'lib/core/reset/application/reset_coordinator.dart',
      ).readAsStringSync();
      for (final forbidden in [
        'dart:io',
        'package:flutter',
        '/data/',
        'BuildContext',
        'MethodChannel',
      ]) {
        expect(code, isNot(contains(forbidden)), reason: forbidden);
      }
      expect(
        code.indexOf('await marker.create()'),
        lessThan(code.indexOf('return _finish()')),
      );
      expect(
        code.indexOf('await quiesce()'),
        lessThan(code.indexOf('await erase()')),
      );
      expect(
        code.indexOf('await erase()'),
        lessThan(code.indexOf('await reopen()')),
      );
      expect(
        code.indexOf('await reopen()'),
        lessThan(code.indexOf('await marker.clear()')),
      );
    },
  );
  test('reset UI forwards intent and never deletes data', () {
    for (final path in [
      'lib/features/dashboard/presentation/dashboard.dart',
      'lib/features/dashboard/presentation/application_reset_dialog.dart',
    ]) {
      final code = File(path).readAsStringSync();
      for (final forbidden in [
        'dart:io',
        'SecureLockStore',
        'ResetData',
        'MethodChannel',
        '.delete(',
      ]) {
        expect(code, isNot(contains(forbidden)), reason: '$path: $forbidden');
      }
    }
  });
  test('route teardown is owned outside widgets', () {
    final lifecycle = File(
      'lib/app/application_lifecycle.dart',
    ).readAsStringSync();
    final root = File('lib/main.dart').readAsStringSync();
    for (final forbidden in [
      'BuildContext',
      'package:flutter',
      'dart:io',
      '/data/',
    ]) {
      expect(lifecycle, isNot(contains(forbidden)), reason: forbidden);
    }
    expect(lifecycle, contains('Future.wait'));
    expect(root, isNot(contains('Future.wait')));
  });
}
