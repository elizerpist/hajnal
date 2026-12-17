import 'dart:io';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/database/history_scroll_fixture.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_deletion_coordinator.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/data/history_deletion_repository.dart';
import 'package:hajnal/features/history/data/history_repository.dart';
import 'package:hajnal/features/history/presentation/history_event_reader.dart';
import 'package:hajnal/features/history/presentation/history_event_tile.dart';
import 'package:hajnal/features/history/presentation/history_page.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/data/panic_repository.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import '../panic/panic_flow_test.dart' show FakeDialer, FakeRestart;
import 'history_visual_fixture.dart';
import 'history_widget_test.dart' show waitForHistory;

void main() {
  for (final calendar in [false, true]) {
    for (final fixture in [false, true]) {
      testWidgets(
        'exact ${fixture ? 'seeded negative' : 'real closed'} owners from ${calendar ? 'calendar' : 'month index'} page menus',
        (tester) async {
          tester.view.physicalSize = const Size(412, 892);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          late Directory directory;
          late HajnalDatabase db;
          late HistoryController controller;
          late PanicController panic;
          late List<Map<String, dynamic>> unrelatedReflections, unrelatedNotes;
          // Record the UI intent, then create its real SQLite work in runAsync.
          Future<void> Function()? editing;
          final now = DateTime(2026, 12, 17);
          final selectedId = fixture ? HistoryScrollFixture.periodId : 101;
          await tester.runAsync(() async {
            directory = await Directory.systemTemp.createTemp(
              'hajnal-post148-',
            );
            db = HajnalDatabase(
              NativeDatabase(File('${directory.path}/history.sqlite')),
            );
            await HistoryScrollFixture.install(db, directory);
            await db
                .into(db.recoveryPeriods)
                .insert(
                  RecoveryPeriodsCompanion.insert(
                    id: const drift.Value(101),
                    startLocalDate: '2024-01-01',
                    createdAtUtc: DateTime.utc(2024),
                    closedAtUtc: drift.Value(DateTime.utc(2024, 12, 31)),
                  ),
                );
            await db
                .into(db.recoveryPeriods)
                .insert(
                  RecoveryPeriodsCompanion.insert(
                    id: const drift.Value(102),
                    startLocalDate: '2026-01-01',
                    createdAtUtc: DateTime.utc(2026),
                  ),
                );
            await db
                .into(db.dailyReflections)
                .insert(
                  DailyReflectionsCompanion.insert(
                    id: const drift.Value(201),
                    periodId: 101,
                    localDate: '2024-01-01',
                    body: const drift.Value('Eredeti reflexió'),
                    completed: const drift.Value(true),
                    practiceSnapshot: const drift.Value(
                      '{"title":"Régi kártya","text":"Megőrzött snapshot"}',
                    ),
                  ),
                );
            await db
                .into(db.survivalNotes)
                .insert(
                  SurvivalNotesCompanion.insert(
                    id: const drift.Value(202),
                    periodId: const drift.Value(101),
                    createdAtUtc: DateTime.utc(2024),
                    localDate: const drift.Value('2024-01-01'),
                    body: 'Eredeti pánik',
                  ),
                );
            await db
                .into(db.survivalSessions)
                .insert(
                  const SurvivalSessionsCompanion(
                    id: drift.Value(77),
                    payload: drift.Value('{"untouched":"private session"}'),
                  ),
                );
            unrelatedReflections = (await db.select(db.dailyReflections).get())
                .where((r) => r.periodId != selectedId)
                .map((r) => r.toJson())
                .toList();
            unrelatedNotes = (await db.select(db.survivalNotes).get())
                .where((n) => n.periodId != selectedId)
                .map((n) => n.toJson())
                .toList();
            final store = HistoryRepository(db, includeScrollFixture: true);
            final deletion = HistoryDeletionCoordinator(
              HistoryDeletionRepository(
                db,
                resolveDueMemoriesForPeriod: (_) async {},
                deleteDiscussedForPeriod: (_) async {},
              ),
              stopAudio: () async {},
              cleanupAudio: () async {},
              revokeAttendance: (_) async {},
              deleteSponsorTopic: (_) async {},
            );
            controller = HistoryController(
              store,
              () => now,
              renaming: store,
              periodRenaming: store,
              deletion: deletion,
            );
            await waitForHistory(controller, () => !controller.loading);
            controller.select(selectedId);
            panic = PanicController(
              PanicRepository(db),
              RestartRecovery(FakeRestart(), () => now),
              FakeDialer(),
              () => 102,
              () => now,
              v2Store: PanicRepository(db, variant: SurvivalVariant.v2),
            );
          });
          await tester.pumpWidget(
            historyVisualFrame(
              HistoryPage(
                controller: controller,
                onReflection: (id) {
                  editing = () async {
                    final editor = ReflectionController(
                      ReflectionRepository(db, PracticeRepository(db)),
                    );
                    await editor.openById(id);
                    expect(editor.error, isNull);
                    expect(editor.entry!.id, id);
                    expect(editor.entry!.periodId, selectedId);
                    editor.update(
                      editor.entry!.copyWith(text: 'Javított eredeti reflexió'),
                    );
                    expect(await editor.saveWriting(), isTrue);
                    await editor.close();
                    editor.dispose();
                  };
                },
                onPanicNote: (id) {
                  editing = () async {
                    final editor = (await panic.openSavedNote(id))!;
                    expect(editor.editingNote, isTrue);
                    expect(editor.session!.savedNoteId, id);
                    editor.setNote('Javított eredeti pánik');
                    expect(await editor.flush(), isTrue);
                    await editor.close();
                    editor.dispose();
                  };
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          final originalPeriods = await tester.runAsync(
            () => db.select(db.recoveryPeriods).get(),
          );
          if (fixture) expect(find.text('LEZÁRT TESZTIDŐSZAK'), findsOneWidget);
          expect(find.byTooltip('Lista elrendezése'), findsNothing);
          await tester.tap(
            find.byTooltip('Időszak menüje').hitTestable().first,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Átnevezés'));
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const Key('history-rename-input')),
            'Pontos $selectedId',
          );
          await tester.tap(find.text('Mentés'));
          await tester.runAsync(
            () => waitForHistory(
              controller,
              () => controller.selected!.name == 'Pontos $selectedId',
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Pontos $selectedId'), findsOneWidget);
          expect(controller.selectedId, selectedId);
          if (calendar) {
            await tester.tap(find.byTooltip('Naptár'));
            await tester.pumpAndSettle();
          }
          {
            final start = find.byWidgetPredicate(
              (w) =>
                  w is HistoryEventTile &&
                  w.event.type == HistoryEventType.start,
            );
            await tester.ensureVisible(start);
            await tester.pumpAndSettle();
            expect(
              find.descendant(
                of: start,
                matching: find.byTooltip('Bejegyzés menüje'),
              ),
              findsNothing,
            );
            await tester.tap(
              find.descendant(of: start, matching: find.text('Kezdet')),
            );
            await tester.pumpAndSettle();
            expect(
              find.widgetWithText(FilledButton, 'Szerkesztés'),
              findsNothing,
            );
            expect(
              find.descendant(
                of: find.byType(HistoryEventReader),
                matching: find.byTooltip('Bejegyzés menüje'),
              ),
              findsNothing,
            );
            await tester.tap(find.text('Bezárás'));
            await tester.pumpAndSettle();
          }
          for (final type in [
            HistoryEventType.reflection,
            HistoryEventType.note,
          ]) {
            controller.toggleFilter(type);
            await tester.pumpAndSettle();
            var tiles = find.byWidgetPredicate(
              (w) => w is HistoryEventTile && w.event.type == type,
            );
            if (calendar && fixture) {
              final event = controller
                  .visibleEvents(controller.selected!)
                  .first;
              // Browse within the existing calendar via its month picker, then select that stored day.
              final month = event.date;
              final header = find.byKey(const Key('history-calendar-month'));
              await tester.ensureVisible(header);
              await tester.pumpAndSettle();
              await tester.tap(header);
              await tester.pumpAndSettle();
              final monthName = MaterialLocalizations.of(tester.element(header))
                  .formatMonthYear(DateTime(2000, month.month))
                  .replaceAll('2000. ', '');
              await tester.tap(
                find.descendant(
                  of: find.byKey(const Key('history-calendar-selection-panel')),
                  matching: find.text(monthName),
                ),
              );
              await tester.pumpAndSettle();
              await tester.tap(
                find.byKey(
                  ValueKey(
                    'history-day-${month.year}-${month.month}-${month.day}',
                  ),
                ),
              );
              await tester.pumpAndSettle();
              tiles = find.byWidgetPredicate(
                (w) => w is HistoryEventTile && w.event.type == type,
              );
            }
            final tile = tiles.first;
            await tester.ensureVisible(tile);
            await tester.pumpAndSettle();
            final event = tester.widget<HistoryEventTile>(tile).event;
            expect(event.periodId, selectedId);
            final id = event.reflectionId ?? event.noteId!;
            final before = await tester.runAsync(
              () async => type == HistoryEventType.reflection
                  ? (await (db.select(
                      db.dailyReflections,
                    )..where((r) => r.id.equals(id))).getSingle()).toJson()
                  : (await (db.select(
                      db.survivalNotes,
                    )..where((n) => n.id.equals(id))).getSingle()).toJson(),
            );
            final menu = find.descendant(
              of: tile,
              matching: find.byTooltip('Bejegyzés menüje'),
            );
            await tester.tap(menu);
            await tester.pumpAndSettle();
            expect(find.text('Szerkesztés'), findsOneWidget);
            await tester.tap(find.text('Átnevezés'));
            await tester.pumpAndSettle();
            await tester.enterText(
              find.byKey(const Key('history-rename-input')),
              'Esemény $id',
            );
            await tester.tap(find.text('Mentés'));
            await tester.runAsync(
              () => waitForHistory(
                controller,
                () => controller.findEvent(event)?.title == 'Esemény $id',
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Esemény $id'));
            await tester.pumpAndSettle();
            expect(find.byType(HistoryEventReader), findsOneWidget);
            editing = null;
            await tester.tap(find.widgetWithText(FilledButton, 'Szerkesztés'));
            await tester.pumpAndSettle();
            expect(editing, isNotNull);
            await tester.runAsync(
              () => editing!().timeout(const Duration(seconds: 20)),
            );
            await tester.pumpAndSettle();
            // Menu edit uses the same original-owner path as the reader button.
            await tester.tap(
              find.descendant(
                of: tiles.first,
                matching: find.byTooltip('Bejegyzés menüje'),
              ),
            );
            await tester.pumpAndSettle();
            editing = null;
            await tester.tap(find.text('Szerkesztés'));
            await tester.pumpAndSettle();
            expect(editing, isNotNull);
            await tester.runAsync(
              () => editing!().timeout(const Duration(seconds: 20)),
            );
            await tester.pumpAndSettle();
            final after = await tester.runAsync(
              () async => type == HistoryEventType.reflection
                  ? (await (db.select(
                      db.dailyReflections,
                    )..where((r) => r.id.equals(id))).getSingle()).toJson()
                  : (await (db.select(
                      db.survivalNotes,
                    )..where((n) => n.id.equals(id))).getSingle()).toJson(),
            );
            for (final key
                in type == HistoryEventType.reflection
                    ? [
                        'id',
                        'periodId',
                        'localDate',
                        'practiceSnapshot',
                        'completed',
                      ]
                    : [
                        'id',
                        'periodId',
                        'localDate',
                        'createdAtUtc',
                        'published',
                      ]) {
              expect(after![key], before![key], reason: key);
            }
            await tester.tap(
              find.descendant(
                of: tiles.first,
                matching: find.byTooltip('Bejegyzés menüje'),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('Törlés'));
            await tester.pumpAndSettle();
            expect(
              controller.findEvent(event),
              isNotNull,
              reason: 'Opening confirmation must not delete.',
            );
            await tester.tap(find.widgetWithText(TextButton, 'Törlés'));
            await tester.runAsync(
              () => waitForHistory(
                controller,
                () => controller.findEvent(event) == null,
              ),
            );
            await tester.pumpAndSettle();
            controller.toggleFilter(type);
            await tester.pumpAndSettle();
          }
          await tester.runAsync(() async {
            final periods = await db.select(db.recoveryPeriods).get();
            for (final period in periods) {
              final original = originalPeriods!.singleWhere(
                (p) => p.id == period.id,
              );
              expect(
                (
                  period.id,
                  period.startLocalDate,
                  period.createdAtUtc,
                  period.closedAtUtc,
                ),
                (
                  original.id,
                  original.startLocalDate,
                  original.createdAtUtc,
                  original.closedAtUtc,
                ),
              );
            }
            expect(
              (await db.select(db.survivalSessions).getSingle()).payload,
              '{"untouched":"private session"}',
            );
            expect(
              (await db.select(db.dailyReflections).get())
                  .where((r) => r.periodId != selectedId)
                  .map((r) => r.toJson())
                  .toList(),
              unrelatedReflections,
            );
            expect(
              (await db.select(db.survivalNotes).get())
                  .where((n) => n.periodId != selectedId)
                  .map((n) => n.toJson())
                  .toList(),
              unrelatedNotes,
            );
          });
          // The persisted name is read after a physical SQLite close/reopen, not from widget memory.
          await tester.pumpWidget(const SizedBox());
          await tester.runAsync(() async {
            // Drift watch cancellation schedules a timer that must run before DB close.
            controller.dispose();
            await panic.close().timeout(const Duration(seconds: 20));
            panic.dispose();
            await db.close().timeout(const Duration(seconds: 20));
            db = HajnalDatabase(
              NativeDatabase(File('${directory.path}/history.sqlite')),
            );
            final reopened = await HistoryRepository(
              db,
              includeScrollFixture: true,
            ).watch().first.timeout(const Duration(seconds: 20));
            expect(
              reopened.singleWhere((p) => p.id == selectedId).name,
              'Pontos $selectedId',
            );
            expect(
              reopened
                  .singleWhere(
                    (p) =>
                        p.id == (fixture ? 101 : HistoryScrollFixture.periodId),
                  )
                  .name,
              isNull,
            );
            await db.close().timeout(const Duration(seconds: 20));
            await directory.delete(recursive: true);
          });
        },
        timeout: const Timeout(Duration(seconds: 90)),
      );
    }
  }
}
