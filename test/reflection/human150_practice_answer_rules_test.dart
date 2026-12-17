import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/reflection/domain/practice_answer_rules.dart';
import 'package:hajnal/features/reflection/application/practice_entry_store.dart'
    show PracticeAnswerRequired;

void main() {
  test(
    'applied alone needs a nonempty trimmed note; legacy answers stay readable',
    () {
      for (final blank in ['', ' ', '\n\t']) {
        expect(practiceAnswerCompletionAllowed('applied', blank), isFalse);
      }
      expect(
        practiceAnswerCompletionAllowed('applied', ' Valódi válasz '),
        isTrue,
      );
      for (final answer in [
        null,
        'not_applied',
        'attempted',
        'remembered',
        'no_opportunity',
      ]) {
        expect(practiceAnswerCompletionAllowed(answer, ''), isTrue);
      }
      expect(
        const PracticeAnswerRequired().message,
        'Írd le, hogyan sikerült alkalmaznod a gyakorlatot.',
      );
    },
  );

  test(
    'one pure rule guards both controllers and every publication writer',
    () {
      final domain = File(
        'lib/features/reflection/domain/practice_answer_rules.dart',
      ).readAsStringSync();
      for (final forbidden in [
        'package:',
        'BuildContext',
        '/data/',
        'dart:io',
      ]) {
        expect(domain, isNot(contains(forbidden)));
      }
      for (final path in [
        'lib/features/reflection/application/reflection_controller.dart',
        'lib/features/reflection/application/practice_entry_controller.dart',
        'lib/features/reflection/data/practice_entry_repository.dart',
      ]) {
        final source = File(path).readAsStringSync();
        expect(
          source,
          contains("import '../domain/practice_answer_rules.dart'"),
          reason: path,
        );
        expect(
          source,
          contains('practiceAnswerCompletionAllowed('),
          reason: path,
        );
        expect(source, contains('PracticeAnswerRequired'), reason: path);
      }
    },
  );
}
