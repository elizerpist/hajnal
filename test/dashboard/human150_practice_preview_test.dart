import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/app/bootstrap_controller.dart';
import 'package:hajnal/app/hajnal_app.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/application/practice_controller.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/recovery/application/recovery_store.dart';
import 'dashboard_layout_test.dart' show Store, Picker;
import '../practice/practice_widget_test.dart' show MemoryPracticeStore;

void main() {
  testWidgets('dashboard keeps full quoted text after the semantic title gap', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final recovery = Store();
    final bootstrap = BootstrapController(recovery, DateTime.now);
    final store = MemoryPracticeStore();
    final practice = PracticeController(store);
    const content = 'Figyelek arra, amit most érzek, és időt adok magamnak.';
    await store.add(
      const PracticeContent(title: 'Egy pillanat', text: content),
      activate: true,
    );
    await tester.pumpWidget(
      HajnalApp(controller: bootstrap, picker: Picker(), practice: practice),
    );
    recovery.stream.add(ActiveRecovery(1, DateTime(2024)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('summary-card')));
    await tester.pumpAndSettle();
    final title = find.byKey(const Key('dashboard-practice-title'));
    final quote = find.byKey(const Key('dashboard-practice-text'));
    final style = HajnalStyle.of(tester.element(title));
    expect(
      tester.getTopLeft(quote).dy - tester.getBottomLeft(title).dy,
      style.spacing('titleGap'),
    );
    final text = tester.widget<Text>(quote);
    expect(text.data, '„$content”');
    expect(text.maxLines, isNull);
    expect(text.style?.fontStyle, FontStyle.italic);
    expect(text.style?.fontWeight, FontWeight.normal);
    await tester.pumpWidget(const SizedBox());
    bootstrap.dispose();
    practice.dispose();
    await recovery.stream.close();
    await store.events.close();
  });
}
