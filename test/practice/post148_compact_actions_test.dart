import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/presentation/practice_manager.dart';
import 'practice_widget_test.dart' show MemoryPracticeStore;

void main() {
  testWidgets(
    'active and paused rows keep compact horizontal actions and order',
    (tester) async {
      final store = MemoryPracticeStore();
      final controller = PracticeController(store);
      await store.add(
        const PracticeContent(title: 'Aktív', text: 'Első'),
        activate: true,
      );
      await store.add(
        const PracticeContent(title: 'Pihenő', text: 'Második'),
        activate: false,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(body: PracticeManager(controller: controller)),
        ),
      );
      store.emit();
      await tester.pumpAndSettle();
      final first = find.byKey(const ValueKey('practice-card-1'));
      final second = find.byKey(const ValueKey('practice-card-2'));
      final pause = find.byTooltip('Aktív szüneteltetése');
      final play = find.byTooltip('Pihenő aktiválása');
      for (final (row, action, name) in [
        (first, pause, 'Aktív'),
        (second, play, 'Pihenő'),
      ]) {
        final menu = find.byTooltip('$name műveletei');
        final a = tester.getRect(action),
            m = tester.getRect(menu),
            r = tester.getRect(row);
        expect(a.right, lessThanOrEqualTo(m.left));
        expect(a.center.dy, r.center.dy);
        expect(m.top, r.top);
        expect(a.width, greaterThanOrEqualTo(48));
        expect(m.width, greaterThanOrEqualTo(48));
        expect(r.height, lessThan(90));
      }
      await tester.tap(play);
      await tester.pumpAndSettle();
      expect(controller.active?.id, 2);
      expect(
        tester.getTopLeft(first).dy,
        lessThan(tester.getTopLeft(second).dy),
      );
      await tester.tap(find.byTooltip('Pihenő szüneteltetése'));
      await tester.pumpAndSettle();
      expect(controller.active, isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await store.events.close();
    },
  );
}
