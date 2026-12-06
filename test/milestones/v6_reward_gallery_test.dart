import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';

class _GalleryBundle extends CachingAssetBundle {
  final pending = {
    for (final item in vampireCastle.media) item.asset: Completer<ByteData>(),
  };

  @override
  Future<ByteData> load(String key) =>
      pending[key]?.future ?? rootBundle.load(key);
}

Future<void> _decode(WidgetTester tester) async {
  await tester.pumpAndSettle();
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<ByteData> _photo(WidgetTester tester) async => (await tester.runAsync(
  () => rootBundle.load(vampireCastle.media.first.asset),
))!;

Future<BuildContext> _mount(WidgetTester tester, _GalleryBundle bundle) async {
  late BuildContext context;
  await tester.pumpWidget(
    DefaultAssetBundle(
      bundle: bundle,
      child: MaterialApp(
        home: Builder(
          builder: (home) {
            context = home;
            return const Scaffold(body: Text('home'));
          },
        ),
      ),
    ),
  );
  return context;
}

void _open(BuildContext context, List<int> shown, {int index = 0}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RewardPage.gallery(
        media: vampireCastle.media,
        initialIndex: index,
        onPagePresented: shown.add,
      ),
    ),
  );
}

void main() {
  tearDown(() => PaintingBinding.instance.imageCache.clear());

  for (final index in [1, 2]) {
    testWidgets('opening archive photo ${index + 1} marks only that photo', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final bundle = _GalleryBundle();
      final photo = await _photo(tester);
      for (final completer in bundle.pending.values) {
        completer.complete(photo);
      }
      final shown = <int>[];
      final home = await _mount(tester, bundle);
      _open(home, shown, index: index);
      await _decode(tester);
      expect(shown, [index]);
      expect(find.text(vampireCastle.media[index].label), findsNothing);
      expect(find.byTooltip('Vissza'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.value == '${index + 1}. kép a 3-ból',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widgetList<Image>(find.byType(Image))
            .any((image) => image.fit == BoxFit.cover),
        isTrue,
      );
      await tester.pump();
      expect(shown, [index], reason: 'a rebuild must not mark the page twice');
      if (index == 1) {
        final pagerSemantics = tester.getSemantics(
          find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.value == '2. kép a 3-ból',
          ),
        );
        expect(
          pagerSemantics.getSemanticsData().hasAction(SemanticsAction.increase),
          isTrue,
        );
        expect(
          pagerSemantics.getSemanticsData().hasAction(SemanticsAction.decrease),
          isTrue,
        );
        tester.binding.renderViews.single.owner!.semanticsOwner!.performAction(
          pagerSemantics.id,
          SemanticsAction.increase,
        );
        await _decode(tester);
        for (var i = 0; i < 80 && shown.length < 2; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        expect(shown, [1, 2], reason: 'accessible next action changes page');
      }
      await tester.tap(find.byTooltip('Vissza'));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('preloaded and cancelled pages do not count until settled', (
    tester,
  ) async {
    final bundle = _GalleryBundle();
    final photo = await _photo(tester);
    for (final completer in bundle.pending.values) {
      completer.complete(photo);
    }
    final shown = <int>[];
    final home = await _mount(tester, bundle);
    _open(home, shown);
    await _decode(tester);
    expect(shown, [0]);
    final pager = find.byType(PageView);
    final width = tester.getSize(pager).width;
    final gesture = await tester.startGesture(tester.getCenter(pager));
    await gesture.moveBy(Offset(-width * .65, 0));
    await tester.pump();
    await _decode(tester);
    expect(shown, [
      0,
    ], reason: 'crossing halfway while dragging is not presentation');
    await gesture.moveBy(Offset(width * .65, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(shown, [0], reason: 'a cancelled drag cannot mark its neighbour');
    await tester.drag(pager, Offset(-width * .8, 0));
    await _decode(tester);
    expect(shown, [
      0,
      1,
    ], reason: 'the decoded next page is now actually settled');
    await tester.drag(pager, Offset(width * .8, 0));
    await _decode(tester);
    expect(shown, [
      0,
      1,
    ], reason: 'revisiting does not mark the same page twice');
  });

  for (final state in ['covered', 'early-pop']) {
    testWidgets('a decoded photo on a $state route is not marked', (
      tester,
    ) async {
      final bundle = _GalleryBundle();
      final photo = await _photo(tester);
      final shown = <int>[];
      final home = await _mount(tester, bundle);
      _open(home, shown);
      await tester.pumpAndSettle();
      if (state == 'covered') {
        Navigator.of(home).push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('cover')),
          ),
        );
      } else {
        Navigator.of(home).pop();
      }
      await tester.pumpAndSettle();
      for (final completer in bundle.pending.values) {
        completer.complete(photo);
      }
      await _decode(tester);
      expect(shown, isEmpty);
      if (state == 'covered') {
        Navigator.of(home).pop();
        await _decode(tester);
        expect(shown, [0], reason: 'the revealed decoded photo is visible now');
      }
    });
  }

  testWidgets(
    'closing a cached gallery before its first visible frame is not shown',
    (tester) async {
      final bundle = _GalleryBundle();
      final photo = await _photo(tester);
      for (final completer in bundle.pending.values) {
        completer.complete(photo);
      }
      final shown = <int>[];
      final home = await _mount(tester, bundle);
      await tester.runAsync(
        () => precacheImage(AssetImage(vampireCastle.media[1].asset), home),
      );
      _open(home, shown, index: 1);
      await tester.pump();
      expect(shown, isEmpty);
      Navigator.of(home).pop();
      await _decode(tester);
      expect(shown, isEmpty);
    },
  );

  testWidgets('a failed photo is not marked and the gallery still advances', (
    tester,
  ) async {
    final bundle = _GalleryBundle();
    final photo = await _photo(tester);
    bundle.pending[vampireCastle.media[0].asset]!.complete(
      ByteData.sublistView(Uint8List.fromList([0, 1, 2])),
    );
    bundle.pending[vampireCastle.media[1].asset]!.complete(photo);
    bundle.pending[vampireCastle.media[2].asset]!.complete(photo);
    final shown = <int>[];
    final home = await _mount(tester, bundle);
    _open(home, shown);
    await _decode(tester);
    expect(tester.takeException(), isNull);
    expect(shown, isEmpty);
    expect(find.bySemanticsLabel('A kép nem tölthető be'), findsOneWidget);
    final pager = find.byType(PageView);
    await tester.drag(pager, Offset(-tester.getSize(pager).width * .8, 0));
    await _decode(tester);
    expect(shown, [1]);
    await tester.tap(find.byTooltip('Vissza'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });
}
