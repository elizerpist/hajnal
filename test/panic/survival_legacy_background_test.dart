import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/panic/domain/survival_session.dart';
import 'package:hajnal/features/panic/presentation/survival_page.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'panic_flow_test.dart' show FakeDialer, FakeRestart;
import 'survival_controller_test.dart' show MemoryPanicStore;

void main() {
  for (final width in [320.0, 412.0]) {
    for (final bottom in [24.0, 48.0]) {
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        testWidgets('legacy5 fullviewport width$width bottom$bottom $platform', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 884);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final store = MemoryPanicStore()
            ..saved = SurvivalSession(startedAt: DateTime(2025), step: 4);
          final panic = PanicController(
            store,
            RestartRecovery(FakeRestart(), () => DateTime(2025)),
            FakeDialer(),
            () => 1,
            () => DateTime(2025),
          );
          final capture =
              Platform.environment['HAJNAL_P2_ARTWORK_CAPTURE'] == '1';
          if (capture) {
            await tester.runAsync(() async {
              await (FontLoader(
                    'Roboto',
                  )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf')))
                  .load();
              await (FontLoader('MaterialIcons')..addFont(
                    rootBundle.load('fonts/MaterialIcons-Regular.otf'),
                  ))
                  .load();
            });
          }
          final theme = hajnalTheme().copyWith(platform: platform);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  padding: EdgeInsets.only(top: 24, bottom: bottom),
                  viewPadding: EdgeInsets.only(top: 24, bottom: bottom),
                  disableAnimations: true,
                  textScaler: const TextScaler.linear(1.5),
                ),
                child: child!,
              ),
              home: RepaintBoundary(
                key: const Key('legacy-capture'),
                child: SurvivalPage(
                  controller: panic.createSurvival(),
                  panic: panic,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final artwork = find.byKey(const Key('survival-legacy-background'));
          await tester.runAsync(
            () => precacheImage(
              tester.widget<Image>(artwork).image,
              tester.element(artwork),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<RawImage>(
                  find.descendant(of: artwork, matching: find.byType(RawImage)),
                )
                .image,
            isNotNull,
            reason: 'Legacy visual evidence requires the decoded background.',
          );
          expect(tester.takeException(), isNull);
          expect(find.text('5 / 7'), findsOneWidget);
          expect(
            tester.getRect(find.byKey(const Key('survival-legacy-background'))),
            Rect.fromLTWH(0, 0, width, 884),
          );
          final fade = tester.getRect(
            find.byKey(const Key('survival-legacy-surface-fade')),
          );
          expect(fade.bottom, 884);
          expect(fade.height, greaterThan(bottom));
          final help = find.text('Segítséget kérek');
          await tester.ensureVisible(help);
          await tester.pumpAndSettle();
          expect(tester.getRect(help).bottom, lessThanOrEqualTo(884 - bottom));
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('legacy-capture')),
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            final rgba = (await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            ))!.buffer.asUint8List();
            final background = theme.scaffoldBackgroundColor.toARGB32();
            for (final x in [0, width ~/ 2, width.toInt() - 1]) {
              final at = ((884 - 1) * width.toInt() + x) * 4;
              expect(rgba[at], closeTo((background >> 16) & 255, 1));
              expect(rgba[at + 1], closeTo((background >> 8) & 255, 1));
              expect(rgba[at + 2], closeTo(background & 255, 1));
            }
            if (capture) {
              final png = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final directory = Directory('evidence/tulelocsomag-v2/legacy');
              await directory.create(recursive: true);
              await File(
                '${directory.path}/stage5-${width.toInt()}-${bottom.toInt()}-${platform.name}.png',
              ).writeAsBytes(png!.buffer.asUint8List());
            }
            image.dispose();
          });
          await tester.pumpWidget(const SizedBox());
          panic.dispose();
        });
      }
    }
  }
}
