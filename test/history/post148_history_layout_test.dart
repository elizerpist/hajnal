import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:hajnal/core/theme/history_visual.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/presentation/voice_memos.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/presentation/history_event_list.dart';
import 'package:hajnal/features/history/presentation/history_event_tile.dart';
import 'package:hajnal/features/history/presentation/history_page.dart';
import 'package:hajnal/features/history/presentation/history_timeline.dart';
import '../voice/voice_coordinator_test.dart' show FakeStore, FakePlatform;
import 'history_visual_fixture.dart';
import 'history_widget_test.dart' show HistoryFixture, chapter;

void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'stats animate both directions and move the list (reduced=$reduced)',
      (tester) async {
        tester.view.physicalSize = const Size(412, 892);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await loadHistoryVisualFonts(tester);
        final fixture = HistoryFixture();
        final controller = HistoryController(fixture, () => DateTime(2026));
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
        final card = find.byKey(const Key('history-period-card'));
        final size = reduced
            ? find
                  .ancestor(
                    of: card,
                    matching: find.byWidgetPredicate(
                      (w) => w is SizedBox && w.key is GlobalKey,
                    ),
                  )
                  .first
            : find
                  .ancestor(of: card, matching: find.byType(AnimatedSize))
                  .first;
        final collapsed = tester.getSize(size).height;
        final listTop = tester.getTopLeft(find.byType(HistoryTimeline)).dy;
        final menuRect = tester.getRect(find.byTooltip('Időszak menüje'));
        expect(menuRect.width, greaterThanOrEqualTo(HistoryVisual.eventTarget));
        expect(
          menuRect.height,
          greaterThanOrEqualTo(HistoryVisual.eventTarget),
        );
        expect(
          tester.getRect(find.text('Számokban')).right,
          lessThanOrEqualTo(menuRect.left),
        );
        await tester.tap(find.text('Számokban'));
        await tester.pump();
        if (!reduced) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.getSize(size).height, greaterThan(collapsed));
        }
        await tester.pumpAndSettle();
        final expanded = tester.getSize(size).height;
        expect(expanded, greaterThan(collapsed));
        expect(
          tester.getTopLeft(find.byType(HistoryTimeline)).dy,
          greaterThan(listTop),
        );
        await tester.tap(find.text('Számokban'));
        await tester.pump();
        if (!reduced) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            tester.getSize(size).height,
            inExclusiveRange(collapsed, expanded),
          );
        }
        await tester.pumpAndSettle();
        expect(tester.getSize(size).height, collapsed);
        await tester.tap(find.text('Számokban'));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.tap(find.text('Számokban'));
        await tester.pumpAndSettle();
        expect(tester.getSize(size).height, collapsed);
        expect(tester.takeException(), isNull);
        await captureHistoryFrame(tester, 'post148-history-header');
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
        await fixture.stream.close();
      },
    );
  }

  testWidgets(
    'short start reader uses content height; long reader stops at the actual card anchor',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await loadHistoryVisualFonts(tester);
      final fixture = HistoryFixture();
      final controller = HistoryController(fixture, () => DateTime(2025, 4, 5));
      await tester.pumpWidget(
        historyVisualFrame(HistoryPage(controller: controller)),
      );
      fixture.stream.add([
        chapter(
          1,
          notes: [
            HistoryNote(
              31,
              'Hosszú mentett mondat.\n' * 180,
              DateTime.utc(2025, 4, 2),
            ),
          ],
        ),
      ]);
      await tester.pumpAndSettle();
      final anchor = tester
          .getTopLeft(find.byKey(const Key('history-period-card')))
          .dy;
      await tester.tap(find.text('Kezdet'));
      await tester.pumpAndSettle();
      final short = tester.getSize(find.byType(BottomSheet)).height;
      expect(short, lessThan(tester.view.physicalSize.height / 2));
      expect(find.text('Bezárás').hitTestable(), findsOneWidget);
      await captureHistoryFrame(tester, 'post148-reader-short');
      await tester.tap(find.text('Bezárás'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pánikjegyzet'));
      await tester.pumpAndSettle();
      final sheet = tester.getRect(find.byType(BottomSheet));
      expect(
        tester
            .widget<BottomSheet>(find.byType(BottomSheet))
            .constraints!
            .maxHeight,
        tester.view.physicalSize.height - anchor,
      );
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      expect(editor.config.scrollable, isFalse);
      expect(editor.config.minHeight, isNull);
      expect(editor.config.maxHeight, isNull);
      expect(sheet.top, closeTo(anchor, 0.0001));
      expect(sheet.height, greaterThan(short));
      final text = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const Key('history-reader-scroll')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(text.maxScrollExtent, greaterThan(0));
      expect(find.text('Bezárás').hitTestable(), findsOneWidget);
      await captureHistoryFrame(tester, 'post148-reader-long');
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await fixture.stream.close();
    },
  );

  testWidgets('small anchored reader reserves text and buttons before audio', (
    tester,
  ) async {
    await loadHistoryVisualFonts(tester);
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fixture = HistoryFixture();
    final store = FakeStore();
    final voice = VoiceCoordinator(store, FakePlatform());
    for (var index = 0; index < 4; index++) {
      final id = '${index + 1}' * 32;
      store.ready[id] = VoiceMemo(
        id: id,
        owner: const VoiceOwner.panic(31),
        createdAt: DateTime(2025),
        duration: const Duration(seconds: 3),
        byteLength: 128,
      );
    }
    final controller = HistoryController(fixture, () => DateTime(2025, 4, 5));
    await tester.pumpWidget(
      historyVisualFrame(
        HistoryPage(controller: controller, voice: voice, onPanicNote: (_) {}),
        textScale: 1.6,
      ),
    );
    fixture.stream.add([
      chapter(
        1,
        notes: [
          HistoryNote(
            31,
            'Megőrzött mondat.\n' * 100,
            DateTime.utc(2025, 4, 2),
          ),
        ],
      ),
    ]);
    controller.toggleFilter(HistoryEventType.note);
    await tester.pumpAndSettle();
    final tile = find.byWidgetPredicate(
      (w) => w is HistoryEventTile && w.event.noteId == 31,
    );
    // The title can remain clipped at the short viewport's last row. Scroll the
    // real lazy list until its card body has a reachable tap point.
    await tester.drag(
      find.byKey(const Key('history-positioned-list')),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    final visible = tester
        .getRect(tile)
        .intersect(
          tester.getRect(find.byKey(const Key('history-positioned-list'))),
        );
    expect(visible.height, greaterThan(0));
    final openPoint = Offset(
      visible.left + visible.width / 2,
      visible.bottom - 4,
    );
    await tester.tapAt(openPoint);
    await tester.pumpAndSettle();
    final textHeight = tester
        .getSize(find.byKey(const Key('history-reader-scroll')))
        .height;
    final audioHeight = tester.getSize(find.byType(VoiceMemosPanel)).height;
    expect(textHeight, greaterThan(0));
    expect(textHeight, greaterThan(audioHeight));
    expect(find.text('Bezárás').hitTestable(), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Szerkesztés').hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    await fixture.stream.close();
    await tester.runAsync(voice.close);
  });

  for (final count in [0, 1, 3, 4]) {
    testWidgets(
      'reader $count audio rows keep separate scrolling and accessible actions',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await loadHistoryVisualFonts(tester);
        final store = FakeStore();
        final platform = FakePlatform();
        final voice = VoiceCoordinator(store, platform);
        for (var index = 0; index < count; index++) {
          final id = '${index + 1}' * 32;
          store.ready[id] = VoiceMemo(
            id: id,
            owner: const VoiceOwner.panic(31),
            createdAt: DateTime(2025),
            duration: const Duration(seconds: 3),
            byteLength: 128,
          );
        }
        await tester.pumpWidget(
          historyVisualFrame(
            HistoryEventList(
              events: [
                HistoryEvent(
                  HistoryEventType.note,
                  DateTime(2025),
                  'Mentett szöveg\n' * 100,
                  noteId: 31,
                ),
              ],
              voice: voice,
              onPanicNote: (_) {},
            ),
            textScale: 1.3,
          ),
        );
        await tester.tap(find.text('Pánikjegyzet'));
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(FilledButton, 'Szerkesztés').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Bezárás').hitTestable(), findsOneWidget);
        if (count == 0) {
          expect(find.byKey(const Key('voice-memo-card')), findsNothing);
        } else {
          final panel = find.byType(VoiceMemosPanel);
          final panelHeight = tester.getSize(panel).height;
          final cards = find.byKey(const Key('voice-memo-card'));
          if (count <= 3) {
            final natural = tester.getSize(cards.first).height + 8;
            expect(panelHeight, lessThanOrEqualTo(natural * count));
          } else {
            final viewport = find.byKey(
              const Key('voice-memos-bounded-viewport'),
            );
            final firstThree =
                tester.renderObject<RenderBox>(cards.at(0)).size.height +
                tester.renderObject<RenderBox>(cards.at(1)).size.height +
                tester.renderObject<RenderBox>(cards.at(2)).size.height +
                24;
            expect(
              tester.getSize(viewport).height,
              lessThanOrEqualTo(firstThree),
            );
            final scroll = tester
                .state<ScrollableState>(
                  find
                      .descendant(
                        of: find.byKey(const Key('voice-memos-scroll')),
                        matching: find.byType(Scrollable),
                      )
                      .first,
                )
                .position;
            expect(scroll.maxScrollExtent, greaterThan(0));
            await tester.drag(
              find.byKey(const Key('voice-memos-scroll')),
              const Offset(0, -180),
            );
            await tester.pumpAndSettle();
            await captureHistoryFrame(tester, 'post148-reader-four-audio');
          }
          await tester.tap(
            find.byTooltip('Hangmemó lejátszása').hitTestable().first,
          );
          await tester.pumpAndSettle();
          expect(platform.plays, 1);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(voice.close);
      },
    );
  }
}
