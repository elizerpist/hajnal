import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:hajnal/core/artwork/artwork_catalog.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/core/voice/presentation/voice_memos.dart';
import 'package:hajnal/features/meetings/application/meeting_store.dart';
import 'package:hajnal/features/meetings/application/meetings_controller.dart';
import 'package:hajnal/features/meetings/presentation/meeting_detail.dart';
import 'package:hajnal/features/meetings/presentation/meeting_form.dart';
import 'package:hajnal/features/meetings/presentation/meetings_page.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../voice/voice_coordinator_test.dart' show FakePlatform, FakeStore;

class _MeetingStore implements MeetingStore {
  _MeetingStore(this.item);
  MeetingOccurrence item;
  final updates = StreamController<MeetingOccurrence>.broadcast(sync: true);
  final attendanceWrites = <bool>[];
  final saved = <MeetingDraft>[];
  int memoryId = 42;

  MeetingOccurrence copy({
    bool? attended,
    int? memory,
    String? body,
    String? document,
  }) => MeetingOccurrence(
    meetingId: item.meetingId,
    meeting: item.meeting,
    day: item.day,
    startMinute: item.startMinute,
    endMinute: item.endMinute,
    id: item.id,
    attended: attended ?? item.attended,
    memoryId: memory ?? item.memoryId,
    periodId: item.periodId,
    body: body ?? item.body,
    bodyDocument: document ?? item.bodyDocument,
  );
  @override
  Stream<List<MeetingOccurrence>> watchRange(
    DateTime start,
    DateTime end,
  ) async* {
    yield [item];
    yield* updates.stream.map((v) => [v]);
  }

  @override
  Stream<MeetingOccurrence?> watchOccurrence(int id) async* {
    yield item;
    yield* updates.stream;
  }

  @override
  Future<MeetingOccurrence> getOccurrence(int id) async => item;
  @override
  Future<int> ensureOccurrence(int meetingId, DateTime day) async => item.id!;
  @override
  Future<void> setAttendance(int occurrenceId, bool attended) async {
    attendanceWrites.add(attended);
    item = copy(attended: attended);
    updates.add(item);
  }

  @override
  Future<int> ensureMemory(int occurrenceId) async {
    item = copy(memory: memoryId);
    return memoryId;
  }

  @override
  Future<int> saveMemory(
    int occurrenceId,
    String text,
    String? document, {
    required int expectedMemoryId,
  }) async {
    item = copy(body: text, document: document);
    updates.add(item);
    return expectedMemoryId;
  }

  @override
  Future<int> saveMeeting(MeetingDraft draft, {int? id}) async {
    saved.add(draft);
    return id ?? 1;
  }
}

class _VoiceStore extends FakeStore {
  VoiceOwner? watched;
  @override
  Stream<List<VoiceMemo>> watchOwner(VoiceOwner owner) {
    watched = owner;
    return Stream.value(const []);
  }
}

MeetingOccurrence _item(DateTime day) {
  final draft = MeetingDraft(
    name: 'Teszt gyűlés',
    startDay: day,
    startMinute: 600,
    endMinute: 660,
  );
  return MeetingOccurrence(
    id: 1,
    meetingId: 1,
    meeting: draft,
    day: day,
    startMinute: 600,
    endMinute: 660,
    periodId: 7,
  );
}

Widget _app(Widget child) => MaterialApp(
  theme: hajnalTheme(),
  locale: const Locale('hu'),
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  supportedLocales: const [Locale('hu')],
  home: child,
);

