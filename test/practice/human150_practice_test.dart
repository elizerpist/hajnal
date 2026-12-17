import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/artwork/practice_artwork.dart';
import 'package:hajnal/core/editor/presentation/starter_question_row.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/presentation/practice_editor.dart';
import 'package:hajnal/features/practice/presentation/practice_manager.dart';
import 'package:hajnal/features/practice/presentation/practice_snapshot_surface.dart';
import 'practice_widget_test.dart' show MemoryPracticeStore;

class _RecordingStore extends MemoryPracticeStore {
  PracticeContent? saved;
  int? savedId;
  @override
  Future<void> saveChanges(int id, PracticeContent content) async {
    savedId = id;
    saved = content;
  }
}

void main() {
  testWidgets('starter centers a single line and wraps left on a narrow row', (
    tester,
  ) async {
    var next = 0;
    var hide = 0;
    Future<void> render(String text, double width) => tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: StarterQuestionRow(
                text: text,
                icon: const Icon(Icons.lightbulb_outline, size: 20),
                onNext: () => next++,
                onHide: () => hide++,
              ),
            ),
          ),
        ),
      ),
    );
    await render('Rövid kérdés?', 380);
    expect(
      tester.getCenter(find.text('Rövid kérdés?')).dy,
      tester.getCenter(find.byTooltip('Másik kérdés')).dy,
    );
    await tester.tap(find.byTooltip('Másik kérdés'));
    await tester.tap(find.byTooltip('Kérdés elrejtése'));
    expect(next, 1);
    expect(hide, 1);
    await render('Mi fontos neked ebben a helyzetben?', 280);
    expect(
      tester
          .widget<Text>(find.text('Mi fontos neked ebben a helyzetben?'))
          .textAlign,
      TextAlign.left,
    );
    expect(
      tester.getSize(find.text('Mi fontos neked ebben a helyzetben?')).height,
      greaterThan(25),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('practice starter never changes draft, motif or saved identity', (
    tester,
  ) async {
    final store = _RecordingStore();
    final controller = PracticeController(store);
    final card = PracticeCard(
      id: 37,
      title: 'Saját cím',
      text: 'Saját szöveg',
      promptKind: 'Iránytű',
      status: 'paused',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );
    var backed = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Scaffold(
          body: PracticeEditor(
            controller: controller,
            card: card,
            onBack: () => backed++,
          ),
        ),
      ),
    );
    final title = tester.widget<TextField>(
      find.byKey(const Key('practice-title')),
    );
    expect(title.decoration?.labelText, isNull);
    expect(title.decoration?.border, InputBorder.none);
    expect(find.text('Segíts elindulni'), findsOneWidget);
    final motif = find.byKey(const Key('practice-editor-motif'));
    final motifImage = tester.widget<Image>(motif).image;
    expect(
      (motifImage as AssetImage).assetName,
      PracticeArtwork.forId(card.id).image,
    );
    const questions = [
      'Mit vettél észre magadon?',
      'Mi fontos neked ebben a helyzetben?',
      'Milyen kérdést vinnél ma magaddal?',
      'Mit próbálnál ki legközelebb?',
    ];
    await tester.tap(find.text('Segíts elindulni'));
    await tester.pump();
    for (var i = 0; i < questions.length; i++) {
      expect(find.text(questions[i]), findsOneWidget);
      for (final other in questions.where((q) => q != questions[i])) {
        expect(find.text(other), findsNothing);
      }
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('practice-title')))
            .controller!
            .text,
        card.title,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('practice-text')))
            .controller!
            .text,
        card.text,
      );
      expect(tester.widget<Image>(motif).image, motifImage);
      await tester.tap(find.byTooltip('Másik kérdés'));
      await tester.pump();
    }
    for (final category in ['Felismerés', 'Iránytű', 'Kérdés', 'Apró lépés']) {
      expect(find.text(category), findsNothing);
    }
    await tester.tap(find.byTooltip('Kérdés elrejtése'));
    await tester.pump();
    expect(find.text('Segíts elindulni'), findsOneWidget);
    expect(find.byType(StarterQuestionRow), findsNothing);
    await tester.ensureVisible(find.text('Mentés'));
    await tester.tap(find.text('Mentés'));
    await tester.pump();
    expect(store.savedId, card.id);
    expect(store.saved?.title, card.title);
    expect(store.saved?.text, card.text);
    expect(store.saved?.promptKind, card.promptKind);
    expect(backed, 1);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    await store.events.close();
  });

  testWidgets(
    'practice title required and narrow keyboard keeps save reachable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = MemoryPracticeStore();
      final controller = PracticeController(store);
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: Center(
              child: PracticeEditor(controller: controller, onBack: () {}),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Segíts elindulni'));
      await tester.pump();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('practice-text')))
            .controller!
            .text,
        isEmpty,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('practice-title')))
            .controller!
            .text,
        isEmpty,
      );
      await tester.tap(find.byTooltip('Kérdés elrejtése'));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('practice-text')),
        'Tartalom',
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
      await tester.enterText(find.byKey(const Key('practice-title')), 'Cím');
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump();
      await tester.ensureVisible(find.text('Segíts elindulni'));
      await tester.tap(find.text('Segíts elindulni'));
      await tester.pump();
      await tester.ensureVisible(find.text('Mentés későbbre'));
      await tester.tap(find.text('Mentés későbbre'));
      await tester.pumpAndSettle();
      expect(store.cards.single.title, 'Cím');
      expect(store.cards.single.text, 'Tartalom');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await store.events.close();
    },
  );

  testWidgets(
    'active preview keeps its height and shows actual ellipsized text',
    (tester) async {
      final store = MemoryPracticeStore();
      final controller = PracticeController(store);
      await store.add(
        const PracticeContent(title: 'Cím', text: 'Tényleges szöveg'),
        activate: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(body: PracticeManager(controller: controller)),
        ),
      );
      await tester.pump();
      final preview = find.byKey(const Key('practice-active-preview'));
      final initial = tester.getSize(preview).height;
      expect(initial, 90);
      final excerpt = find.descendant(
        of: preview,
        matching: find.byKey(const Key('practice-active-excerpt')),
      );
      expect(tester.widget<Text>(excerpt).data, 'Tényleges szöveg');
      expect(tester.widget<Text>(excerpt).overflow, TextOverflow.ellipsis);
      expect(tester.widget<Text>(excerpt).maxLines, 1);
      await store.saveChanges(
        1,
        PracticeContent(
          title: List.filled(50, 'Hosszú cím').join(' '),
          text: List.filled(50, 'Hosszú szöveg').join(' '),
        ),
      );
      await tester.pump();
      expect(tester.getSize(preview).height, initial);
      expect(find.byKey(const ValueKey('practice-card-1')), findsOneWidget);
      expect(
        find.byTooltip('${controller.active!.label} szüneteltetése'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      await store.events.close();
    },
  );

  testWidgets('short snapshot text has no unnecessary scroll extent', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 350,
              height: 220,
              child: PracticeSnapshotSurface(
                cardId: null,
                title: 'Cím',
                text: 'Rövid mondat.',
                scrollText: true,
              ),
            ),
          ),
        ),
      ),
    );
    final scroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(PracticeSnapshotSurface),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scroll.position.maxScrollExtent, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'only snapshot text scrolls vertically and horizontal pager stays free',
    (tester) async {
      var page = 0;
      final title = List.filled(30, 'Hosszú gyakorlatcím').join(' ');
      final text =
          '${List.generate(40, (i) => 'Gyakorlat sora $i').join('\n')}\nUtolsó sor';
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 350,
                height: 220,
                child: PageView(
                  onPageChanged: (value) => page = value,
                  children: [
                    PracticeSnapshotSurface(
                      cardId: 1,
                      title: title,
                      text: text,
                      scrollText: true,
                    ),
                    const Text('Következő oldal'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final titleY = tester.getTopLeft(find.text(title)).dy;
      expect(tester.widget<Text>(find.text(title)).maxLines, 2);
      final bodyScroll = find.descendant(
        of: find.byType(PracticeSnapshotSurface),
        matching: find.byType(SingleChildScrollView),
      );
      await tester.drag(bodyScroll, const Offset(0, -1800));
      await tester.pumpAndSettle();
      final scroll = tester.state<ScrollableState>(
        find.descendant(of: bodyScroll, matching: find.byType(Scrollable)),
      );
      expect(scroll.position.extentAfter, 0);
      expect(tester.getTopLeft(find.text(title)).dy, titleY);
      expect(page, 0);
      await tester.drag(bodyScroll, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(page, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
