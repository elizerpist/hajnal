import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/artwork/artwork_catalog.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/application/history_timeline_rows.dart';
import 'package:hajnal/features/history/presentation/history_calendar.dart';
import 'package:hajnal/features/history/presentation/history_page.dart';
import 'package:hajnal/features/history/presentation/history_timeline.dart';
import 'package:hajnal/features/history/presentation/history_month_index.dart';
import 'history_deletion_widget_test.dart' show DeletionFixture;
import '../editor/writing_visual_fixture.dart' show loadWritingVisualFonts;

class LayoutStore implements HistoryStore {
  final stream = StreamController<List<HistoryPeriod>>.broadcast(sync: true);
  @override
  Stream<List<HistoryPeriod>> watch() => stream.stream;
}

HistoryPeriod sample({
  int id = 1,
  bool active = false,
  bool longTail = false,
}) => HistoryPeriod(
  id: id,
  start: DateTime(2025, 1, 14),
  createdAt: DateTime.utc(2025, 1, 14),
  closedAt: active ? null : DateTime.utc(2026),
  notes: [
    HistoryNote(
      1,
      'Eszembe jutott, kit hívhatok fel.',
      DateTime(2025, 1, 14, 12).toUtc(),
    ),
    HistoryNote(
      2,
      'Találtam egy nyugodtabb helyet.',
      DateTime(2025, 1, 18, 12).toUtc(),
    ),
    HistoryNote(3, 'Februári gondolat', DateTime(2025, 2, 8, 12).toUtc()),
    if (longTail)
      for (var i = 0; i < 20; i++)
        HistoryNote(
          100 + i,
          'További februári bejegyzés $i',
          DateTime(2025, 2, 9 + i, 12).toUtc(),
        ),
  ],
  reflections: [
    HistoryReflection(1, DateTime(2025, 1, 14), 'Ma jólesett egy rövid séta.'),
    HistoryReflection(2, DateTime(2025, 1, 21), 'Este megálltam egy percre.'),
  ],
  meetings: [
    HistoryMeeting(7, DateTime(2025, 1, 15), 'Közös gyűlés', memoryId: 2),
  ],
);

Future<({LayoutStore store, HistoryController controller, GlobalKey capture})>
mount(
  WidgetTester tester, {
  List<HistoryPeriod>? periods,
  Size size = const Size(412, 892),
  double scale = 1,
  DeletionFixture? deletion,
  ValueChanged<int>? onReflection,
  void Function(int occurrenceId, int memoryId)? onMeeting,
  ValueChanged<int>? onPanicNote,
  ValueChanged<int>? onPractice,
  double bottom = 0,
  HistoryListLayout? standaloneLayout,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final store = LayoutStore();
  final controller = HistoryController(
    store,
    () => DateTime(2025, 1, 14),
    deletion: deletion,
  );
  final capture = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: capture,
      child: MaterialApp(
        locale: const Locale('hu'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('hu')],
        theme: hajnalTheme(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            padding: EdgeInsets.only(bottom: bottom),
            viewPadding: EdgeInsets.only(bottom: bottom),
          ),
          child: child!,
        ),
        home: standaloneLayout == null
            ? HistoryPage(
                controller: controller,
                onReflection: onReflection,
                onMeeting: onMeeting,
                onPanicNote: onPanicNote,
                onPractice: onPractice,
              )
            : Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 376,
                    height: 360,
                    child: _TimelineFixture(
                      controller: controller,
                      initialLayout: standaloneLayout,
                      builder: (layout, events, rows) => HistoryTimeline(
                        key: ValueKey(layout),
                        events: events,
                        rows: rows,
                        layout: layout,
                        active: controller.selected!.active,
                        filter: controller.filter,
                        onTypeTap: controller.toggleFilter,
                        controller: controller,
                        onDelete: deletion == null
                            ? null
                            : controller.deleteEvent,
                        onReflection: onReflection,
                        onMeeting: onMeeting,
                        onPanicNote: onPanicNote,
                        onPractice: onPractice,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    ),
  );
  store.stream.add(periods ?? [sample()]);
  await tester.pumpAndSettle();
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await store.stream.close();
  });
  return (store: store, controller: controller, capture: capture);
}

