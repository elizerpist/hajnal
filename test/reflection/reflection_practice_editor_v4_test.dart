import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/database/hajnal_database.dart';
import 'package:hajnal/core/theme/hajnal_theme.dart';
import 'package:hajnal/features/practice/application/practice_store.dart';
import 'package:hajnal/features/practice/data/practice_repository.dart';
import 'package:hajnal/features/recovery/data/recovery_repository.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/data/reflection_repository.dart';
import 'package:hajnal/features/reflection/presentation/reflection_page.dart';

void main() {
  testWidgets(
    'formatted practice editors stay bound through A B A and SQLite reopen',
    (tester) async {
      tester.view.physicalSize = const Size(412, 892);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('practice-editor-'),
      );
      final file = File('${dir!.path}/test.sqlite');
      var db = HajnalDatabase(NativeDatabase(file));
      var cards = PracticeRepository(db);
      var repo = ReflectionRepository(db, cards);
      final c = ReflectionController(repo);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() async {
          await c.close();
          c.dispose();
          await db.close();
          await dir.delete(recursive: true);
        });
      });
      late int a, b;
      await tester.runAsync(() async {
        final now = DateTime.now();
        final period = await RecoveryRepository(db).initialize(now, now);
        await cards.add(
          const PracticeContent(title: 'A', text: 'Question A'),
          activate: true,
        );
        a = (await cards.watch().first).single.id;
        await cards.add(
          const PracticeContent(title: 'B', text: 'Question B'),
          activate: false,
        );
        b = (await cards.watch().first)
            .singleWhere((card) => card.title == 'B')
            .id;
        await c.open(period.id, now);
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: hajnalTheme(),
          home: ReflectionPage(controller: c),
        ),
      );
      // Start animations in the widget zone; only SQLite waiting uses runAsync.
      Future<void> go(int index) async {
        final navigation = c.navigateTo(index);
        await tester.pump();
        await tester.runAsync(() async {
          for (var i = 0; i < 200 && c.navigating; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        });
        await tester.pumpAndSettle();
        expect(await navigation, isTrue);
        expect(c.navigating, isFalse);
        expect(c.step, index);
        expect(
          tester.widget<PageView>(find.byType(PageView)).controller!.page,
          index.toDouble(),
        );
      }

      Future<void> practicePage() async {
        await go(1);
        await go(2);
      }

      await practicePage();
      expect(c.practiceAnswer!.observation, isNull);
      await tester.tap(find.text('Sikerült alkalmaznom'));
      await tester.pumpAndSettle();
      quill.QuillController editor() => tester
          .widget<quill.QuillEditor>(
            find.byType(quill.QuillEditor).hitTestable(),
          )
          .controller;
      editor().replaceText(
        0,
        0,
        'Answer A',
        const TextSelection(baseOffset: 0, extentOffset: 8),
      );
      editor().formatSelection(quill.Attribute.bold);
      await tester.pump();
      final aDocument = c.practiceAnswer!.noteDocument;
      expect(aDocument, contains('"bold":true'));
      await tester.runAsync(() async {
        await cards.activate(b);
        expect(c.practiceAnswer!.cardId, a);
        expect(
          await c.selectPractice(
            (await cards.watch().first).singleWhere((card) => card.id == b),
          ),
          isTrue,
        );
      });
      await practicePage();
      expect(c.practiceAnswer!.cardId, b);
      expect(c.practiceAnswer!.note, isEmpty);
      expect(c.practiceAnswer!.observation, isNull);
      await tester.tap(find.text('Sikerült alkalmaznom'));
      await tester.pumpAndSettle();
      // Only B's selected editor receives B's callback.
      final editableB = editor();
      editableB.replaceText(
        0,
        0,
        'Answer B',
        const TextSelection.collapsed(offset: 8),
      );
      await tester.pump();
      await tester.runAsync(() async {
        await cards.activate(a);
        expect(c.practiceAnswer!.cardId, b);
        expect(
          await c.selectPractice(
            (await cards.watch().first).singleWhere((card) => card.id == a),
          ),
          isTrue,
        );
      });
      await practicePage();
      final editableA = editor();
      expect(editableA.document.toPlainText().trim(), 'Answer A');
      expect(c.practiceAnswer!.noteDocument, aDocument);
      // A fresh callback must still write A, while B remains untouched.
      editableA.replaceText(
        8,
        0,
        '!',
        const TextSelection.collapsed(offset: 9),
      );
      await tester.pump();
      final id = c.entry!.id;
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await c.close();
        await db.close();
        db = HajnalDatabase(NativeDatabase(file));
        cards = PracticeRepository(db);
        repo = ReflectionRepository(db, cards);
        final answers = (await repo.loadPractice(id)).answers;
        expect(answers.singleWhere((x) => x.cardId == a).note, 'Answer A!');
        expect(
          answers.singleWhere((x) => x.cardId == a).noteDocument,
          contains('"bold":true'),
        );
        expect(answers.singleWhere((x) => x.cardId == b).note, 'Answer B');
        expect((await repo.openById(id)).completed, isFalse);
      });
      expect(tester.takeException(), isNull);
    },
  );
}
