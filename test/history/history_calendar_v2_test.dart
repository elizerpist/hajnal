import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/domain/style_roles.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/theme/history_visual.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/presentation/history_calendar.dart';
import 'package:hajnal/features/history/presentation/history_event_appearance.dart';
import 'package:hajnal/features/history/presentation/history_event_tile.dart';
import 'history_visual_fixture.dart';

void main() {
  for (final editable in [false, true]) {
    for (final scale in [1.0, 1.8]) {
      testWidgets(
        'compact calendar date stays bottom right, editable=$editable scale=$scale',
        (tester) async {
          final event = HistoryEvent(
            editable ? HistoryEventType.note : HistoryEventType.start,
            DateTime(2025, 4, 5),
            'Az előnézet egyetlen sora hosszú tartalom esetén is megmarad.',
            title: 'Egy hosszabb bejegyzéscím a kompakt kártyán',
            noteId: editable ? 8 : null,
          );
          await tester.pumpWidget(
            historyVisualFrame(
              Center(
                child: SizedBox(
                  width: 300,
                  child: HistoryEventTile(
                    key: const Key('compact-card'),
                    event: event,
                    onRename: editable ? (_, _) async {} : null,
                  ),
                ),
              ),
              textScale: scale,
            ),
          );
          await tester.pumpAndSettle();
          final card = tester.getRect(find.byKey(const Key('compact-card')));
          final date = find.text(
            historyDate(
              tester.element(find.byKey(const Key('compact-card'))),
              event.date,
            ),
          );
          final dateRect = tester.getRect(date);
          expect(dateRect.bottom, closeTo(card.bottom - 1, .1));
          expect(dateRect.right, closeTo(card.right - 9, .1));
          expect(
            tester.getRect(find.text(event.title!)).right,
            lessThanOrEqualTo(
              tester
                  .getRect(find.byKey(const Key('history-event-actions')))
                  .left,
            ),
          );
          expect(tester.widget<Text>(find.text(event.title!)).maxLines, 1);
          if (scale == 1) {
            expect(card.height, HistoryVisual.eventMinimumHeight);
          }
          if (editable) {
            final menu = tester.getRect(find.byTooltip('Bejegyzés menüje'));
            expect(dateRect.top, greaterThanOrEqualTo(menu.bottom));
            expect(menu.width, greaterThanOrEqualTo(48));
            expect(menu.height, greaterThanOrEqualTo(48));
          } else {
            expect(find.byTooltip('Bejegyzés menüje'), findsNothing);
          }
          expect(
            find.byKey(const Key('history-event-divider')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets(
    'calendar removes only its inner rail and keeps round selected/today plus same-day events',
    (tester) async {
      tester.view.physicalSize = const Size(412, 884);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadHistoryVisualFonts(tester);
      final today = DateTime(2025, 4, 5);
      await tester.pumpWidget(
        historyVisualFrame(
          HistoryCalendar(
            initialDate: today,
            today: today,
            events: [
              HistoryEvent(
                HistoryEventType.reflection,
                today,
                'Napi',
                reflectionId: 1,
              ),
              HistoryEvent(
                HistoryEventType.practice,
                today,
                'Gyakorlatjegyzet',
                practiceEntryId: 2,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await captureHistoryFrame(tester, 'calendar-round-selected-today');
      expect(find.text('Sáv'), findsNothing);
      expect(find.text('2 esemény'), findsOneWidget);
      final selected = tester.widget<Container>(
        find.byKey(const ValueKey('history-marker-2025-4-5')),
      );
      final filled = selected.decoration! as BoxDecoration;
      expect(filled.shape, BoxShape.circle);
      expect(filled.color, isNotNull);
      expect(filled.border, isNull);
      final style = HajnalStyle.of(
        tester.element(find.byType(HistoryCalendar)),
      );
      final background = style.card(CardRole.content).color!;
      final dots = tester.widgetList<Container>(
        find.descendant(
          of: find.byKey(const ValueKey('history-dot-2025-4-5')),
          matching: find.byType(Container),
        ),
      );
      final colors = dots
          .map((dot) => (dot.decoration! as BoxDecoration).color!)
          .toSet();
      expect(colors, {
        HistoryEventAppearance.of(HistoryEventType.reflection, style).ink,
        HistoryEventAppearance.of(HistoryEventType.practice, style).ink,
      });
      for (final ink in colors) {
        final painted = Color.alphaBlend(ink, background).computeLuminance();
        final base = background.computeLuminance();
        final contrast =
            ((painted > base ? painted : base) + .05) /
            ((painted < base ? painted : base) + .05);
        expect(
          contrast,
          greaterThanOrEqualTo(3),
          reason: 'Event dots remain visible below the selected date circle.',
        );
      }
      final normal = tester.widget<Container>(
        find.byKey(const ValueKey('history-marker-2025-4-6')),
      );
      final undecorated = normal.decoration! as BoxDecoration;
      expect(undecorated.shape, BoxShape.circle);
      expect(undecorated.color, isNull);
      expect(undecorated.border, isNull);
      await tester.tap(find.byKey(const ValueKey('history-day-2025-4-6')));
      await tester.pumpAndSettle();
      final outline =
          tester
                  .widget<Container>(
                    find.byKey(const ValueKey('history-marker-2025-4-5')),
                  )
                  .decoration!
              as BoxDecoration;
      expect(outline.color, isNull);
      expect(outline.border, isNotNull);
      expect(find.text('0 esemény'), findsOneWidget);
      await captureHistoryFrame(tester, 'calendar-round-today-outline');
    },
  );
}
