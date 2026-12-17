import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/presentation/voice_memos.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/presentation/history_event_list.dart';
import 'package:hajnal/features/history/presentation/history_event_reader.dart';
import '../voice/voice_coordinator_test.dart' show FakeStore, FakePlatform;
import 'history_visual_fixture.dart';

class _PlayedMemoPlatform extends FakePlatform {
  String? playedId;
  @override
  Future<void> play(String id, int session) async {
    playedId = id;
    await super.play(id, session);
  }
}

void main() {
  for (final width in [320.0, 412.0]) {
    for (final type in [
      HistoryEventType.reflection,
      HistoryEventType.practice,
      HistoryEventType.note,
    ]) {
      testWidgets(
        '$type width$width single tap reads without keyboard then edits exact saved ID',
        (tester) async {
          tester.view.physicalSize = Size(width, width == 320 ? 640 : 884);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await loadHistoryVisualFonts(tester);
          final event = HistoryEvent(
            type,
            DateTime(2025, 3, 5),
            'Mentett szöveg',
            title: 'Saját cím',
            reflectionId: type == HistoryEventType.reflection ? 21 : null,
            noteId: type == HistoryEventType.note ? 22 : null,
            practiceEntryId: type == HistoryEventType.practice ? 23 : null,
            cardTitle: type == HistoryEventType.practice
                ? 'Régi kártyanév'
                : null,
            cardText: type == HistoryEventType.practice
                ? 'Régi kártyatartalom'
                : null,
            practiceAnswer: type == HistoryEventType.practice
                ? 'applied'
                : null,
          );
          final edited = <String>[];
          await tester.pumpWidget(
            historyVisualFrame(
              HistoryEventList(
                events: [event],
                onReflection: (id) => edited.add('reflection:$id'),
                onPanicNote: (id) => edited.add('panic:$id'),
                onPractice: (id) => edited.add('practice:$id'),
              ),
              textScale: width == 320 ? 1.5 : 1,
            ),
          );
          await tester.tap(find.text('Saját cím'));
          await tester.pumpAndSettle();
          expect(find.byType(HistoryEventReader), findsOneWidget);
          expect(find.byType(TextField), findsNothing);
          for (final editor in tester.widgetList<quill.QuillEditor>(
            find.byType(quill.QuillEditor),
          )) {
            expect(editor.controller.readOnly, isTrue);
          }
          expect(tester.testTextInput.isVisible, isFalse);
          expect(edited, isEmpty);
          if (type == HistoryEventType.practice) {
            expect(find.text('Régi kártyanév'), findsOneWidget);
            expect(find.text('Régi kártyatartalom'), findsOneWidget);
            expect(find.text('Sikerült alkalmaznom'), findsOneWidget);
          }
          await captureHistoryFrame(
            tester,
            'reader-${type.name}-${width.toInt()}',
          );
          await tester.tap(find.text('Szerkesztés'));
          await tester.pumpAndSettle();
          expect(edited, [
            switch (type) {
              HistoryEventType.reflection => 'reflection:21',
              HistoryEventType.note => 'panic:22',
              _ => 'practice:23',
            },
          ]);
          expect(find.byType(HistoryEventReader), findsNothing);
        },
      );
    }
  }

  testWidgets(
    'empty text previews have a meaningful display fallback without changing the reader data',
    (tester) async {
      final reflection = HistoryEvent(
        HistoryEventType.reflection,
        DateTime(2025),
        '',
        reflectionId: 8,
      );
      final practice = HistoryEvent(
        HistoryEventType.practice,
        DateTime(2025),
        '',
        practiceEntryId: 9,
        practiceAnswer: 'not_applied',
      );
      await tester.pumpWidget(
        historyVisualFrame(HistoryEventList(events: [reflection, practice])),
      );
      expect(find.text('Nincs szöveges jegyzet'), findsOneWidget);
      expect(find.text('Ma nem alkalmaztam'), findsOneWidget);
      expect(reflection.detail, isEmpty);
      expect(practice.detail, isEmpty);
    },
  );

  testWidgets('event cards have only one title and one compact preview row', (
    tester,
  ) async {
    await tester.pumpWidget(
      historyVisualFrame(
        HistoryEventList(
          events: [
            HistoryEvent(
              HistoryEventType.start,
              DateTime(2025),
              'A tiszta időszak kezdete.',
            ),
            HistoryEvent(
              HistoryEventType.reflection,
              DateTime(2025),
              ' Első sor.\n\nMásodik\t sor. ',
              reflectionId: 2,
              title:
                  'Egy nagyon hosszú saját cím, amelynek egysorosnak kell maradnia',
            ),
          ],
          onRename: (_, _) async {},
          onDelete: (_) async {},
        ),
      ),
    );
    final preview = tester.widget<Text>(find.text('Első sor. Második sor.'));
    expect(preview.maxLines, 1);
    expect(preview.overflow, TextOverflow.ellipsis);
    final title = find.text(
      'Egy nagyon hosszú saját cím, amelynek egysorosnak kell maradnia',
    );
    expect(tester.widget<Text>(title).maxLines, 1);
    expect(
      tester.getRect(find.byTooltip('Bejegyzés menüje')).center.dy,
      closeTo(tester.getRect(title).center.dy, 8),
    );
    await tester.tap(find.byTooltip('Bejegyzés menüje'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryEventReader), findsNothing);
    expect(find.text('Átnevezés'), findsOneWidget);
    expect(find.text('Törlés'), findsOneWidget);
  });

  testWidgets(
    'rename uses a small input and whitespace restores the type title without editing',
    (tester) async {
      final renames = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: HistoryEventList(
              events: [
                HistoryEvent(
                  HistoryEventType.note,
                  DateTime(2025),
                  'Test',
                  noteId: 31,
                  title: 'Régi cím',
                ),
              ],
              onRename: (event, title) async =>
                  renames.add('${event.noteId}:$title'),
            ),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Bejegyzés menüje'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Átnevezés'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byType(quill.QuillEditor), findsNothing);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.tap(find.text('Mentés'));
      await tester.pumpAndSettle();
      expect(renames, ['31:   ']);
    },
  );

  testWidgets(
    'reader reuses playback panel with no recording, deletion or auto playback',
    (tester) async {
      final store = FakeStore();
      final platform = FakePlatform();
      final voice = VoiceCoordinator(store, platform);
      store.ready['a' * 32] = VoiceMemo(
        id: 'a' * 32,
        owner: const VoiceOwner.panic(31),
        createdAt: DateTime(2025),
        duration: const Duration(seconds: 2),
        byteLength: 128,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: HistoryEventList(
              events: [
                HistoryEvent(
                  HistoryEventType.note,
                  DateTime(2025),
                  'Test',
                  noteId: 31,
                ),
              ],
              voice: voice,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Pánikjegyzet'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<VoiceMemosPanel>(find.byType(VoiceMemosPanel)).voice,
        same(voice),
      );
      expect(platform.plays, 0);
      expect(platform.starts, 0);
      expect(find.text('Új felvétel'), findsNothing);
      expect(find.byTooltip('Hangmemó 1 menüje'), findsNothing);
      expect(find.byTooltip('Hangmemó 1 törlése'), findsNothing);
      await tester.tap(find.byTooltip('Hangmemó lejátszása'));
      await tester.pumpAndSettle();
      expect(platform.plays, 1);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(voice.close);
    },
  );

  for (final memoryId in [2, null]) {
    testWidgets(
      'meeting occurrence7 reads only memory$memoryId voice ownership',
      (tester) async {
        final store = FakeStore();
        final platform = _PlayedMemoPlatform();
        final voice = VoiceCoordinator(store, platform);
        for (final item in [
          (id: 'b' * 32, owner: 2, title: 'The exact memory'),
          (id: 'c' * 32, owner: 7, title: 'Different meeting memory'),
        ]) {
          store.ready[item.id] = VoiceMemo(
            id: item.id,
            owner: VoiceOwner.meeting(item.owner),
            createdAt: DateTime(2025),
            duration: const Duration(seconds: 2),
            byteLength: 128,
            displayTitle: item.title,
          );
        }
        final edited = <(int, int)>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: hajnalTheme(),
            home: Scaffold(
              body: HistoryEventList(
                events: [
                  HistoryEvent(
                    HistoryEventType.meeting,
                    DateTime(2025),
                    'Synthetic meeting',
                    meetingOccurrenceId: 7,
                    meetingMemoryId: memoryId,
                    note: memoryId == null ? '' : 'A synthetic memory note',
                  ),
                ],
                voice: voice,
                onMeeting: (occurrence, memory) =>
                    edited.add((occurrence, memory)),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Gyűlés'));
        await tester.pumpAndSettle();
        expect(platform.plays, 0);
        expect(platform.starts, 0);
        expect(find.text('Different meeting memory'), findsNothing);
        if (memoryId == null) {
          expect(find.byType(VoiceMemosPanel), findsNothing);
          expect(find.text('The exact memory'), findsNothing);
        } else {
          expect(find.text('Emlék'), findsOneWidget);
          expect(find.text('Gyakorlathoz fűzött jegyzet'), findsNothing);
          final panel = tester.widget<VoiceMemosPanel>(
            find.byType(VoiceMemosPanel),
          );
          expect(panel.voice, same(voice));
          expect(panel.owner, const VoiceOwner.meeting(2));
          expect(find.text('The exact memory'), findsOneWidget);
          await tester.tap(find.byTooltip('Hangmemó lejátszása'));
          await tester.pumpAndSettle();
          expect(platform.playedId, 'b' * 32);
        }
        final edit = find.widgetWithText(FilledButton, 'Szerkesztés');
        if (memoryId == null) {
          expect(edit, findsNothing);
          expect(edited, isEmpty);
        } else {
          await tester.tap(edit);
          await tester.pumpAndSettle();
          expect(edited, [(7, 2)]);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(voice.close);
      },
    );
  }
}