class _TimelineFixture extends StatefulWidget {
  const _TimelineFixture({
    required this.controller,
    required this.initialLayout,
    required this.builder,
  });
  final HistoryController controller;
  final HistoryListLayout initialLayout;
  final Widget Function(
    HistoryListLayout,
    List<HistoryEvent>,
    HistoryTimelineRows,
  )
  builder;
  @override
  State<_TimelineFixture> createState() => _TimelineFixtureState();
}

class _TimelineFixtureState extends State<_TimelineFixture> {
  late HistoryListLayout layout = widget.initialLayout;
  List<HistoryEvent>? _events;
  HistoryTimelineRows? _rows;

  void select(HistoryListLayout value) => setState(() => layout = value);

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.controller,
    builder: (context, _) {
      final period = widget.controller.selected;
      if (period == null) return const SizedBox.shrink();
      final events = widget.controller.visibleEvents(period);
      if (!identical(events, _events)) {
        _events = events;
        _rows = HistoryTimelineRows(events);
      }
      return widget.builder(layout, events, _rows!);
    },
  );
}

Future<void> choose(WidgetTester tester, String layout) async {
  final fixture = find.byType(_TimelineFixture);
  if (fixture.evaluate().isEmpty) {
    expect(layout, 'Hónapmutató');
    expect(find.byTooltip('Lista elrendezése'), findsNothing);
    return;
  }
  tester
      .state<_TimelineFixtureState>(fixture)
      .select(
        HistoryListLayout.values.singleWhere((value) => value.label == layout),
      );
  await tester.pumpAndSettle();
}

HistoryPeriod longPeriod() => HistoryPeriod(
  id: 1,
  start: DateTime(2024),
  createdAt: DateTime.utc(2024),
  closedAt: DateTime.utc(2026),
  notes: [
    for (var day = 0; day < 731; day++)
      HistoryNote(
        day + 1,
        day.isEven
            ? 'note-${DateTime(2024, 1, day + 1).year}-${DateTime(2024, 1, day + 1).month}-${DateTime(2024, 1, day + 1).day}'
            : 'Hosszabb szöveges bejegyzés, amely két sorba törik, és változó magasságú kártyát eredményez. $day',
        DateTime(2024, 1, day + 1, 12).toUtc(),
      ),
  ],
  reflections: [
    for (var i = 0; i < 300; i++)
      HistoryReflection(10000 + i, DateTime(2024), 'Aznap $i'),
  ],
);

Finder tiles() => find.byWidgetPredicate(
  (w) => w.runtimeType.toString() == 'HistoryEventTile',
  skipOffstage: false,
);
Finder timelineScroll() => find
    .descendant(
      of: find.byKey(const ValueKey('history-timeline-monthBand')),
      matching: find.byType(Scrollable),
    )
    .first;
Future<void> selectYear(WidgetTester tester, int year) async {
  await tester.tap(find.byKey(const ValueKey('history-index-year')));
  await tester.pumpAndSettle();
  await tester.tap(
    find.ancestor(
      of: find.text('$year').last,
      matching: find.byType(PopupMenuItem<int>),
    ),
  );
  await tester.pumpAndSettle();
}

