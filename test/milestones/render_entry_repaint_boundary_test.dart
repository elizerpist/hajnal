import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('world is isolated from background repaints', () {
    final source = File(
      'lib/features/milestones/presentation/water_board_view.dart',
    ).readAsStringSync();
    expect(
      RegExp(
        r'child:\s*RepaintBoundary\(\s*child:\s*ForestGround\(',
      ).hasMatch(source),
      isTrue,
    );
  });
}
