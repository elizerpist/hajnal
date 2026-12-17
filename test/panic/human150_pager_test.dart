import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/presentation/writing_pager.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    WritingPagerController pager, {
    required Future<bool> Function(int) onSelected,
    bool Function()? blocked,
    bool Function(int)? canPreview,
  }) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: pager.wrap(
              context,
              pager.view([
                for (final name in ['previous', 'writing', 'next'])
                  ColoredBox(
                    key: ValueKey('page-$name'),
                    color: Colors.blue,
                    child: Center(child: Text(name)),
                  ),
              ]),
              blocked: blocked ?? () => false,
              onSelected: onSelected,
              canPreview: canPreview,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      pager.dispose();
    });
  }

  testWidgets(
    'finger reveals neighbor and rejected choice settles to original page',
    (tester) async {
      final pager = WritingPagerController(initialPage: 1, pageCount: 3);
      final choice = Completer<bool>();
      await open(tester, pager, onSelected: (_) => choice.future);
      final drag = await tester.startGesture(const Offset(300, 240));
      await drag.moveBy(const Offset(-100, 0));
      await drag.moveBy(const Offset(-70, 0));
      await tester.pump();
      expect(pager.pages.page, allOf(greaterThan(1), lessThan(2)));
      expect(
        tester.getRect(find.byKey(const ValueKey('page-next'))).left,
        lessThan(412),
      );
      await drag.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(pager.pages.page, greaterThan(1.5));
      choice.complete(false);
      await tester.pumpAndSettle();
      expect(pager.pages.page, closeTo(1, .001));
    },
  );

  testWidgets(
    'committed presentation remains navigable during a delayed write',
    (tester) async {
      final pager = WritingPagerController(initialPage: 1, pageCount: 3);
      final write = Completer<void>();
      var selected = 1;
      await open(
        tester,
        pager,
        onSelected: (index) async {
          selected = index;
          pager.sync(index);
          await write.future;
          return true;
        },
      );
      await tester.dragFrom(const Offset(300, 240), const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(selected, 2);
      expect(pager.pages.page, closeTo(2, .001));
      await tester.dragFrom(const Offset(100, 240), const Offset(180, 0));
      await tester.pumpAndSettle();
      expect(selected, 1);
      expect(pager.pages.page, closeTo(1, .001));
      write.complete();
      await tester.pumpAndSettle();
      expect(pager.pages.page, closeTo(1, .001));
    },
  );

  testWidgets(
    'vertical, system edges, blocked flow and locked target do not navigate',
    (tester) async {
      final pager = WritingPagerController(initialPage: 1, pageCount: 3);
      var blocked = false, locked = false, selections = 0;
      await open(
        tester,
        pager,
        blocked: () => blocked,
        canPreview: (index) => !locked || index != 2,
        onSelected: (index) async {
          selections++;
          pager.sync(index);
          return true;
        },
      );
      await tester.dragFrom(const Offset(250, 240), const Offset(0, -180));
      await tester.dragFrom(const Offset(8, 240), const Offset(180, 0));
      await tester.dragFrom(const Offset(408, 240), const Offset(-180, 0));
      blocked = true;
      await tester.dragFrom(const Offset(300, 240), const Offset(-180, 0));
      blocked = false;
      locked = true;
      await tester.dragFrom(const Offset(300, 240), const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(selections, 0);
      expect(pager.pages.page, closeTo(1, .001));
      locked = false;
      await tester.dragFrom(const Offset(300, 240), const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(selections, 1);
      expect(pager.pages.page, closeTo(2, .001));
    },
  );

  testWidgets('seek hitbox rejects outside points and zero transforms', (
    tester,
  ) async {
    final key = GlobalKey();
    Widget frame(double scale) => MaterialApp(
      home: Center(
        child: Transform.scale(
          scale: scale,
          child: SizedBox(key: key, width: 100, height: 48),
        ),
      ),
    );
    await tester.pumpWidget(frame(1));
    final center = tester.getCenter(find.byKey(key));
    expect(
      WritingPagerController.hitBox(key, PointerDownEvent(position: center)),
      isTrue,
    );
    expect(
      WritingPagerController.hitBox(
        key,
        PointerDownEvent(position: center + const Offset(200, 0)),
      ),
      isFalse,
    );
    await tester.pumpWidget(frame(0));
    expect(
      WritingPagerController.hitBox(key, PointerDownEvent(position: center)),
      isFalse,
    );
  });
}