String currentMonth(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('history-current-month')),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  testWidgets(
    'C index keeps twelve equal month slots and ignores absent targets above the safe area',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await mount(
          tester,
          bottom: 48,
          periods: [
            HistoryPeriod(
              id: 8,
              start: DateTime(2025, 12, 1),
              createdAt: DateTime.utc(2025, 12, 1),
              closedAt: DateTime.utc(2025, 12, 20),
              notes: [
                HistoryNote(81, 'Decemberi jegyzet', DateTime.utc(2025, 12, 4)),
              ],
            ),
          ],
        );
        await choose(tester, 'Hónapmutató');
        final cells = <Rect>[];
        for (var month = 1; month <= 12; month++) {
          final finder = find.byKey(ValueKey('history-index-2025-$month'));
          expect(finder, findsOneWidget);
          final node = tester.getSemantics(finder);
          expect(node.label, contains('2025.'));
          expect(
            node.getSemanticsData().hasAction(ui.SemanticsAction.tap),
            month == 12,
          );
          cells.add(tester.getRect(finder));
        }
        expect(cells.last.bottom, lessThanOrEqualTo(892 - 48));
        expect(
          cells.map((r) => r.height).reduce((a, b) => a > b ? a : b) -
              cells.map((r) => r.height).reduce((a, b) => a < b ? a : b),
          lessThan(1),
        );
        expect(
          tester.getSize(find.byType(HistoryMonthIndex)).width,
          lessThan(48),
        );
        await tester.tap(
          find.byKey(const ValueKey('history-index-2025-1')),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        expect(currentMonth(tester), '2025. december');
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('history-index-2025-12'))),
        );
        await gesture.moveTo(
          tester.getCenter(find.byKey(const ValueKey('history-index-2025-1'))),
        );
        await gesture.up();
        await tester.pumpAndSettle();
        expect(currentMonth(tester), '2025. december');
        expect(find.text('J'), findsNWidgets(3));
        expect(find.text('Á'), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'closed chapter forwards four exact owners but never edits generated start',
    (tester) async {
      final opened = <String>[];
      final f = await mount(
        tester,
        periods: [
          HistoryPeriod(
            id: 9,
            start: DateTime(2025),
            createdAt: DateTime.utc(2025),
            closedAt: DateTime.utc(2025, 2),
            notes: [
              HistoryNote(51, 'Pánik tartalom', DateTime.utc(2025, 1, 2)),
            ],
            reflections: [
              HistoryReflection(52, DateTime(2025, 1, 3), 'Reflexió tartalom'),
            ],
            practices: [
              HistoryPractice(
                53,
                DateTime(2025, 1, 4),
                'Gyakorlat tartalom',
                cardText: 'Mentett gyakorlat',
                answer: 'applied',
              ),
            ],
            meetings: [
              HistoryMeeting(
                54,
                DateTime(2025, 1, 5),
                'Emlék tartalom',
                memoryId: 7,
              ),
            ],
          ),
        ],
        onPanicNote: (id) => opened.add('panic:$id'),
        onReflection: (id) => opened.add('reflection:$id'),
        onPractice: (id) => opened.add('practice:$id'),
        onMeeting: (occurrence, memory) =>
            opened.add('meeting:$occurrence:$memory'),
      );
      for (final item in [
        (HistoryEventType.note, 'Pánikjegyzet'),
        (HistoryEventType.reflection, 'Napi reflexió'),
        (HistoryEventType.practice, 'Gyakorlat'),
        (HistoryEventType.meeting, 'Gyűlés'),
      ]) {
        f.controller.toggleFilter(item.$1);
        await tester.pumpAndSettle();
        await tester.tap(find.text(item.$2).last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Szerkesztés'));
        await tester.pumpAndSettle();
        expect(f.controller.selectedId, 9);
        expect(f.controller.filter, item.$1);
        f.controller.toggleFilter(item.$1);
        await tester.pumpAndSettle();
      }
      expect(opened, [
        'panic:51',
        'reflection:52',
        'practice:53',
        'meeting:54:7',
      ]);
      await tester.tap(find.text('Kezdet'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Szerkesztés'), findsNothing);
    },
  );

  testWidgets(
    'statistics keep full labels in a horizontal row and clear a collapsed filter',
    (tester) async {
      await loadWritingVisualFonts(tester);
      final f = await mount(tester, size: const Size(320, 640), scale: 1.5);
      expect(find.text('Az utam pillanatai'), findsNothing);
      await tester.ensureVisible(find.text('Számokban'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Számokban'));
      await tester.pumpAndSettle();
      final metrics = find.byKey(const Key('history-metrics-scroll'));
      expect(
        tester.widget<SingleChildScrollView>(metrics).scrollDirection,
        Axis.horizontal,
      );
      for (final label in ['Napi reflexió', 'Pánikjegyzet']) {
        final text = tester.widget<Text>(
          find.descendant(of: metrics, matching: find.text(label)),
        );
        expect(text.maxLines, 1);
        expect(text.softWrap, isFalse);
        expect(text.overflow, isNull);
      }
      await tester.ensureVisible(metrics);
      await tester.pumpAndSettle();
      await tester.drag(metrics, const Offset(-1000, 0));
      await tester.pumpAndSettle();
      expect(
        find
            .descendant(of: metrics, matching: find.text('Gyakorlat'))
            .hitTestable(),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Számokban'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Számokban'));
      await tester.pumpAndSettle();
      f.controller.toggleFilter(HistoryEventType.note);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Szűrés törlése'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Szűrés törlése'));
      await tester.pumpAndSettle();
      expect(f.controller.filter, isNull);
    },
  );

  testWidgets('custom reflection titles appear in every layout and detail', (
    tester,
  ) async {
    final period = HistoryPeriod(
      id: 1,
      start: DateTime(2025, 1, 14),
      createdAt: DateTime.utc(2025, 1, 14),
      closedAt: null,
      notes: [],
      reflections: [
        HistoryReflection(
          1,
          DateTime(2025, 1, 14),
          'Megőrzött törzs',
          title: '  Egyéni cím  ',
        ),
        HistoryReflection(
          2,
          DateTime(2025, 1, 15),
          'Régi reflexió törzse',
          title: '   ',
        ),
      ],
    );
    await mount(
      tester,
      periods: [period],
      standaloneLayout: HistoryListLayout.original,
    );
    for (final layout in [null, 'Hónapsáv', 'Dátumgerinc', 'Hónapmutató']) {
      if (layout != null) await choose(tester, layout);
      expect(find.text('Egyéni cím'), findsOneWidget, reason: '$layout');
      expect(find.text('Napi reflexió'), findsOneWidget, reason: '$layout');
    }
    await tester.tap(find.text('Egyéni cím'));
    await tester.pumpAndSettle();
    expect(find.text('Egyéni cím'), findsNWidgets(2));
    expect(find.text('Megőrzött törzs'), findsWidgets);
    await tester.tap(find.text('Bezárás'));
    await tester.pumpAndSettle();
    await mount(tester, periods: [period]);
    await tester.tap(find.byTooltip('Naptár'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(HistoryCalendar), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(find.text('Egyéni cím'), findsOneWidget);
  });

  testWidgets(
    'the page keeps month index active across calendar filters and periods',
    (tester) async {
      final f = await mount(
        tester,
        periods: [sample(), sample(id: 2, active: true)],
      );
      expect(find.byTooltip('Lista elrendezése'), findsNothing);
      expect(
        find.byKey(const ValueKey('history-timeline-monthIndex')),
        findsOneWidget,
      );
      await tester.tap(find.bySemanticsLabel('Pánikjegyzet szűrése').first);
      await tester.pumpAndSettle();
      expect(f.controller.filter, HistoryEventType.note);
      await tester.tap(find.text('Számokban'));
      await tester.pumpAndSettle();
      expect(find.text('Idővonalam számokban: 3 esemény'), findsOneWidget);
      await tester.tap(find.text('Számokban'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Naptár'));
      await tester.pumpAndSettle();
      expect(find.byType(HistoryCalendar), findsOneWidget);
      await tester.tap(find.byTooltip('Idővonal'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('history-timeline-monthIndex')),
        findsOneWidget,
      );
      await tester.drag(
        find.byKey(const Key('history-pager')),
        const Offset(330, 0),
      );
      await tester.pumpAndSettle();
      expect(f.controller.selectedId, 1);
      expect(f.controller.filter, HistoryEventType.note);
      expect(
        find.byKey(const ValueKey('history-timeline-monthIndex')),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Szűrés törlése'));
      await tester.pumpAndSettle();
      expect(find.text('Kezdet'), findsOneWidget);
    },
  );
  testWidgets(
    'A pins and replaces month while B prints the date spine once per day',
    (tester) async {
      await mount(
        tester,
        periods: [sample(longTail: true)],
        standaloneLayout: HistoryListLayout.monthBand,
      );
      await choose(tester, 'Hónapsáv');
      final current = find.byKey(const ValueKey('history-current-month'));
      final y = tester.getTopLeft(current).dy;
      expect(currentMonth(tester), '2025. január');
      expect(find.text('január 14. · kedd'), findsOneWidget);
      expect(find.text('Ma jólesett egy rövid séta.'), findsOneWidget);
      expect(find.text('Eszembe jutott, kit hívhatok fel.'), findsOneWidget);
      await tester.timedDrag(
        timelineScroll(),
        const Offset(0, -900),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(current).dy, y);
      expect(currentMonth(tester), isNot('2025. január'));
      await choose(tester, 'Dátumgerinc');
      expect(find.text('14'), findsOneWidget);
      expect(find.text('január 14. · kedd'), findsNothing);
      expect(find.text('Ma jólesett egy rövid séta.'), findsOneWidget);
      expect(find.text('Eszembe jutott, kit hívhatok fel.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'C jumps by real row index across years with lazy same-day cards and refreshed filters',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final f = await mount(
        tester,
        periods: [longPeriod()],
        standaloneLayout: HistoryListLayout.monthIndex,
      );
      Object? index;
      expect(f.controller.visibleEvents(f.controller.selected!).length, 1033);
      for (final name in ['Hónapsáv', 'Dátumgerinc', 'Hónapmutató']) {
        await choose(tester, name);
        final currentIndex = tester
            .widget<HistoryTimeline>(find.byType(HistoryTimeline))
            .rows;
        index ??= currentIndex;
        expect(identical(currentIndex, index), isTrue);
        debugPrint(
          'T3 $name: ${tiles().evaluate().length}/1033 event tiles mounted including cache',
        );
        expect(tiles().evaluate().length, inInclusiveRange(1, 35));
        expect(find.text('Aznap 299'), findsNothing);
        expect(
          find.byKey(const ValueKey('history-event-note-701')),
          findsNothing,
        );
      }
      await selectYear(tester, 2025);
      expect(currentMonth(tester), '2025. január');
      final december = find.byKey(const ValueKey('history-index-2025-12'));
      final node = tester.getSemantics(december);
      expect(node.label, contains('2025. december'));
      node.owner!.performAction(node.id, ui.SemanticsAction.tap);
      await tester.pumpAndSettle();
      expect(currentMonth(tester), '2025. december');
      final dec = DateTime(2025, 12, 1).difference(DateTime(2024)).inDays + 1;
      expect(find.byKey(ValueKey('history-event-note-$dec')), findsOneWidget);
      expect(tiles().evaluate().length, lessThan(35));
      debugPrint(
        'T3 December jump: ${tiles().evaluate().length}/1033 event tiles mounted including cache',
      );
      expect(
        tester.widgetList(tiles()).map((widget) => widget.key).toSet().length,
        tiles().evaluate().length,
      );
      await tester.tap(find.byKey(const ValueKey('history-index-2025-1')));
      await tester.pumpAndSettle();
      expect(currentMonth(tester), '2025. január');
      final january = find.byKey(const ValueKey('history-index-2025-1'));
      final start = tester.getCenter(january);
      final end = tester.getCenter(december);
      final gesture = await tester.startGesture(start);
      await gesture.moveTo(end);
      await tester.pumpAndSettle();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(currentMonth(tester), '2025. december');
      // Normal native scrolling must update the index without an index gesture.
      await tester.timedDrag(
        find.byKey(const ValueKey('history-timeline-monthIndex')),
        const Offset(0, 420),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(currentMonth(tester), '2025. november');
      final november = tester.getSemantics(
        find.byKey(const ValueKey('history-index-2025-11')),
      );
      expect(november.flagsCollection.isSelected, ui.Tristate.isTrue);
      f.controller.toggleFilter(HistoryEventType.reflection);
      await tester.pumpAndSettle();
      expect(currentMonth(tester), '2024. január');
      expect(find.byKey(const ValueKey('history-index-2025-12')), findsNothing);
      expect(find.byKey(const ValueKey('history-index-year')), findsOneWidget);
      expect(tiles().evaluate().length, lessThan(35));
      // A data revision invalidates every old month target.
      f.store.stream.add([sample()]);
      await tester.pumpAndSettle();
      expect(currentMonth(tester), '2025. január');
      expect(find.byKey(const ValueKey('history-index-2024-1')), findsNothing);
      expect(
        find.byKey(const ValueKey('history-index-2025-2')),
        findsOneWidget,
      );
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('history-index-2025-2')))
            .getSemanticsData()
            .hasAction(ui.SemanticsAction.tap),
        isFalse,
      );
      f.controller.toggleFilter(HistoryEventType.sponsor);
      await tester.pumpAndSettle();
      expect(
        find.text('Ebben a nézetben nincs ilyen esemény.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('history-current-month')), findsNothing);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  testWidgets(
    'all layouts retain the shared detail edit meeting and delete actions',
    (tester) async {
      final deletion = DeletionFixture();
      final reflections = <int>[];
      final meetings = <int>[];
      final f = await mount(
        tester,
        standaloneLayout: HistoryListLayout.original,
        deletion: deletion,
        onReflection: reflections.add,
        onMeeting: (occurrence, memory) => meetings.add(occurrence),
      );
      for (final name in [
        'Eredeti',
        'Hónapsáv',
        'Dátumgerinc',
        'Hónapmutató',
      ]) {
        await choose(tester, name);
        await tester.tap(find.text('Ma jólesett egy rövid séta.'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Szerkesztés'));
        await tester.pumpAndSettle();
        expect(reflections.last, 1);
        // Restricting the same controller filter exposes a meeting in every layout.
        final c = f.controller;
        c.toggleFilter(HistoryEventType.meeting);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Közös gyűlés'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Szerkesztés'));
        await tester.pumpAndSettle();
        expect(meetings.last, 7);
        await tester.tap(find.text('Közös gyűlés'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Bejegyzés menüje').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Törlés'));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('A részvétel visszavonódik'),
          findsOneWidget,
        );
        await tester.tap(find.text('Törlés').last);
        await tester.pumpAndSettle();
        expect(deletion.events.last.meetingOccurrenceId, 7);
        c.toggleFilter(HistoryEventType.meeting);
        await tester.pumpAndSettle();
      }
      expect(reflections, [1, 1, 1, 1]);
      expect(meetings, [7, 7, 7, 7]);
      expect(deletion.events.length, 4);
    },
  );

  testWidgets('a short final year remains selected at the physical endpoint', (
    tester,
  ) async {
    await mount(tester);
    await choose(tester, 'Hónapmutató');
    await selectYear(tester, 2026);
    expect(currentMonth(tester), '2026. január');
    expect(find.byKey(const ValueKey('history-index-2026-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'C December and narrow expanded many-month evidence preserves the active layout',
    (tester) async {
      final onError = FlutterError.onError!;
      FlutterError.onError = (details) {
        debugPrint(details.toString());
        onError(details);
      };
      addTearDown(() => FlutterError.onError = onError);
      final destination = Platform.environment['HAJNAL_LAYOUT_CAPTURE_DIR'];
      // Geometry always uses the app fonts; artifact writing remains optional.
      await loadWritingVisualFonts(tester);
      for (final narrow in [false, true]) {
        final f = await mount(
          tester,
          size: narrow ? const Size(320, 640) : const Size(412, 892),
          scale: narrow ? 1.5 : 1,
          bottom: narrow ? 48 : 24,
          deletion: DeletionFixture(),
          periods: narrow
              ? [longPeriod()]
              : [
                  HistoryPeriod(
                    id: 8,
                    start: DateTime(2025, 12, 1),
                    createdAt: DateTime.utc(2025, 12, 1),
                    closedAt: DateTime.utc(2025, 12, 20),
                    notes: [
                      HistoryNote(
                        81,
                        'Egy decemberi gondolat.\nMásodik forrássor.',
                        DateTime.utc(2025, 12, 4),
                        title: 'Decemberi saját cím',
                      ),
                    ],
                    reflections: [
                      HistoryReflection(
                        82,
                        DateTime(2025, 12, 8),
                        'Ma jólesett egy rövid séta.',
                      ),
                    ],
                  ),
                ],
        );
        if (narrow) {
          await tester.tap(find.text('Számokban'));
          await tester.pumpAndSettle();
        }
        for (final name in ['Hónapmutató']) {
          await choose(tester, name);
          expect(
            tester.takeException(),
            isNull,
            reason: '$name narrow=$narrow',
          );
          expect(find.byTooltip('Lista elrendezése'), findsNothing);
          if (narrow) {
            await tester.ensureVisible(tiles().first);
            await tester.pumpAndSettle();
            expect(
              find
                  .descendant(of: tiles(), matching: find.byType(Icon))
                  .hitTestable(),
              findsWidgets,
            );
            expect(
              find
                  .descendant(of: tiles(), matching: find.byType(Text))
                  .hitTestable(),
              findsWidgets,
            );
            expect(tester.takeException(), isNull);
            if (name == 'Hónapmutató') {
              final year = find.byKey(const ValueKey('history-index-year'));
              expect(year.hitTestable(), findsOneWidget);
              expect(tester.getSize(year).height, greaterThanOrEqualTo(48));
              await tester.tap(year);
              await tester.pumpAndSettle();
              final item = find.widgetWithText(PopupMenuItem<int>, '2026');
              expect(item.hitTestable(), findsOneWidget);
              expect(tester.getSize(item).width, greaterThanOrEqualTo(48));
              await tester.tap(item);
              await tester.pumpAndSettle();
              expect(currentMonth(tester), '2026. január');
              final viewport = find.byKey(const Key('history-positioned-list'));
              final position = tester
                  .state<ScrollableState>(
                    find
                        .descendant(
                          of: viewport,
                          matching: find.byType(Scrollable),
                        )
                        .first,
                  )
                  .position;
              expect(position.pixels, closeTo(position.maxScrollExtent, .1));
              expect(
                tester.getRect(tiles().last).bottom,
                lessThanOrEqualTo(tester.getRect(viewport).bottom),
              );
              await selectYear(tester, 2025);
              expect(currentMonth(tester), '2025. január');
              expect(tester.takeException(), isNull);
            }
          }
          if (name == 'Hónapmutató') {
            expect(
              find.byKey(const ValueKey('history-index-2025-12')),
              findsOneWidget,
            );
            expect(
              tester
                  .getRect(find.byKey(const ValueKey('history-index-2025-12')))
                  .bottom,
              lessThanOrEqualTo((narrow ? 640 : 892) - (narrow ? 48 : 24)),
            );
            if (narrow) {
              final metrics = find.byKey(const Key('history-metrics-scroll'));
              await tester.ensureVisible(metrics);
              await tester.pumpAndSettle();
              await tester.drag(metrics, const Offset(-1000, 0));
              await tester.pumpAndSettle();
              expect(
                find
                    .descendant(of: metrics, matching: find.text('Gyakorlat'))
                    .hitTestable(),
                findsOneWidget,
              );
              await tester.drag(metrics, const Offset(1000, 0));
              await tester.pumpAndSettle();
            }
          }
          if (destination != null && name == 'Hónapmutató') {
            await tester.runAsync(
              () => precacheImage(
                const AssetImage(historyArtwork),
                tester.element(find.byType(HistoryPage)),
              ),
            );
            await tester.pumpAndSettle();
            Future<void> capture(String name) async {
              final boundary =
                  f.capture.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              await tester.runAsync(() async {
                final image = await boundary.toImage(pixelRatio: 1);
                final bytes = (await image.toByteData(
                  format: ui.ImageByteFormat.png,
                ))!;
                await Directory(destination).create(recursive: true);
                await File(
                  '$destination/$name.png',
                ).writeAsBytes(bytes.buffer.asUint8List());
                image.dispose();
              });
            }

            await capture(
              narrow ? 'C-many-months-narrow-expanded' : 'C-december',
            );
            if (!narrow) {
              await tester.tap(find.byTooltip('Naptár'));
              await tester.pumpAndSettle();
              await tester.tap(
                find.byKey(const ValueKey('history-day-2025-12-4')),
              );
              await tester.pumpAndSettle();
              expect(find.text('Decemberi saját cím'), findsOneWidget);
              expect(tester.takeException(), isNull);
              await capture('calendar-december');
            }
          }
        }
      }
    },
  );
}
