import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/presentation/hajnal_context_menu.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/application/history_timeline_rows.dart';
import 'package:hajnal/features/history/presentation/history_month_index.dart';
import 'package:hajnal/features/history/presentation/history_timeline.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'history_layouts_test.dart'
    show mount, sample, longPeriod, currentMonth, selectYear, tiles;

Finder get _list => find.byKey(const Key('history-positioned-list'));
ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: _list, matching: find.byType(Scrollable)).first,
    )
    .position;

void main() {
  testWidgets(
    'short lists have no synthetic travel and retain a requested month',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await mount(
          tester,
          periods: [
            HistoryPeriod(
              id: 8,
              start: DateTime(2025),
              createdAt: DateTime.utc(2025),
              closedAt: DateTime.utc(2025, 2),
              notes: [],
            ),
          ],
        );
        expect(currentMonth(tester), '2025. január');
        var position = _position(tester);
        expect(
          position.maxScrollExtent - position.minScrollExtent,
          closeTo(0, .1),
        );
        await tester.tap(find.byKey(const ValueKey('history-index-2025-2')));
        await tester.pumpAndSettle();
        expect(currentMonth(tester), '2025. február');
        expect(
          tester
              .getSemantics(find.byKey(const ValueKey('history-index-2025-2')))
              .flagsCollection
              .isSelected,
          ui.Tristate.isTrue,
        );
        position = _position(tester);
        expect(
          position.maxScrollExtent - position.minScrollExtent,
          closeTo(0, .1),
        );
        expect(position.outOfRange, isFalse);
        await tester.pump(const Duration(seconds: 1));
        expect(currentMonth(tester), '2025. február');
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'a short final month clamps to its real bottom and survives bounce',
    (tester) async {
      final mounted = await mount(tester, periods: [sample()], bottom: 24);
      final events = mounted.controller.visibleEvents(
        mounted.controller.selected!,
      );
      final last = find.byKey(ValueKey(historyEventKey(events.last)));
      final list = tester.widget<ScrollablePositionedList>(_list);
      expect(list.padding, EdgeInsets.zero);
      expect(list.physics, isA<BouncingScrollPhysics>());
      await selectYear(tester, 2026);
      expect(currentMonth(tester), '2026. január');
      var position = _position(tester);
      expect(position.pixels, closeTo(position.maxScrollExtent, .1));
      final bottom = tester.getRect(_list).bottom;
      final finalRect = tester.getRect(last);
      expect(finalRect.bottom, lessThanOrEqualTo(bottom));
      expect(bottom - finalRect.bottom, lessThanOrEqualTo(16));
      final gesture = await tester.startGesture(tester.getCenter(_list));
      await gesture.moveBy(const Offset(0, -40));
      await gesture.moveBy(const Offset(0, -140));
      await tester.pump();
      expect(_position(tester).outOfRange, isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
      position = _position(tester);
      expect(position.pixels, closeTo(position.maxScrollExtent, .1));
      expect(currentMonth(tester), '2026. január');
      expect(tester.getRect(last).bottom, lessThanOrEqualTo(bottom));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('long month lists stay lazy and spring back at the real top', (
    tester,
  ) async {
    await mount(tester, periods: [longPeriod()]);
    expect(tiles().evaluate().length, inInclusiveRange(1, 35));
    expect(find.byKey(const ValueKey('history-event-note-701')), findsNothing);
    final gesture = await tester.startGesture(tester.getCenter(_list));
    await gesture.moveBy(const Offset(0, 40));
    await gesture.moveBy(const Offset(0, 140));
    await tester.pump();
    expect(_position(tester).outOfRange, isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
    final position = _position(tester);
    expect(position.pixels, closeTo(position.minScrollExtent, .1));
    expect(currentMonth(tester), '2024. január');
    await selectYear(tester, 2026);
    expect(currentMonth(tester), '2026. január');
    expect(tiles().evaluate().length, lessThan(35));
    await tester.timedDrag(
      _list,
      const Offset(0, 420),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(currentMonth(tester), isNot('2026. január'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the heading arrow uses the shared divided menu and real years', (
    tester,
  ) async {
    await mount(tester, periods: [longPeriod()]);
    final title = find.byKey(const ValueKey('history-current-month'));
    final picker = find.byKey(const ValueKey('history-index-year'));
    expect(find.descendant(of: title, matching: picker), findsOneWidget);
    expect(
      find.descendant(
        of: picker,
        matching: find.byIcon(Icons.keyboard_arrow_down),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(HistoryMonthIndex),
        matching: find.byType(HajnalContextMenu<int>),
      ),
      findsNothing,
    );
    await tester.tap(picker);
    await tester.pumpAndSettle();
    for (final year in [2024, 2025, 2026]) {
      expect(find.widgetWithText(PopupMenuItem<int>, '$year'), findsOneWidget);
    }
    expect(find.widgetWithText(PopupMenuItem<int>, '2023'), findsNothing);
    expect(find.byType(PopupMenuDivider), findsNWidgets(2));
    await tester.tap(find.widgetWithText(PopupMenuItem<int>, '2025'));
    await tester.pumpAndSettle();
    expect(currentMonth(tester), '2025. január');
    expect(
      tester.widget<HistoryTimeline>(find.byType(HistoryTimeline)).rows.years,
      [2024, 2025, 2026],
    );
    expect(tester.takeException(), isNull);
  });
}
