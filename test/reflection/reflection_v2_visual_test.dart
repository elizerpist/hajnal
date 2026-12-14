import '../editor/ime_fixture.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_svg/flutter_svg.dart' as svg;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/artwork/artwork_catalog.dart';
import 'package:hajnal/core/artwork/reflection_dawn.dart';
import 'package:hajnal/core/theme/domain/style_definitions.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/theme/reflection_visual.dart';
import 'package:hajnal/core/voice/application/voice_coordinator.dart';
import 'package:hajnal/core/voice/application/voice_ports.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';
import '../voice/voice_coordinator_test.dart' show FakeStore, FakePlatform;
import 'reflection_widget_test.dart' show MemoryReflection;

void main() {
  testWidgets(
    'v2 representative states keep backdrop, actions, palette and menu',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      final store = MemoryReflection();
      store.entry = ReflectionEntry(
        id: 1,
        periodId: 1,
        date: DateTime(2026, 12, 13),
        mood: 5,
        text:
            'Ma nemet mondtam valamire, amit rendszerint szó nélkül elvállalok. Először feszengtem, de később már megkönnyebbültem.\n\nEste még visszagondoltam rá. Nem kellett megmagyaráznom mindent.',
        snapshot: const PracticeSnapshot(
          title: 'Nemet mondani',
          text: 'Figyelek a saját határaimra.',
        ),
        observation: 'attempted',
      );
      final memos = FakeStore();
      for (final (id, seconds) in [('a', 24), ('b', 68)]) {
        memos.ready[id * 32] = VoiceMemo(
          id: id * 32,
          owner: const VoiceOwner.reflection(1),
          createdAt: DateTime.utc(2026),
          duration: Duration(seconds: seconds),
          byteLength: 256,
          displayTitle: id == 'b' ? 'Jegyzet estére' : null,
        );
      }
      final voice = VoiceCoordinator(memos, FakePlatform());
      store.useActive(store.entry.snapshot);
      final controller = ReflectionController(store, voice: voice);
      await controller.open(1, store.entry.date);
      final boundary = GlobalKey();
      var definitions = StyleDefinitions.defaults();
      final destination = Platform.environment['HAJNAL_REFLECTION_V2_CAPTURE'];
      final previousShadows = debugDisableShadows;
      if (destination != null) {
        // Flutter tests replace physical shadows with black elevation outlines.
        debugDisableShadows = false;
        addTearDown(() => debugDisableShadows = previousShadows);
        await tester.runAsync(() async {
          await (FontLoader(
            'Roboto',
          )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
          await (FontLoader('MaterialIcons')
                ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
              .load();
        });
      }
      Future<void> pumpTheme() => tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: hajnalTheme(definitions),
            home: withImeTarget(ReflectionPage(controller: controller), 280),
          ),
        ),
      );
      Future<void> take(String name) async {
        if (destination == null) return;
        final context = tester.element(find.byType(ReflectionPage));
        await tester.runAsync(() async {
          for (final asset in [
            reflectionSharedDawnArtwork,
            reflectionVoiceWaveArtwork,
          ]) {
            final picture = await svg.vg.loadPicture(
              svg.SvgAssetLoader(
                asset,
                colorMapper: ReflectionDawnColorMapper(
                  ReflectionVisual.dawnFor(HajnalStyle.of(context)),
                ),
              ),
              context,
            );
            picture.picture.dispose();
          }
        });
        await tester.pumpAndSettle();
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await render.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          await Directory(destination).create(recursive: true);
          await File(
            '$destination/$name.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
        });
      }

      await pumpTheme();
      await tester.pumpAndSettle();
      await take('01-hangulat');
      await tester.tap(find.text('Tovább'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Hangmemó rögzítése'), findsOneWidget);
      await take('02-iras');
      final editor = tester.widget<quill.QuillEditor>(
        find.byType(quill.QuillEditor),
      );
      editor.focusNode.requestFocus();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      final selection = const TextSelection(baseOffset: 4, extentOffset: 18);
      editor.controller.updateSelection(selection, quill.ChangeSource.local);
      await tester.ensureVisible(find.byTooltip('Betűszín'));
      await tester.tap(find.byTooltip('Betűszín'));
      await tester.pumpAndSettle();
      expect(editor.controller.selection, selection);
      expect(find.byKey(const Key('editor-color-palette')), findsOneWidget);
      expect(find.text('Kihagyom').hitTestable(), findsNothing);
      expect(find.text('Mentés és tovább').hitTestable(), findsNothing);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(editor.controller.selection, selection);
      expect(editor.focusNode.hasFocus, isTrue);
      await take('03-iras-paletta');
      await tester.tap(find.byTooltip('Színpaletta bezárása'));
      editor.focusNode.unfocus();
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.text('Mentés és tovább').hitTestable(), findsOneWidget);
      expect(find.byType(FloatingActionButton).hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Hangmemó 1 menüje'));
      await tester.pumpAndSettle();
      await take('04-hangmemo-menu');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mentés és tovább'));
      await tester.pumpAndSettle();
      expect(controller.step, 2);
      await take('05-gyakorlat');
      definitions = definitions.copyWith(
        palette: {
          ...definitions.palette,
          'accent': 0xff477eaa,
          'background': 0xffedf5fc,
          'surface': 0xfff6fbff,
          'selected': 0xffdce9f7,
        },
      );
      await pumpTheme();
      await tester.pumpAndSettle();
      await take('06-huvos-gyakorlat');
      controller.move(-1);
      controller.move(-1);
      await tester.pumpAndSettle();
      await take('07-huvos-hangulat');
      expect(controller.entry!.completed, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await controller.idle;
      controller.dispose();
      await tester.runAsync(voice.close);
      await store.enabled.close();
      debugDisableShadows = previousShadows;
    },
  );
}
