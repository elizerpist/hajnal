import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/milestones/presentation/reward_image_sizes.dart';
import 'package:hajnal/features/milestones/presentation/reward_page.dart';

const _asset = 'assets/artwork/milestones/rewards/rambo_panda.png';

class _CountingBundle extends CachingAssetBundle {
  int assetReads = 0;

  @override
  Future<ByteData> load(String key) {
    if (key == _asset) assetReads++;
    return rootBundle.load(key);
  }
}

const _variant = 'assets/artwork/milestones/rewards/2.0x/rambo_panda.png';

class _VariantBundle extends CachingAssetBundle {
  _VariantBundle({required this.useVariant});
  final bool useVariant;
  final reads = <String>[];

  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage({
        _asset: [
          {'asset': _asset},
          if (useVariant) {'asset': _variant, 'dpr': 2.0},
        ],
      })!;
    }
    if (key == _asset || key == _variant) {
      reads.add(key);
      return rootBundle.load(_asset);
    }
    return rootBundle.load(key);
  }
}

class _DelayedBundle extends CachingAssetBundle {
  final pending = Completer<ByteData>();
  bool requested = false;

  @override
  Future<ByteData> load(String key) {
    if (key == _asset) {
      requested = true;
      return pending.future;
    }
    return rootBundle.load(key);
  }
}

class _BrokenBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) {
    if (key == _asset) {
      return Future.value(ByteData.sublistView(Uint8List.fromList([0, 1, 2])));
    }
    return rootBundle.load(key);
  }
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
  test('bundled image dimensions match every reward PNG variant', () {
    final directory = Directory('assets/artwork/milestones/rewards');
    final files = directory
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.png'));
    expect(rewardImageSizes.length, files.length);
    for (final file in files) {
      final input = file.openSync();
      final header = ByteData.sublistView(input.readSync(24));
      input.closeSync();
      expect(header.getUint32(0), 0x89504e47, reason: file.path);
      expect(
        rewardImageSizes[file.path],
        Size(header.getUint32(16).toDouble(), header.getUint32(20).toDouble()),
        reason: file.path,
      );
    }
  });

  testWidgets('one cold fetch, warm reopen and exact variant', (tester) async {
    final bundle = _CountingBundle();
    final variants = <Map<String, Object?>>[];
    var presented = 0;
    final stages = <String>[];
    late BuildContext home;
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: bundle,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              home = context;
              return const Scaffold();
            },
          ),
        ),
      ),
    );
    void open() => Navigator.of(home).push(
      MaterialPageRoute<void>(
        builder: (_) => RewardPage(
          asset: _asset,
          onPresented: () => presented++,
          onTrace: (stage, _) => stages.add(stage),
          onVariantResolved: variants.add,
        ),
      ),
    );
    open();
    await _decode(tester);
    expect(presented, 1);
    expect(bundle.assetReads, 1);
    expect(variants.single['variant'], _asset);
    Navigator.of(home).pop();
    await tester.pumpAndSettle();
    open();
    await _decode(tester);
    expect(presented, 2);
    expect(bundle.assetReads, 1);
    expect(variants.last['variant'], _asset);
    expect(stages.where((s) => s == 'provider_load_start'), hasLength(2));
    expect(stages.where((s) => s == 'first_image_frame'), hasLength(2));
    expect(stages.where((s) => s == 'open_animation_end'), hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('bundle and density variant changes use their own image key', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    final first = _VariantBundle(useVariant: false);
    final second = _VariantBundle(useVariant: true);
    final variants = <Map<String, Object?>>[];
    var presented = 0;
    Widget page(AssetBundle bundle) => MaterialApp(
      home: DefaultAssetBundle(
        bundle: bundle,
        child: RewardPage(
          asset: _asset,
          onPresented: () => presented++,
          onVariantResolved: variants.add,
        ),
      ),
    );
    await tester.pumpWidget(page(first));
    await _decode(tester);
    expect(first.reads, [_asset]);
    expect(variants.last['variant'], _asset);
    expect(presented, 1);
    await tester.pumpWidget(page(second));
    await _decode(tester);
    expect(second.reads, [_variant]);
    expect(variants.last['variant'], _variant);
    expect(variants.last['assetScale'], 2.0);
    expect(presented, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('system back before image loads cannot mark it presented', (
    tester,
  ) async {
    final bundle = _DelayedBundle();
    var presented = 0;
    var closed = 0;
    late BuildContext home;
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await tester.pumpWidget(
      DefaultAssetBundle(
        bundle: bundle,
        child: MaterialApp(
          home: Builder(
            builder: (context) {
              home = context;
              return const Scaffold();
            },
          ),
        ),
      ),
    );
    Navigator.of(home).push(
      MaterialPageRoute<void>(
        builder: (_) => RewardPage(
          asset: _asset,
          onPresented: () => presented++,
          onCloseStarted: () => closed++,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(bundle.requested, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    bundle.pending.complete(await rootBundle.load(_asset));
    await _decode(tester);
    expect(closed, 1);
    expect(presented, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid image reports an error without a presented callback', (
    tester,
  ) async {
    var presented = 0;
    var errors = 0;
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    await tester.pumpWidget(
      MaterialApp(
        home: DefaultAssetBundle(
          bundle: _BrokenBundle(),
          child: RewardPage(
            asset: _asset,
            onPresented: () => presented++,
            onLoadError: () => errors++,
          ),
        ),
      ),
    );
    await _decode(tester);
    expect(find.bySemanticsLabel('A kép nem tölthető be'), findsOneWidget);
    expect(errors, 1);
    expect(presented, 0);
    expect(tester.takeException(), isNull);
  });
}
