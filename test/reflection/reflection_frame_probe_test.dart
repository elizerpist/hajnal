import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../integration_test/reflection_v6_ime_test.dart'
    show paintedElement, paintedRect;

void main() {
  testWidgets('native frame reads work outside a pending pump async scope', (
    tester,
  ) async {
    const key = Key('painted-probe');
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: SizedBox(key: key, width: 120, height: 40)),
      ),
    );
    final callbackZone = Zone.current;
    Rect? measured;
    Widget? widget;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      callbackZone.run(() {
        final finder = find.byKey(key);
        widget = paintedElement(finder).widget;
        measured = paintedRect(finder);
      });
    });
    WidgetsBinding.instance.scheduleFrame();
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull);
    expect(widget, isA<SizedBox>());
    expect(measured!.size, const Size(120, 40));
    expect(measured!.center, const Offset(400, 300));
  });
}
