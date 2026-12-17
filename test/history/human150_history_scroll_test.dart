import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/history/presentation/history_month_index.dart';
import 'package:hajnal/features/history/presentation/history_event_tile.dart';
import 'history_layouts_test.dart' show mount, sample, longPeriod, selectYear;

void main() {
  for (final long in [false, true]) {
    testWidgets(
      'timeline bounce translates cards without Material stretch ($long)',
      (tester) async {
        await mount(tester, periods: [long ? longPeriod() : sample()]);
        final list = find.byKey(const Key('history-positioned-list'));
        expect(
          find.descendant(
            of: list,
            matching: find.byType(StretchingOverscrollIndicator),
          ),
          findsNothing,
        );
        final index = find.byType(HistoryMonthIndex);
        final indexRect = tester.getRect(index);
        final cards = find.descendant(
          of: list,
          matching: find.byType(HistoryEventTile),
        );
        final first = cards.at(0), second = cards.at(1);
        final firstRect = tester.getRect(first),
            secondRect = tester.getRect(second);
        final gesture = await tester.startGesture(tester.getCenter(list));
        await gesture.moveBy(const Offset(0, 40));
        await gesture.moveBy(const Offset(0, 100));
        await tester.pump();
        final movedFirst = tester.getRect(first),
            movedSecond = tester.getRect(second);
        expect(movedFirst.size, firstRect.size);
        expect(movedSecond.size, secondRect.size);
        expect(
          movedSecond.top - movedFirst.bottom,
          closeTo(secondRect.top - firstRect.bottom, .01),
        );
        expect(movedFirst.top, greaterThan(firstRect.top));
        expect(tester.getRect(index), indexRect);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(tester.getRect(first).top, closeTo(firstRect.top, .1));
        await selectYear(tester, 2026);
        await tester.fling(list, const Offset(0, -1600), 3000);
        await tester.pumpAndSettle();
        final position = tester
            .state<ScrollableState>(
              find
                  .descendant(of: list, matching: find.byType(Scrollable))
                  .first,
            )
            .position;
        expect(position.outOfRange, isFalse);
        final finalCards = find.descendant(
          of: list,
          matching: find.byType(HistoryEventTile),
        );
        final lastRect = tester.getRect(finalCards.last);
        expect(
          tester.getRect(list).bottom - lastRect.bottom,
          inInclusiveRange(-.1, 16),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
