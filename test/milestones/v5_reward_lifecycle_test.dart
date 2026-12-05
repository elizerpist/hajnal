import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';

const _png = 'assets/artwork/milestones/rewards/rambo_panda.png';
const _svg = 'assets/artwork/milestones/rewards/lifecycle-probe.svg';

class _DelayedBundle extends CachingAssetBundle {
  _DelayedBundle(this.asset);
  final String asset;
  final pending = Completer<ByteData>();
  @override
  Future<ByteData> load(String key) =>
      key == asset ? pending.future : rootBundle.load(key);
}

Future<void> _decode(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  for (final svg in [false, true]) {
    for (final state in [
      'visible',
      'reopen',
      'covered',
      'early-pop',
      'reverse',
      'failure',
    ]) {
      testWidgets('${svg ? 'SVG' : 'PNG'} decoded frame $state', (
        tester,
      ) async {
        final asset = svg ? _svg : _png;
        final bundle = _DelayedBundle(asset);
        var presented = 0;
        late BuildContext home;
        final bytes = svg
            ? ByteData.sublistView(
                Uint8List.fromList(
                  utf8.encode(
                    '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="200"><rect width="100" height="200" fill="#00cc44"/></svg>',
                  ),
                ),
              )
            : (await tester.runAsync(() => rootBundle.load(_png)))!;
        await tester.pumpWidget(
          DefaultAssetBundle(
            bundle: bundle,
            child: MaterialApp(
              home: Builder(
                builder: (context) {
                  home = context;
                  return const Scaffold(body: Text('home'));
                },
              ),
            ),
          ),
        );
        final route = MaterialPageRoute<void>(
          builder: (_) => RewardPage(
            asset: asset,
            isSvg: svg,
            onPresented: () => presented++,
          ),
        );
        Navigator.of(home).push(route);
        await tester.pumpAndSettle();
        expect(presented, 0, reason: 'undecoded image cannot count');
        if (state == 'covered') {
          Navigator.of(home).push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('cover')),
            ),
          );
          await tester.pumpAndSettle();
        } else if (state == 'early-pop' || state == 'reverse') {
          Navigator.of(home).pop();
          await tester.pump();
          if (state == 'early-pop') await tester.pumpAndSettle();
        }
        bundle.pending.complete(
          state == 'failure'
              ? ByteData.sublistView(Uint8List.fromList([0, 1, 2]))
              : bytes,
        );
        await _decode(tester);
        expect(tester.takeException(), isNull);
        expect(presented, state == 'visible' || state == 'reopen' ? 1 : 0);
        if (state == 'covered') {
          Navigator.of(home).pop();
          await tester.pumpAndSettle();
          expect(
            presented,
            1,
            reason: 'decoded reward counts only on actual reveal',
          );
        }
        if (state == 'visible') {
          tester.element(find.byType(RewardPage)).markNeedsBuild();
          await tester.pump();
          expect(presented, 1, reason: 'rebuild cannot count twice');
        }
        if (state == 'reopen') {
          Navigator.of(home).pop();
          await tester.pumpAndSettle();
          Navigator.of(home).push(
            MaterialPageRoute<void>(
              builder: (_) => RewardPage(
                asset: asset,
                isSvg: svg,
                onPresented: () => presented++,
              ),
            ),
          );
          await _decode(tester);
          expect(
            presented,
            2,
            reason: 'a new visible viewer has its own one-shot callback',
          );
        }
        await tester.pump();
        expect(
          presented,
          state == 'reopen'
              ? 2
              : state == 'visible' || state == 'covered'
              ? 1
              : 0,
        );
        await tester.pumpWidget(const SizedBox());
        PaintingBinding.instance.imageCache.clear();
      });
    }
  }
}
