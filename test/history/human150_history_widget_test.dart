import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/calendar/presentation/calendar_month_navigator.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/presentation/history_calendar.dart';
import 'package:hajnal/features/history/presentation/history_page.dart';
import 'package:hajnal/features/onboarding/application/onboarding_draft.dart';
import 'history_deletion_widget_test.dart'
    show DeletionFixture, openPeriodDeletion;
import 'history_visual_fixture.dart';
import 'history_widget_test.dart' show HistoryFixture, chapter;

class _SummaryFixture extends HistoryFixture
    implements HistoryPeriodSummaryReader {
  final requested = <int>[];
  @override
  Future<HistoryPeriodSummary> readPeriodSummary(int periodId) async {
    requested.add(periodId);
    return const HistoryPeriodSummary(meetings: 2, sponsorTopics: 3);
  }
}

void main() {
  for (final scale in [1.0, 1.8]) {
    testWidgets(
      'hidden module tiles react live and cancellation never calls deletion ($scale)',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await loadHistoryVisualFonts(tester);
        final fixture = _SummaryFixture();
        final deletion = DeletionFixture();
        final modules = StreamController<Set<OnboardingModule>>.broadcast(
          sync: true,
        );
        final controller = HistoryController(
          fixture,
          () => DateTime(2026, 12, 17),
          modules: modules.stream,
          deletion: deletion,
        );
        await tester.pumpWidget(
          historyVisualFrame(
            HistoryPage(controller: controller),
            textScale: scale,
          ),
        );
        fixture.stream.add([chapter(1, active: false), chapter(2)]);
        modules.add({});
        controller.select(1);
        await tester.pumpAndSettle();
        final originalCount = controller.events(controller.selected!).length;
        await tester.tap(find.text('Számokban'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey(('history-metric', HistoryEventType.meeting)),
          ),
          findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey(('history-metric', HistoryEventType.sponsor)),
          ),
          findsNothing,
        );
        await openPeriodDeletion(tester);
        expect(find.textContaining('2, a kikapcsolt Gyűlés'), findsOneWidget);
        expect(find.textContaining('3, a kikapcsolt Szponzor'), findsOneWidget);
        final dialogScroll = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Scrollable),
        );
        await tester.drag(dialogScroll, const Offset(0, -1600));
        await tester.pumpAndSettle();
        if (scale > 1) {
          final position = tester.state<ScrollableState>(dialogScroll).position;
          expect(position.maxScrollExtent, greaterThan(0));
          expect(position.extentAfter, closeTo(0, 1e-9));
        }
        await tester.tap(find.text('Mégse'));
        await tester.pumpAndSettle();
        expect(deletion.periods, isEmpty);
        expect(fixture.requested, [1]);
        expect(controller.events(controller.selected!).length, originalCount);
        modules.add({OnboardingModule.meetings, OnboardingModule.sponsor});
        await tester.pumpAndSettle();
        expect(
          find.byKey(
            const ValueKey(('history-metric', HistoryEventType.meeting)),
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(
            const ValueKey(('history-metric', HistoryEventType.sponsor)),
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        await fixture.stream.close();
        await modules.close();
      },
    );
  }

  testWidgets(
    'calendar bounds apply to arrows, swipes, picker and days independent of events',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadHistoryVisualFonts(tester);
      Finder arrow(String tooltip) => find.byWidgetPredicate(
        (widget) => widget is IconButton && widget.tooltip == tooltip,
      );
      Widget calendar(DateTime first, DateTime last) => historyVisualFrame(
        HistoryCalendar(
          key: const Key('bounded'),
          events: const [],
          initialDate: DateTime(2026, 12, 17),
          firstDate: first,
          lastDate: last,
        ),
      );
      await tester.pumpWidget(
        calendar(DateTime(2026, 12, 10), DateTime(2026, 12, 17)),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(arrow('Előző hónap')).onPressed, isNull);
      expect(
        tester.widget<IconButton>(arrow('Következő hónap')).onPressed,
        isNull,
      );
      expect(
        tester
            .widget<InkWell>(
              find.byKey(const ValueKey('history-day-2026-12-9')),
            )
            .onTap,
        isNull,
      );
      expect(
        tester
            .widget<InkWell>(
              find.byKey(const ValueKey('history-day-2026-12-18')),
            )
            .onTap,
        isNull,
      );
      await tester.drag(
        find.byKey(const Key('history-calendar-gesture-surface')),
        const Offset(100, 0),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CalendarMonthNavigator>(find.byType(CalendarMonthNavigator))
            .month,
        DateTime(2026, 12),
      );
      await tester.tap(find.byKey(const Key('history-calendar-year')));
      await tester.pumpAndSettle();
      expect(find.text('2025.'), findsNothing);
      await tester.tap(find.byKey(const Key('history-calendar-month')));
      await tester.pumpAndSettle();
      expect(find.text('január'), findsNothing);
      expect(find.text('december'), findsNWidgets(2));
      await tester.pumpWidget(
        calendar(DateTime(2023, 11, 20), DateTime(2025, 2, 4)),
      );
      await tester.pumpAndSettle();
      final navigator = tester.widget<CalendarMonthNavigator>(
        find.byType(CalendarMonthNavigator),
      );
      expect(navigator.month, DateTime(2025, 2));
      expect(navigator.firstDate, DateTime(2023, 11));
      expect(navigator.lastDate, DateTime(2025, 2));
      final selected = tester.widget<Semantics>(
        find
            .ancestor(
              of: find.byKey(const ValueKey('history-day-2025-2-4')),
              matching: find.byType(Semantics),
            )
            .first,
      );
      expect(selected.properties.selected, isTrue);
      navigator.onMonthChanged(DateTime(2023, 11));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(arrow('Előző hónap')).onPressed, isNull);
      await tester.tap(find.byKey(const Key('history-calendar-month')));
      await tester.pumpAndSettle();
      expect(find.text('január'), findsNothing);
      expect(find.text('december'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final reduced in [false, true]) {
    testWidgets(
      'painted stats surface follows closing, reversal and reduced motion ($reduced)',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await loadHistoryVisualFonts(tester);
        final fixture = HistoryFixture();
        final controller = HistoryController(
          fixture,
          () => DateTime(2026, 12, 17),
        );
        await tester.pumpWidget(
          historyVisualFrame(
            Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: reduced),
                child: HistoryPage(controller: controller),
              ),
            ),
          ),
        );
        fixture.stream.add([chapter(1)]);
        await tester.pumpAndSettle();
        final painted = find.byKey(const Key('history-period-surface'));
        final closed = tester.getRect(painted);
        await tester.tap(find.text('Számokban'));
        await tester.pumpAndSettle();
        final opened = tester.getRect(painted);
        expect(opened.bottom, greaterThan(closed.bottom));
        final surface = tester.widget<DecoratedBox>(painted);
        expect((surface.decoration as BoxDecoration).borderRadius, isNotNull);
        await tester.tap(find.text('Számokban'));
        await tester.pump();
        if (!reduced) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            tester.getRect(painted).bottom,
            inExclusiveRange(closed.bottom, opened.bottom),
          );
          expect(
            find.byKey(const Key('history-metrics-scroll')),
            findsOneWidget,
          );
          await captureHistoryFrame(tester, 'human150-stats-closing');
          await tester.tap(find.text('Számokban'));
          await tester.pump(const Duration(milliseconds: 50));
          await tester.tap(find.text('Számokban'));
        }
        await tester.pumpAndSettle();
        expect(tester.getRect(painted), closed);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        await fixture.stream.close();
      },
    );
  }
}
