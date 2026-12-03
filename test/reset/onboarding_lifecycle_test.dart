import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/onboarding/application/onboarding_controller.dart';
import 'package:hajnal/features/onboarding/application/onboarding_draft.dart';
import 'package:hajnal/features/onboarding/application/onboarding_store.dart';

class BlockingOnboarding implements OnboardingStore {
  @override
  Stream<Set<OnboardingModule>> watchModules() => Stream.value({});

  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  Future<OnboardingDraft> load(DateTime now) async {
    entered.complete();
    await release.future;
    return OnboardingDraft(
      periodId: null,
      date: now,
      motivation: '',
      modules: {},
      sponsorName: '',
      sponsorPhone: '',
      completed: false,
      baseline: const {},
    );
  }

  @override
  Future<void> saveDraft(OnboardingDraft draft) async {}
  @override
  Future<void> finish(OnboardingDraft draft, DateTime now) async {}
}

void main() {
  test(
    'onboarding close waits for a pending load before database shutdown',
    () async {
      final store = BlockingOnboarding();
      final controller = OnboardingController(store, DateTime.now);
      final loading = controller.load();
      await store.entered.future;
      var done = false;
      final closing = controller.close().then((_) {
        done = true;
      });
      await Future<void>.delayed(Duration.zero);
      expect(done, isFalse);
      store.release.complete();
      await loading;
      await closing;
      expect(done, isTrue);
      expect(await controller.finish(), isFalse);
      controller.dispose();
    },
  );
}
