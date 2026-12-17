import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/app/hajnal_app.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';
import '../dashboard/dashboard_layout_test.dart' show Store, Picker;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/presentation/practice_manager.dart';

class MemoryPracticeStore implements PracticeStore {
  final events = StreamController<List<PracticeCard>>.broadcast(sync: true);
  final cards = <PracticeCard>[];
  int next = 1;
  void emit() => events.add(List.unmodifiable(cards));
  @override
  Stream<List<PracticeCard>> watch() => events.stream;
  PracticeCard copy(
    PracticeCard c, {
    String? status,
    String? text,
    String? title,
  }) => PracticeCard(
    id: c.id,
    text: text ?? c.text,
    status: status ?? c.status,
    title: title ?? c.title,
    createdAt: c.createdAt,
    updatedAt: c.updatedAt,
  );
  @override
  Future<void> add(PracticeContent content, {required bool activate}) async {
    if (activate) {
      for (var i = 0; i < cards.length; i++) {
        if (cards[i].status == 'active') {
          cards[i] = copy(cards[i], status: 'paused');
        }
      }
    }
    cards.add(
      PracticeCard(
        id: next++,
        text: content.text,
        title: content.title,
        status: activate ? 'active' : 'paused',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      ),
    );
    emit();
  }

  @override
  Future<void> saveChanges(int id, PracticeContent content) async {
    final i = cards.indexWhere((c) => c.id == id);
    if (i < 0) throw StateError('Missing card');
    cards[i] = copy(cards[i], text: content.text, title: content.title);
    emit();
  }

  @override
  Future<void> activate(int id) async {
    for (var i = 0; i < cards.length; i++) {
      cards[i] = copy(
        cards[i],
        status: cards[i].id == id ? 'active' : 'paused',
      );
    }
    emit();
  }

  @override
  Future<void> pause(int id) async {
    final i = cards.indexWhere((c) => c.id == id);
    if (i < 0) throw StateError('Missing card');
    cards[i] = copy(cards[i], status: 'paused');
    emit();
  }

  @override
  Future<void> renameTitle(int id, String title) async {
    final i = cards.indexWhere((c) => c.id == id);
    if (i < 0) throw StateError('Missing card');
    cards[i] = copy(cards[i], title: title);
    emit();
  }

  @override
  Future<void> remove(int id) async {
    cards.removeWhere((c) => c.id == id);
    emit();
  }
}

