import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('renderer selection reaches ForestGround from WaterBoardView', () {
    final source = File(
      'lib/features/milestones/presentation/water_board_view.dart',
    ).readAsStringSync();
    expect(source, contains('this.usePreparedTerrain = true'));
    expect(source, contains('usePreparedTerrain: widget.usePreparedTerrain'));
  });
}
