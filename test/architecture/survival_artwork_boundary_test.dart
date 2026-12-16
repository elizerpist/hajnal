import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('survival SVG roles use the shared loader and global visual policy', () {
    final artwork = File(
      'lib/core/artwork/survival_artwork.dart',
    ).readAsStringSync();
    final loader = File(
      'lib/core/artwork/role_svg_loader.dart',
    ).readAsStringSync();
    final visual = File(
      'lib/core/theme/survival_visual.dart',
    ).readAsStringSync();
    expect(artwork, contains('SvgRoleAssetLoader('));
    expect(
      artwork,
      contains('SurvivalVisual.paletteFor(HajnalStyle.of(context))'),
    );
    expect(artwork, contains('IgnorePointer('));
    expect(artwork, contains('ExcludeSemantics('));
    expect(loader, contains('extends SvgAssetLoader'));
    expect(loader, contains('provideSvg('));
    expect(loader, contains('data-role'));
    expect(visual, contains("style.color('background')"));
    expect(visual, contains('style.artworkColor('));
    final reflection = File(
      'lib/core/theme/reflection_visual.dart',
    ).readAsStringSync();
    expect(reflection, contains('style.artworkColor('));
    expect(visual, isNot(contains('HSLColor.fromColor')));
    expect(reflection, isNot(contains('HSLColor.fromColor')));
    for (final source in [artwork, loader, visual]) {
      expect(source, isNot(contains('Timer(')));
      expect(source, isNot(contains('AnimationController(')));
      expect(source, isNot(contains('rootBundle.load')));
      expect(source, isNot(contains('dart:io')));
      expect(source, isNot(contains('features/')));
    }
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('assets/artwork/survival/v2/'),
    );
  });

  test('legacy artwork is outside the SafeArea and covers the page', () {
    final source = File(
      'lib/features/panic/presentation/survival_page.dart',
    ).readAsStringSync();
    final background = source.indexOf(
      "key: const Key('survival-legacy-background')",
    );
    final safeArea = source.indexOf('SafeArea(', background);
    expect(background, greaterThan(0));
    expect(safeArea, greaterThan(background));
    expect(
      source.substring(background, safeArea),
      contains('survivalArtworks[step]'),
    );
    expect(source, contains("key: const Key('survival-legacy-surface-fade')"));
  });
}
