import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:hajnal/core/artwork/artwork_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_deletion.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/history/presentation/history_page.dart';

class HistoryFixture implements HistoryStore {
  final events = StreamController<List<HistoryPeriod>>.broadcast(sync: true);
  @override
  Stream<List<HistoryPeriod>> watch() => events.stream;
}

class DeletionFixture implements HistoryDeletion {
  final events = <HistoryEvent>[];
  final periods = <int>[];
  bool fail = false;
  @override
  Future<void> deleteEvent(HistoryEvent event) async {
    if (fail) throw StateError('test');
    events.add(event);
  }

  @override
  Future<void> deletePeriod(int periodId) async {
    if (fail) throw StateError('test');
    periods.add(periodId);
  }
}

Future<void> openPeriodDeletion(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Időszak menüje'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Törlés'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('capture sponsor history event and its detail when requested', (
    tester,
  ) async {
    final destination =
        Platform.environment['HAJNAL_SPONSOR_HISTORY_CAPTURE_DIR'];
    if (destination == null) return;
    await tester.runAsync(() async {
      final text = FontLoader('Roboto')
        ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await text.load();
      await icons.load();
    });
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final history = HistoryFixture();
    final controller = HistoryController(
      history,
      () => DateTime(2024, 1, 8),
      deletion: DeletionFixture(),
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
          home: HistoryPage(controller: controller),
        ),
      ),
    );
    history.events.add([
      HistoryPeriod(
        id: 1,
        start: DateTime(2024),
        createdAt: DateTime.utc(2024),
        closedAt: null,
        notes: const [],
        sponsorTopics: [
          HistorySponsorTopic(
            42,
            DateTime.utc(2024, 1, 5),
            'A türelem gyakorlása',
            'Egy nap egyszerre.',
          ),
        ],
      ),
    ]);
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(historyArtwork),
        tester.element(find.byType(HistoryPage)),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> shot(String name) async {
      final boundary =
          capture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 1);
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await Directory(destination).create(recursive: true);
        await File(
          '$destination/$name.png',
        ).writeAsBytes(bytes.buffer.asUint8List());
        image.dispose();
      });
    }

    await tester.tap(find.text('Számokban'));
    await tester.pumpAndSettle();
    await shot('sponsor-timeline');
    await tester.tap(find.text('A türelem gyakorlása'));
    await tester.pumpAndSettle();
    await shot('sponsor-timeline-detail');
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await history.events.close();
  });
  testWidgets(
    'capture closed chapter trash and event deletion confirmation when requested',
    (tester) async {
      final destination =
          Platform.environment['HAJNAL_HISTORY_DELETION_CAPTURE_DIR'];
      if (destination == null) return;
      await tester.runAsync(() async {
        final text = FontLoader('Roboto')
          ..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'));
        final icons = FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        await text.load();
        await icons.load();
      });
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final history = HistoryFixture();
      final controller = HistoryController(
        history,
        () => DateTime(2024, 3),
        deletion: DeletionFixture(),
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
            home: HistoryPage(controller: controller),
          ),
        ),
      );
      history.events.add([
        HistoryPeriod(
          id: 1,
          start: DateTime(2024),
          createdAt: DateTime.utc(2024),
          closedAt: DateTime.utc(2024, 2),
          notes: [
            HistoryNote(5, 'Egyedi pánikjegyzet', DateTime.utc(2024, 1, 2)),
          ],
          reflections: [
            HistoryReflection(4, DateTime(2024, 1, 3), 'Napi reflexió'),
          ],
          meetings: [HistoryMeeting(7, DateTime(2024, 1, 4), 'Gyűlés')],
        ),
      ]);
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => precacheImage(
          const AssetImage(historyArtwork),
          tester.element(find.byType(HistoryPage)),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> shot(String name) async {
        final boundary =
            capture.currentContext!.findRenderObject()!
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

      await tester.tap(find.text('Számokban'));
      await tester.pumpAndSettle();
      final card = tester.getRect(find.byKey(const Key('history-period-card')));
      final trash = tester.getRect(find.byTooltip('Időszak menüje'));
      expect(trash.right, greaterThan(card.right - 30));
      expect(trash.top, lessThan(card.top + 24));
      expect(trash.width, greaterThanOrEqualTo(48));
      await shot('closed-chapter-expanded');
      await tester.tap(find.text('Egyedi pánikjegyzet'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bejegyzés menüje').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Törlés'));
      await tester.pumpAndSettle();
      await shot('event-deletion-confirmation');
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await history.events.close();
    },
  );
  testWidgets(
    'event and closed-period deletion require confirmation and permit retry',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final history = HistoryFixture();
      final deletion = DeletionFixture();
      final controller = HistoryController(
        history,
        DateTime.now,
        deletion: deletion,
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('hu'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('hu')],
          theme: hajnalTheme(),
          home: HistoryPage(controller: controller),
        ),
      );
      history.events.add([
        HistoryPeriod(
          id: 1,
          start: DateTime(2024),
          createdAt: DateTime.utc(2024),
          closedAt: DateTime.utc(2024, 2),
          notes: [HistoryNote(5, 'Egyedi jegyzet', DateTime.utc(2024, 1, 2))],
        ),
      ]);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Időszak menüje'), findsOneWidget);
      await tester.tap(find.text('Egyedi jegyzet'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Bejegyzés menüje').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Törlés'));
      await tester.pumpAndSettle();
      expect(find.text('Pánikjegyzet törlése?'), findsOneWidget);
      await tester.tap(find.text('Mégse'));
      await tester.pumpAndSettle();
      expect(deletion.events, isEmpty);
      await tester.tap(find.byTooltip('Bejegyzés menüje').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Törlés'));
      await tester.pumpAndSettle();
      deletion.fail = true;
      await tester.tap(find.text('Törlés').last);
      await tester.pumpAndSettle();
      expect(find.text('A törlés nem sikerült. Próbáld újra.'), findsOneWidget);
      deletion.fail = false;
      await tester.tap(find.text('Törlés').last);
      await tester.pumpAndSettle();
      expect(deletion.events.single.noteId, 5);
      await tester.tap(find.text('Számokban'));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byTooltip('Időszak menüje')).width,
        greaterThanOrEqualTo(48),
      );
      await openPeriodDeletion(tester);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('Gyakorlat'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Mégse'));
      await tester.pumpAndSettle();
      expect(deletion.periods, isEmpty);
      await openPeriodDeletion(tester);
      await tester.tap(find.widgetWithText(TextButton, 'Időszak törlése'));
      await tester.pumpAndSettle();
      expect(deletion.periods, [1]);
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await history.events.close();
    },
  );
  testWidgets('closed chapter controls fit a narrow screen at enlarged text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final history = HistoryFixture();
    final controller = HistoryController(
      history,
      DateTime.now,
      deletion: DeletionFixture(),
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('hu'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('hu')],
        theme: hajnalTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: HistoryPage(controller: controller),
      ),
    );
    history.events.add([
      HistoryPeriod(
        id: 1,
        start: DateTime(2024),
        createdAt: DateTime.utc(2024),
        closedAt: DateTime.utc(2024, 2),
        notes: const [],
      ),
    ]);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Számokban'));
    await tester.tap(find.text('Számokban'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Időszak menüje'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Időszak menüje'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await history.events.close();
  });
  testWidgets('meeting event opens the stable occurrence', (tester) async {
    final history = HistoryFixture();
    final controller = HistoryController(history, DateTime.now);
    (int, int)? opened;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('hu'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('hu')],
        theme: hajnalTheme(),
        home: HistoryPage(
          controller: controller,
          onMeeting: (occurrence, memory) => opened = (occurrence, memory),
        ),
      ),
    );
    history.events.add([
      HistoryPeriod(
        id: 1,
        start: DateTime(2024),
        createdAt: DateTime.utc(2024),
        closedAt: DateTime.utc(2024, 2),
        notes: const [],
        meetings: [
          HistoryMeeting(42, DateTime(2024, 1, 2), 'Esti alkalom', memoryId: 7),
        ],
      ),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Esti alkalom'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Szerkesztés'));
    await tester.pumpAndSettle();
    expect(opened, (42, 7));
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await history.events.close();
  });
  testWidgets('sponsor topic exposes its takeaway and confirms deletion', (
    tester,
  ) async {
    final history = HistoryFixture();
    final deletion = DeletionFixture();
    final controller = HistoryController(
      history,
      DateTime.now,
      deletion: deletion,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('hu'),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('hu')],
        theme: hajnalTheme(),
        home: HistoryPage(controller: controller),
      ),
    );
    history.events.add([
      HistoryPeriod(
        id: 1,
        start: DateTime(2024),
        createdAt: DateTime.utc(2024),
        closedAt: null,
        notes: const [],
        sponsorTopics: [
          HistorySponsorTopic(
            42,
            DateTime.utc(2024, 1, 2),
            'Türelem',
            'Egy nap egyszerre',
          ),
        ],
      ),
    ]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Türelem'));
    await tester.pumpAndSettle();
    expect(find.text('Egy nap egyszerre', findRichText: true), findsOneWidget);
    await tester.tap(find.byTooltip('Bejegyzés menüje').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Törlés'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mégse'));
    await tester.pumpAndSettle();
    expect(deletion.events, isEmpty);
    await tester.tap(find.byTooltip('Bejegyzés menüje').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Törlés'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Törlés').last);
    await tester.pumpAndSettle();
    expect(deletion.events.single.sponsorTopicId, 42);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
    await history.events.close();
  });
}