void main() {
  testWidgets('dashboard practice remains reachable with extreme text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(220, 320);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final recovery = Store();
    final bootstrap = BootstrapController(recovery, DateTime.now);
    final store = MemoryPracticeStore();
    final practice = PracticeController(store);
    await store.add(const PracticeContent(text: 'Egy kártya'), activate: true);
    await tester.pumpWidget(
      HajnalApp(controller: bootstrap, picker: Picker(), practice: practice),
    );
    recovery.stream.add(ActiveRecovery(1, DateTime(2024)));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('summary-card')),
      const Offset(0, -80),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('dashboard-practice')));
    await tester.pumpAndSettle();
    final practiceCard = find.byKey(const Key('dashboard-practice'));
    final viewport = find
        .ancestor(
          of: practiceCard,
          matching: find.byType(SingleChildScrollView),
        )
        .first;
    final visible = tester
        .getRect(practiceCard)
        .intersect(tester.getRect(viewport))
        .intersect(Rect.fromLTWH(0, 0, 220, 320 - 48));
    expect(visible.width, greaterThan(0));
    expect(visible.height, greaterThan(0));
    await tester.tapAt(visible.center);
    await tester.pumpAndSettle();
    expect(find.text('Ezt szeretném gyakorolni'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    bootstrap.dispose();
    practice.dispose();
    await recovery.stream.close();
    await store.events.close();
  });
  testWidgets('small viewport and large text keep practice controls usable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = MemoryPracticeStore();
    final controller = PracticeController(store);
    await store.add(
      const PracticeContent(text: 'Egy hosszabb személyes mondat a kártyámon.'),
      activate: true,
    );
    await store.add(
      const PracticeContent(text: 'Másik elmentett kártya'),
      activate: false,
    );
    await store.add(
      const PracticeContent(text: 'Harmadik elmentett kártya'),
      activate: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => PracticeManager(controller: controller),
              ),
              child: const Text('Kártyák'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Kártyák'));
    await tester.pumpAndSettle();
    expect(find.text('Új kártya hozzáadása'), findsOneWidget);
    await tester.ensureVisible(find.text('Új kártya hozzáadása'));
    await tester.tap(find.text('Új kártya hozzáadása'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Segíts elindulni'));
    await tester.tap(find.text('Segíts elindulni'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Másik kérdés'));
    await tester.tap(find.byTooltip('Másik kérdés'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    await store.events.close();
  });
  testWidgets('dashboard and manager observe the same active card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final recovery = Store();
    final bootstrap = BootstrapController(recovery, DateTime.now);
    final store = MemoryPracticeStore();
    final practice = PracticeController(store);
    await store.add(
      const PracticeContent(text: 'Első szöveg', title: 'Első cím'),
      activate: true,
    );
    await store.add(
      const PracticeContent(text: 'Második szöveg'),
      activate: false,
    );
    await tester.pumpWidget(
      HajnalApp(controller: bootstrap, picker: Picker(), practice: practice),
    );
    recovery.stream.add(ActiveRecovery(1, DateTime(2024)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('summary-card')));
    await tester.pumpAndSettle();
    expect(find.text('Első cím'), findsOneWidget);
    final quote = tester.widget<Text>(
      find.byKey(const Key('dashboard-practice-text')),
    );
    expect(quote.data, '„Első szöveg”');
    expect(quote.maxLines, isNull);
    expect(quote.style?.fontWeight, FontWeight.normal);
    expect(quote.style?.fontStyle, FontStyle.italic);
    await tester.tap(find.byKey(const Key('dashboard-practice')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Második szöveg aktiválása'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bezárás'));
    await tester.pumpAndSettle();
    expect(find.text('„Második szöveg”'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    bootstrap.dispose();
    practice.dispose();
    await recovery.stream.close();
    await store.events.close();
  });
  testWidgets(
    'manager keeps stable rows, explicit activation, shared menu and required titles',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = MemoryPracticeStore();
      final controller = PracticeController(store);
      await store.add(
        const PracticeContent(text: 'Régi névtelen'),
        activate: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => PracticeManager(controller: controller),
                ),
                child: const Text('Amit gyakorlok'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Amit gyakorlok'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('practice-card-1')), findsOneWidget);
      await tester.tap(find.byKey(const Key('practice-active-preview')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('practice-card-1')));
      await tester.pumpAndSettle();
      expect(find.text('Kártya szerkesztése'), findsNothing);
      expect(controller.active?.id, 1);
      await tester.tap(find.text('Új kártya hozzáadása'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('practice-title')), findsOneWidget);
      expect(find.text('Cím (opcionális)'), findsNothing);
      expect(find.text('Kártya törlése'), findsNothing);
      await tester.enterText(
        find.byKey(const Key('practice-text')),
        'Saját mondatom',
      );
      await tester.enterText(find.byKey(const Key('practice-title')), '   ');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Most ezt választom'),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const Key('practice-title')),
        '  Első cím  ',
      );
      await tester.tap(find.text('Segíts elindulni'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Másik kérdés'));
      await tester.pump();
      expect(find.text('Saját mondatom'), findsOneWidget);
      await tester.ensureVisible(find.text('Mentés későbbre'));
      await tester.tap(find.text('Mentés későbbre'));
      await tester.pumpAndSettle();
      expect(controller.active?.id, 1);
      expect(store.cards.last.title, 'Első cím');
      final before = tester.getTopLeft(
        find.byKey(const ValueKey('practice-card-2')),
      );
      await tester.tap(find.byKey(const ValueKey('practice-card-2')));
      await tester.pumpAndSettle();
      expect(controller.active?.id, 1);
      expect(find.text('Kártya szerkesztése'), findsNothing);
      await tester.tap(find.byTooltip('Első cím aktiválása'));
      await tester.pumpAndSettle();
      expect(controller.active?.id, 2);
      expect(find.byKey(const ValueKey('practice-card-1')), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('practice-card-2'))),
        before,
      );
      await tester.tap(find.byTooltip('Első cím szüneteltetése'));
      await tester.pumpAndSettle();
      expect(controller.active, isNull);
      await tester.tap(find.byTooltip('Első cím műveletei'));
      await tester.pumpAndSettle();
      expect(find.byType(PopupMenuDivider), findsOneWidget);
      await tester.tap(find.text('Átnevezés'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('practice-rename-input')),
        '   ',
      );
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Mentés'))
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const Key('practice-rename-input')),
        '  Új cím  ',
      );
      await tester.pump();
      await tester.tap(find.text('Mentés'));
      await tester.pumpAndSettle();
      expect(store.cards.last.title, 'Új cím');
      expect(store.cards.last.text, 'Saját mondatom');
      expect(controller.active, isNull);
      await tester.tap(find.byTooltip('Új cím műveletei'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Szerkesztés'));
      await tester.pumpAndSettle();
      expect(find.text('Kártya szerkesztése'), findsOneWidget);
      expect(find.text('Kártya törlése'), findsNothing);
      await tester.enterText(find.byKey(const Key('practice-title')), '   ');
      await tester.pump();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Mentés'))
            .onPressed,
        isNull,
      );
      await tester.enterText(find.byKey(const Key('practice-title')), 'Új cím');
      await tester.enterText(
        find.byKey(const Key('practice-text')),
        'Átírt szöveg',
      );
      await tester.tap(find.text('Mentés'));
      await tester.pumpAndSettle();
      expect(store.cards.last.text, 'Átírt szöveg');
      expect(store.cards.last.status, 'paused');
      await tester.tap(find.byTooltip('Új cím műveletei'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Törlés'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mégse'));
      await tester.pumpAndSettle();
      expect(store.cards, hasLength(2));
      await tester.tap(find.byTooltip('Új cím műveletei'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Törlés'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Törlés'));
      await tester.pumpAndSettle();
      expect(store.cards.single.title, isNull);
      expect(store.cards.single.label, 'Régi névtelen');
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await store.events.close();
    },
  );
}
