import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/reflection/application/reflection_controller.dart';
import 'package:hajnal/features/reflection/application/reflection_store.dart';
import '../reflection/reflection_widget_test.dart' show MemoryReflection;

class BlockingReflection extends MemoryReflection {
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<void> finish(ReflectionEntry value) async {
    entered.complete();
    await release.future;
    await super.finish(value);
  }
}

void main() {
  test(
    'route teardown waits for the entire in-flight reflection finish',
    () async {
      final store = BlockingReflection();
      final controller = ReflectionController(store);
      await controller.open(1, DateTime(2026));
      controller.update(controller.entry!.copyWith(text: 'régi adat'));
      final finishing = controller.finish();
      await store.entered.future;
      var closed = false;
      final closing = controller.close().then((_) {
        closed = true;
      });
      await Future<void>.delayed(Duration.zero);
      expect(closed, isFalse);
      store.release.complete();
      expect(await finishing, isTrue);
      await closing;
      expect(closed, isTrue);
      expect(await controller.finish(), isFalse);
      controller.dispose();
      await store.enabled.close();
    },
  );
}
