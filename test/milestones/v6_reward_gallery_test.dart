import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/domain/milestone_definition.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';

class _PhotoBundle extends CachingAssetBundle {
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

Future<BuildContext> _mount(WidgetTester tester, _PhotoBundle bundle) async {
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
  final media = vampireCastle.media[index];
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RewardPage(
        asset: media.asset,
        title: media.label,
        onPresented: () => shown.add(index),
      ),
    ),
  );
}

void main() {
  tearDown(() => PaintingBinding.instance.imageCache.clear());

  for (final index in [0, 1, 2]) {
    testWidgets('photo ${index + 1} opens alone and marks only itself', (
      tester,
    ) async {
      final bundle = _PhotoBundle();
      final photo = await _photo(tester);
      for (final completer in bundle.pending.values) {
        completer.complete(photo);
      }
      final shown = <int>[];
      final home = await _mount(tester, bundle);
      _open(home, shown, index: index);
      await _decode(tester);
      final page = tester.widget<RewardPage>(find.byType(RewardPage));
      expect(page.asset, vampireCastle.media[index].asset);
      expect(shown, [index]);
      expect(find.text(vampireCastle.media[index].label), findsNothing);
      expect(find.byType(PageView), findsNothing);
      expect(find.byTooltip('Vissza'), findsOneWidget);
      await tester.drag(find.byType(RewardPage), const Offset(-300, 0));
      await _decode(tester);
      expect(
        tester.widget<RewardPage>(find.byType(RewardPage)).asset,
        page.asset,
      );
      expect(shown, [index]);
      await tester.tap(find.byTooltip('Vissza'));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  }

  for (final state in ['covered', 'early-pop']) {
    testWidgets('a decoded photo on a $state route is not marked', (
      tester,
    ) async {
      final bundle = _PhotoBundle();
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
        expect(shown, [0]);
      }
    });
  }

  testWidgets(
    'closing a cached photo before its first visible frame is not shown',
    (tester) async {
      final bundle = _PhotoBundle();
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

  testWidgets('a failed photo is not marked', (tester) async {
    final bundle = _PhotoBundle();
    bundle.pending[vampireCastle.media[0].asset]!.complete(
      ByteData.sublistView(Uint8List.fromList([0, 1, 2])),
    );
    final shown = <int>[];
    final home = await _mount(tester, bundle);
    _open(home, shown);
    await _decode(tester);
    expect(tester.takeException(), isNull);
    expect(shown, isEmpty);
    expect(find.bySemanticsLabel('A kép nem tölthető be'), findsOneWidget);
    await tester.tap(find.byTooltip('Vissza'));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });
}
