import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:hajnal/core/dictation/application/dictation_coordinator.dart';
import 'package:hajnal/core/editor/presentation/hajnal_editor.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/core/voice/application/microphone_lease.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

import 'dictation_coordinator_test.dart' show Runtime, Settings;

class LocalReflection implements ReflectionStore {
  ReflectionEntry entry = ReflectionEntry(
    id: 1,
    periodId: 1,
    date: DateTime(2026),
    text: 'abc def',
  );
  @override
  Stream<bool> watchEnabled() => const Stream.empty();
  @override
  Future<ReflectionEntry> open(int periodId, DateTime date) async => entry;
  @override
  Future<ReflectionEntry> openById(int id) async => entry;
  @override
  Future<void> saveDraft(ReflectionEntry value) async {
    entry = value;
  }

  @override
  Future<void> finish(ReflectionEntry value) async {
    entry = value;
  }
}

void main() {
  testWidgets('dictation replaces selection and follows existing draft save', (
    tester,
  ) async {
    final store = LocalReflection();
    final runtime = Runtime();
    final dictation = DictationCoordinator(
      Settings(),
      runtime,
      MicrophoneLease(),
    );
    await dictation.load();
    final reflection = ReflectionController(store, dictation: dictation);
    await reflection.open(1, store.entry.date);
    reflection.move(1);
    await tester.pumpWidget(
      MaterialApp(
        theme: hajnalTheme(),
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: ReflectionPage(controller: reflection),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(HajnalEditor));
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'abc def\n',
        selection: TextSelection(baseOffset: 4, extentOffset: 7),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Diktálás'));
    await tester.tap(find.text('Diktálás'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leállítás'));
    await tester.pump();
    runtime.session.result.complete('új');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(store.entry.text, 'abc új');
    await tester.pumpWidget(const SizedBox());
    reflection.dispose();
    await tester.pumpAndSettle();
  });
}
