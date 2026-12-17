import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/calendar/application/calendar_navigation.dart';
import 'package:hajnal/core/calendar/presentation/calendar_month_navigator.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/presentation/history_calendar.dart';
import 'package:hajnal/features/onboarding/presentation/onboarding_calendar.dart';

import '../history/history_visual_fixture.dart';

void main() {
  test('one dominant axis resolves each direction and ignores short drags', () {
    expect(calendarMoveForDrag(-90, -70), CalendarMove.nextMonth);
    expect(calendarMoveForDrag(90, -70), CalendarMove.previousMonth);
    expect(calendarMoveForDrag(70, -90), CalendarMove.nextYear);
    expect(calendarMoveForDrag(-70, 90), CalendarMove.previousYear);
    expect(calendarMoveForDrag(-90, -90), CalendarMove.nextMonth);
    expect(calendarMoveForDrag(12, -20), isNull);
  });

  test(
    'month navigation clamps civil and onboarding bounds without day math',
    () {
      final navigation = CalendarNavigation(
        firstDate: DateTime(1),
        lastDate: DateTime(2026, 11, 27),
      );
      expect(
        navigation.move(DateTime(2024, 12, 31), CalendarMove.nextMonth),
        DateTime(2025),
      );
      expect(
        navigation.move(DateTime(2024, 2, 29), CalendarMove.nextYear),
        DateTime(2025, 2),
      );
      expect(
        navigation.move(DateTime(2026, 10), CalendarMove.nextYear),
        DateTime(2026, 11),
      );
      expect(
        navigation.move(DateTime(1), CalendarMove.previousMonth),
        DateTime(1),
      );
      expect(
        navigation.move(DateTime(1, 2), CalendarMove.previousYear),
        DateTime(1),
      );
      final history = CalendarNavigation(
        firstDate: DateTime(1),
        lastDate: DateTime(9999, 12, 31),
      );
      expect(
        history.move(DateTime(9999, 12), CalendarMove.nextMonth),
        DateTime(9999, 12),
      );
      expect(
        history.move(DateTime(9999, 2), CalendarMove.nextYear),
        DateTime(9999, 12),
      );
      expect(
        () => CalendarNavigation(
          firstDate: DateTime(2026),
          lastDate: DateTime(2025),
        ),
        throwsArgumentError,
      );
    },
  );

  testWidgets('onboarding clamps both ends and does not select future days', (
    tester,
  ) async {
    var changes = 0;
    await tester.pumpWidget(
      historyVisualFrame(
        OnboardingCalendar(
          date: DateTime(1),
          today: DateTime(1, 2, 15),
          onChanged: (_) => changes++,
        ),
      ),
    );
    final surface = find.byKey(const Key('calendar-gesture-surface'));
    await tester.drag(surface, const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(find.text('január'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_left),
          )
          .onPressed,
      isNull,
    );
    await tester.drag(surface, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(find.text('február'), findsOneWidget);
    await tester.drag(surface, const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(find.text('február'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_right),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<InkWell>(find.byKey(const Key('calendar-day-1-2-16')))
          .onTap,
      isNull,
    );
    expect(changes, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large-text calendar keeps an explicit overflow scroll control', (
    tester,
  ) async {
    await tester.pumpWidget(
      historyVisualFrame(
        Center(
          child: SizedBox(
            width: 280,
            child: OnboardingCalendar(
              date: DateTime(2024, 2, 29),
              today: DateTime(2026, 11, 27),
              onChanged: (_) {},
            ),
          ),
        ),
        textScale: 1.8,
      ),
    );
    await tester.pumpAndSettle();
    final scrollbar = find.byType(Scrollbar);
    expect(scrollbar, findsOneWidget);
    final control = tester.widget<Scrollbar>(scrollbar);
    expect(control.thumbVisibility, isTrue);
    final rect = tester.getRect(scrollbar);
    await tester.dragFrom(
      Offset(rect.left + 50, rect.bottom - 3),
      const Offset(160, 0),
    );
    await tester.pumpAndSettle();
    expect(control.controller!.offset, greaterThan(0));
    expect(find.text('február'), findsOneWidget);
    expect(find.text('2024.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final history in [false, true]) {
    testWidgets(
      '${history ? 'history' : 'onboarding'} calendar owns all four drags and leaves selected day intact',
      (tester) async {
        final pager = PageController();
        addTearDown(pager.dispose);
        var changes = 0;
        final selected = DateTime(2024, 2, 29);
        await tester.pumpWidget(
          historyVisualFrame(
            PageView(
              controller: pager,
              children: [
                Column(
                  children: [
                    const SizedBox(
                      key: Key('outside-calendar'),
                      height: 70,
                      width: double.infinity,
                    ),
                    Expanded(
                      child: history
                          ? HistoryCalendar(
                              events: [
                                HistoryEvent(
                                  HistoryEventType.start,
                                  selected,
                                  'Kezdet',
                                ),
                              ],
                              initialDate: selected,
                              today: DateTime(2026, 11, 27),
                            )
                          : OnboardingCalendar(
                              date: selected,
                              today: DateTime(2026, 11, 27),
                              onChanged: (_) => changes++,
                            ),
                    ),
                  ],
                ),
                const Center(child: Text('Másik fejezet')),
              ],
            ),
          ),
        );
        final prefix = history ? 'history-calendar' : 'calendar';
        final body = find.byKey(Key('$prefix-gesture-surface'));
        Future<void> drag(Offset offset) async {
          await tester.drag(body, offset);
          await tester.pumpAndSettle();
          expect(pager.page, 0);
          expect(changes, 0);
          if (history) expect(find.text('1 esemény'), findsOneWidget);
        }

        await drag(const Offset(-100, -65));
        expect(find.text('március'), findsOneWidget);
        expect(find.text('2024.'), findsOneWidget);
        await drag(const Offset(100, 0));
        expect(find.text('február'), findsOneWidget);
        await drag(const Offset(20, -100));
        expect(find.text('2025.'), findsOneWidget);
        expect(find.text('február'), findsOneWidget);
        await drag(const Offset(0, 100));
        expect(find.text('2024.'), findsOneWidget);
        final leapDay = history
            ? 'history-day-2024-2-29'
            : 'calendar-day-2024-2-29';
        expect(find.byKey(Key(leapDay)), findsOneWidget);
        await tester.tap(find.byKey(Key(leapDay)));
        await tester.pumpAndSettle();
        expect(changes, history ? 0 : 1);
        await tester.dragFrom(
          tester.getCenter(find.byKey(const Key('outside-calendar'))),
          const Offset(-500, 0),
        );
        await tester.pumpAndSettle();
        expect(pager.page, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '${history ? 'history' : 'onboarding'} reuses month/year picker and picker scrolling does not navigate',
      (tester) async {
        await loadHistoryVisualFonts(tester);
        final pager = PageController();
        addTearDown(pager.dispose);
        var changes = 0;
        await tester.pumpWidget(
          historyVisualFrame(
            PageView(
              controller: pager,
              children: [
                history
                    ? HistoryCalendar(
                        events: const [],
                        initialDate: DateTime(2024, 2, 29),
                        today: DateTime(2026, 11, 27),
                      )
                    : OnboardingCalendar(
                        date: DateTime(2024, 2, 29),
                        today: DateTime(2026, 11, 27),
                        onChanged: (_) => changes++,
                      ),
                const Text('Másik fejezet'),
              ],
            ),
          ),
        );
        final prefix = history ? 'history-calendar' : 'calendar';
        final animation = find.descendant(
          of: find.byType(CalendarMonthNavigator),
          matching: find.byType(AnimatedSize),
        );
        final animationState = tester.state(animation);
        final dayHeight = tester.getSize(animation).height;
        await tester.tap(find.byKey(Key('$prefix-month')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 60));
        expect(tester.state(animation), same(animationState));
        expect(tester.getSize(animation).height, lessThan(dayHeight));
        expect(tester.getSize(animation).height, greaterThan(208));
        await tester.pumpAndSettle();
        final panel = find.byKey(Key('$prefix-selection-panel'));
        expect(panel, findsOneWidget);
        if (history) {
          await captureHistoryFrame(tester, 'post148-calendar-months');
        }
        await tester.drag(panel, const Offset(-100, -20));
        await tester.pumpAndSettle();
        expect(pager.page, 0);
        expect(find.text('2024.'), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, 'január').last);
        await tester.pumpAndSettle();
        expect(find.text('január'), findsOneWidget);
        await tester.tap(find.byKey(Key('$prefix-year')));
        await tester.pumpAndSettle();
        if (history) {
          await captureHistoryFrame(tester, 'post148-calendar-years');
        }
        final years = find.descendant(
          of: panel,
          matching: find.byType(Scrollable),
        );
        final scroll = tester.state<ScrollableState>(years);
        final before = scroll.position.pixels;
        await tester.drag(panel, const Offset(0, 90));
        await tester.pumpAndSettle();
        expect(scroll.position.pixels, lessThan(before));
        expect(find.text('január'), findsOneWidget);
        expect(pager.page, 0);
        expect(changes, 0);
        await tester.scrollUntilVisible(
          find.widgetWithText(TextButton, '2025.'),
          70,
          scrollable: years,
        );
        await tester.tap(find.widgetWithText(TextButton, '2025.'));
        await tester.pumpAndSettle();
        expect(find.text('2025.'), findsOneWidget);
        expect(find.text('január'), findsOneWidget);
        expect(changes, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('shared picker changes size safely with reduced motion', (
    tester,
  ) async {
    for (final history in [false, true]) {
      await tester.pumpWidget(
        historyVisualFrame(
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: history
                  ? HistoryCalendar(
                      events: const [],
                      initialDate: DateTime(2024, 2, 29),
                      today: DateTime(2026, 11, 27),
                    )
                  : OnboardingCalendar(
                      date: DateTime(2024, 2, 29),
                      today: DateTime(2026, 11, 27),
                      onChanged: (_) {},
                    ),
            ),
          ),
        ),
      );
      final prefix = history ? 'history-calendar' : 'calendar';
      await tester.tap(find.byKey(Key('$prefix-month')));
      await tester.pumpAndSettle();
      expect(find.byKey(Key('$prefix-selection-panel')), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'január').last);
      await tester.pumpAndSettle();
      expect(find.text('január'), findsOneWidget);
      expect(find.byKey(Key('$prefix-selection-panel')), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
