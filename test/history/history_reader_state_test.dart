import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/presentation/history_event_list.dart';
import 'package:hajnal/features/history/presentation/history_event_reader.dart';
import 'package:hajnal/features/history/presentation/history_page.dart';
import 'history_visual_fixture.dart';

class _History implements HistoryStore, HistoryRenaming {
  final changes = StreamController<List<HistoryPeriod>>.broadcast(sync: true);
  String? title = 'Eredeti cím';
  bool fail = false;
  int renames = 0;
  @override
  Stream<List<HistoryPeriod>> watch() => changes.stream;
  void publish() => changes.add([
    HistoryPeriod(
      id: 1,
      start: DateTime(2025, 3, 1),
      createdAt: DateTime.utc(2025, 3, 1),
      closedAt: null,
      notes: [
        HistoryNote(
          31,
          'Megőrzött tartalom',
          DateTime(2025, 3, 5),
          title: title,
        ),
      ],
      reflections: [
        HistoryReflection(32, DateTime(2025, 3, 5), 'Reflexió tartalom'),
      ],
      practices: [
        HistoryPractice(
          33,
          DateTime(2025, 3, 5),
          'Gyakorlat tartalom',
          cardId: 7,
          cardTitle: 'Régi kártya',
          cardText: 'Történeti kártyaszöveg',
          answer: 'not_applied',
        ),
      ],
    ),
  ]);
  @override
  Future<void> renameEvent(HistoryEvent event, String value) async {
    renames++;
    if (fail) throw StateError('save');
    title = value.trim().isEmpty ? null : value.trim();
    publish();
  }
}

void main() {
  testWidgets(
    'rename retries in place then updates the open reader and underlying filtered list',
    (tester) async {
      final history = _History();
      final controller = HistoryController(
        history,
        () => DateTime(2025, 3, 5),
        renaming: history,
      );
      await tester.pumpWidget(
        historyVisualFrame(HistoryPage(controller: controller)),
      );
      history.publish();
      await tester.pumpAndSettle();
      controller.toggleFilter(HistoryEventType.note);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eredeti cím'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bejegyzés menüje').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Átnevezés'));
      await tester.pumpAndSettle();
      history.fail = true;
      await tester.enterText(
        find.byKey(const Key('history-rename-input')),
        ' Új cím ',
      );
      await tester.tap(find.text('Mentés'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Az átnevezés nem sikerült'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('history-rename-input')))
            .controller!
            .text,
        ' Új cím ',
      );
      history.fail = false;
      await tester.tap(find.text('Mentés'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(HistoryEventReader),
          matching: find.text('Új cím'),
        ),
        findsOneWidget,
      );
      expect(controller.filter, HistoryEventType.note);
      expect(
        controller
            .findEvent(
              HistoryEvent(
                HistoryEventType.note,
                DateTime(2025, 3, 5),
                '',
                noteId: 31,
              ),
            )!
            .detail,
        'Megőrzött tartalom',
      );
      await tester.tap(find.text('Bezárás'));
      await tester.pumpAndSettle();
      expect(find.text('Új cím'), findsOneWidget);
      expect(controller.filter, HistoryEventType.note);
      expect(history.renames, 2);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await history.changes.close();
    },
  );

  testWidgets(
    'practice has its own metric label, count and filter on the same day',
    (tester) async {
      final history = _History();
      final controller = HistoryController(history, () => DateTime(2025, 3, 5));
      await tester.pumpWidget(
        historyVisualFrame(HistoryPage(controller: controller)),
      );
      history.publish();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Számokban'));
      await tester.pumpAndSettle();
      final metric = find.byKey(
        const ValueKey(('history-metric', HistoryEventType.practice)),
      );
      await tester.ensureVisible(metric);
      expect(
        find.descendant(of: metric, matching: find.text('Gyakorlat')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: metric, matching: find.text('1')),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: metric,
          matching: find.byTooltip('Gyakorlat szűrése'),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.filter, HistoryEventType.practice);
      expect(
        controller.visibleEvents(controller.selected!).single.practiceEntryId,
        33,
      );
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await history.changes.close();
    },
  );

  testWidgets('reader close preserves an already scrolled timeline list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final events = [
      for (var index = 0; index < 60; index++)
        HistoryEvent(
          HistoryEventType.note,
          DateTime(2025, 1, index + 1),
          'Megőrzött $index',
          noteId: index + 1,
          title: 'Cím $index',
        ),
    ];
    await tester.pumpWidget(
      historyVisualFrame(HistoryEventList(events: events)),
    );
    await tester.drag(find.byType(HistoryEventList), const Offset(0, -900));
    await tester.pumpAndSettle();
    final scroll = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(HistoryEventList),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    final before = scroll.pixels;
    final visible = find.byType(InkWell).hitTestable();
    // The title determines the reader; icon taps deliberately remain filters.
    final title = find
        .byWidgetPredicate(
          (w) => w is Text && (w.data?.startsWith('Cím ') ?? false),
        )
        .hitTestable()
        .first;
    expect(visible, findsWidgets);
    await tester.tap(title);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bezárás'));
    await tester.pumpAndSettle();
    expect(scroll.pixels, before);
    expect(before, greaterThan(0));
  });
}