void _largeView(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUpAll(() => initializeDateFormatting('hu'));

  testWidgets('capture meetings reference states when requested', (
    tester,
  ) async {
    final destination = Platform.environment['HAJNAL_MEETINGS_CAPTURE_DIR'];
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
    final store = _MeetingStore(_item(DateTime(2026, 6, 12)));
    final c = MeetingsController(store, clock: () => DateTime(2026, 6, 12, 12));
    final boundaryKey = GlobalKey();
    final voice = VoiceCoordinator(_VoiceStore(), FakePlatform());
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: hajnalTheme(),
          locale: const Locale('hu'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('hu')],
          home: MeetingsPage(
            controller: c,
            voice: voice,
            openExternal: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(meetingsArtwork),
        tester.element(find.byType(MeetingsPage)),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> shot(String name) async {
      final boundary =
          boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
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

    await shot('meetings-calendar');
    await tester.tap(find.byTooltip('Lista mód'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Múltbeli (1)'));
    await tester.pumpAndSettle();
    await shot('meetings-list');
    await tester.ensureVisible(find.text('Teszt gyűlés'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teszt gyűlés'));
    await tester.pumpAndSettle();
    await shot('meetings-detail');
    await tester.ensureVisible(find.text('Szerkesztés'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Szerkesztés'));
    await tester.pumpAndSettle();
    expect(find.byType(MeetingForm), findsOneWidget);
    await shot('meetings-editor');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Emlék és hangmemók'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Emlék és hangmemók'));
    await tester.pumpAndSettle();
    expect(find.byType(HajnalEditor), findsOneWidget);
    expect(find.byType(VoiceMemosPanel), findsOneWidget);
    await tester.runAsync(
      () => precacheImage(
        const AssetImage(meetingMemoryArtwork),
        tester.element(find.byType(MeetingMemoryPage)),
      ),
    );
    await tester.pumpAndSettle();
    await shot('meetings-memory');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.runAsync(voice.close);
    c.dispose();
    await store.updates.close();
  });

  testWidgets(
    'calendar and list preserve selected month and day through detail',
    (tester) async {
      _largeView(tester);
      final now = DateTime(2026, 6, 15, 12);
      final store = _MeetingStore(_item(DateTime(2026, 6, 12)));
      final c = MeetingsController(store, clock: () => now);
      await tester.pumpWidget(
        _app(
          MeetingsPage(controller: c, voice: null, openExternal: (_) async {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(c.calendar, isTrue);
      await tester.tap(find.text('12').first);
      await tester.pumpAndSettle();
      expect(c.selected, DateTime(2026, 6, 12));
      await tester.tap(find.byTooltip('Lista mód'));
      await tester.pumpAndSettle();
      expect(find.text('Múltbeli (1)'), findsOneWidget);
      await tester.tap(find.text('Múltbeli (1)'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Teszt gyűlés'));
      await tester.tap(find.text('Teszt gyűlés'));
      await tester.pumpAndSettle();
      expect(find.byType(MeetingDetailPage), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Naptár mód'));
      await tester.pumpAndSettle();
      expect(c.selected, DateTime(2026, 6, 12));
      expect(c.month, DateTime(2026, 6));
      c.selectPast(true);
      c.movePastPage(1);
      c.selectPast(false);
      expect(c.pastPage, 0);
      await tester.pumpAndSettle();
      expect(find.text('1 gyűlés ezen a napon'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
      await store.updates.close();
    },
  );

  testWidgets('form rejects missing name and missing weekly days', (
    tester,
  ) async {
    _largeView(tester);
    await tester.pumpWidget(_app(MeetingForm(day: DateTime(2026, 6, 15))));
    await tester.ensureVisible(find.text('Mentés'));
    await tester.tap(find.text('Mentés'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Adj meg nevet'), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(TextField, 'Gyűlés neve'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Gyűlés neve'),
      'Név',
    );
    await tester.ensureVisible(find.text('Heti'));
    await tester.tap(find.text('Heti'));
    await tester.pumpAndSettle();
    final monday = find.widgetWithText(FilterChip, 'H');
    await tester.tap(monday);
    await tester.ensureVisible(find.text('Mentés'));
    await tester.tap(find.text('Mentés'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Adj meg nevet'), findsOneWidget);
    expect(find.byType(MeetingForm), findsOneWidget);
  });

  testWidgets('a future meeting cannot be marked attended', (tester) async {
    _largeView(tester);
    final store = _MeetingStore(_item(DateTime(2200, 6, 12)));
    await tester.pumpWidget(
      _app(
        MeetingDetailPage(
          store: store,
          occurrenceId: 1,
          voice: null,
          openExternal: (_) async {},
          onEdit: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = tester.widget<SegmentedButton<bool>>(
      find.byType(SegmentedButton<bool>),
    );
    expect(button.onSelectionChanged, isNull);
    expect(
      find.text('A jelenlét a gyűlés kezdete után jelölhető.'),
      findsOneWidget,
    );
    expect(store.attendanceWrites, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await store.updates.close();
  });

  testWidgets('form rejects an invalid time interval', (tester) async {
    _largeView(tester);
    final day = DateTime(2026, 6, 15);
    await tester.pumpWidget(
      _app(
        MeetingForm(
          day: day,
          initial: MeetingDraft(
            name: 'Név',
            startDay: day,
            startMinute: 600,
            endMinute: 600,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mentés'));
    await tester.pumpAndSettle();
    expect(find.textContaining('érvényes időpontot'), findsOneWidget);
    expect(find.byType(MeetingForm), findsOneWidget);
  });

  testWidgets(
    'attendance toggles both ways and meeting memory exposes shared editor and audio',
    (tester) async {
      _largeView(tester);
      final store = _MeetingStore(_item(DateTime(2020, 6, 12)));
      final voiceStore = _VoiceStore();
      final voice = VoiceCoordinator(voiceStore, FakePlatform());
      await tester.pumpWidget(
        _app(
          MeetingDetailPage(
            store: store,
            occurrenceId: 1,
            voice: voice,
            openExternal: (_) async {},
            onEdit: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ott voltam'));
      await tester.pumpAndSettle();
      expect(store.attendanceWrites, [true]);
      expect(
        tester
            .widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
            .selected,
        {true},
      );
      await tester.tap(find.text('Nem voltam ott'));
      await tester.pumpAndSettle();
      expect(store.attendanceWrites, [true, false]);
      expect(
        tester
            .widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>))
            .selected,
        {false},
      );
      await tester.ensureVisible(find.text('Emlék és hangmemók'));
      await tester.tap(find.text('Emlék és hangmemók'));
      await tester.pumpAndSettle();
      expect(find.byType(HajnalEditor), findsOneWidget);
      expect(find.byType(VoiceMemosPanel), findsOneWidget);
      expect(voiceStore.watched, const VoiceOwner.meeting(42));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.runAsync(voice.close);
      await store.updates.close();
    },
  );
}
