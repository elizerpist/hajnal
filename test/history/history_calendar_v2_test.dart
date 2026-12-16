import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/domain/style_roles.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/presentation/history_calendar.dart';
import 'package:hajnal/features/history/presentation/history_event_appearance.dart';
import 'history_visual_fixture.dart';

void main() {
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
