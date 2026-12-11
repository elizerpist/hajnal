import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/app/hajnal_app.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';

import '../dashboard/dashboard_layout_test.dart' show Store, Picker;
import 'render_entry_route_test.dart' show DelayedBoard;
import '../history/history_widget_test.dart' show HistoryFixture;

void main() {
  testWidgets('diagnostic menu and loading shell at phone viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await (FontLoader(
        'Roboto',
      )..addFont(rootBundle.load('assets/fonts/roboto/Roboto.ttf'))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    final key = GlobalKey();
    final recovery = Store();
    final bootstrap = BootstrapController(recovery, DateTime.now);
    final board = DelayedBoard();
    final history = HistoryFixture();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: HajnalApp(
          controller: bootstrap,
          picker: Picker(),
          waterBoard: board,
          history: history,
        ),
      ),
    );
    recovery.stream.add(ActiveRecovery(1, DateTime(2026, 1, 1)));
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      if (Platform.environment['RENDER_ENTRY_EVIDENCE'] != '1') return;
      await tester.runAsync(() async {
        final image = await tester
            .renderObject<RenderRepaintBoundary>(find.byKey(key))
            .toImage();
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        await File(
          'evidence/osveny-render-refactor/entry/$name.png',
        ).writeAsBytes(bytes.buffer.asUint8List());
        image.dispose();
      });
    }

    final button = find.byTooltip('Térképdiagnosztika');
    expect(button, findsOneWidget);
    final hamburger = find.byTooltip('Menü');
    final historyButton = find.byTooltip('Történetem');
    expect(hamburger.hitTestable(), findsOneWidget);
    expect(historyButton.hitTestable(), findsOneWidget);
    expect(tester.getRect(button).overlaps(tester.getRect(hamburger)), isFalse);
    expect(
      tester.getRect(button).overlaps(tester.getRect(historyButton)),
      isFalse,
    );
    expect(
      tester
          .getRect(button)
          .overlaps(tester.getRect(find.text('Mérföldkövek'))),
      isFalse,
    );
    stdout.writeln(
      'diagnostic=${tester.getRect(button)} menu=${tester.getRect(hamburger)} history=${tester.getRect(historyButton)}',
    );
    expect(find.text('Mérföldkövek'), findsOneWidget);
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/artwork/dashboard/placeholder.png'),
        tester.element(find.byKey(const Key('summary-card'))),
      ),
    );
    await tester.pumpAndSettle();
    await capture('menu-before');
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Mérés élesítése'), findsOneWidget);
    await capture('menu-diagnostics-open');
    await tester.tapAt(const Offset(15, 700));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mérföldkövek'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Mérföldkövek'),
      ),
      findsOneWidget,
    );
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
    await capture('entry-shell');
    board.release.complete();
    await tester.pumpWidget(const SizedBox());
    bootstrap.dispose();
    await recovery.stream.close();
    await history.stream.close();
  });
}
