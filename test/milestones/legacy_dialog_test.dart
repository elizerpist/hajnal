import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/application/water_controller.dart';
import 'package:hajnal/features/milestones/domain/water_board.dart';
import 'package:hajnal/features/milestones/presentation/water_page.dart';
import 'water_page_test.dart' show MemoryBoard;

void main() {
  testWidgets('legacy decision may be deferred, then explicitly reclaimed', (
    tester,
  ) async {
    final store = MemoryBoard()
      ..tiles.add(const WaterTile(6, 6, TileType.curve, 2));
    final controller = WaterController(store);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => WaterPage(controller: controller),
                ),
              ),
              child: const Text('Nyitás'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Nyitás'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 útlapka van'), findsOneWidget);
    await tester.tap(find.text('Később'));
    await tester.pumpAndSettle();
    expect(store.tiles, hasLength(1));
    expect(store.counts[TileType.curve], 0);
    await tester.tap(find.text('Nyitás'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visszaveszem a lapkákat'));
    await tester.pumpAndSettle();
    expect(store.tiles, isEmpty);
    expect(store.counts[TileType.curve], 1);
    await tester.pumpWidget(const SizedBox());
    await controller.close();
    controller.dispose();
  });
}
