import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/history/application/history_controller.dart';
import 'package:hajnal/features/history/application/history_store.dart';
import 'package:hajnal/features/onboarding/application/onboarding_draft.dart';
import 'history_widget_test.dart' show chapter;

class _Store implements HistoryStore, HistoryPeriodSummaryReader {
  final updates = StreamController<List<HistoryPeriod>>();
  final requested = <int>[];
  @override
  Stream<List<HistoryPeriod>> watch() => updates.stream;
  @override
  Future<HistoryPeriodSummary> readPeriodSummary(int periodId) async {
    requested.add(periodId);
    return const HistoryPeriodSummary(meetings: 2, sponsorTopics: 3);
  }
}

void main() {
  test(
    'live module toggles affect metrics only; exact hidden summary is read only',
    () async {
      final store = _Store();
      final modules = StreamController<Set<OnboardingModule>>();
      final controller = HistoryController(
        store,
        () => DateTime(2026, 12, 17),
        modules: modules.stream,
      );
      addTearDown(() async {
        controller.dispose();
        await store.updates.close();
        await modules.close();
      });
      store.updates.add([chapter(1), chapter(2)]);
      modules.add({OnboardingModule.meetings, OnboardingModule.sponsor});
      await Future<void>.delayed(Duration.zero);
      final events = controller.events(controller.selected!);
      controller.toggleFilter(HistoryEventType.note);
      modules.add({});
      await Future<void>.delayed(Duration.zero);
      expect(controller.metricTypes, isNot(contains(HistoryEventType.meeting)));
      expect(controller.metricTypes, isNot(contains(HistoryEventType.sponsor)));
      expect(controller.events(controller.selected!), same(events));
      expect(controller.filter, HistoryEventType.note);
      expect(await controller.hiddenPeriodDeletionWarning(1), contains('2'));
      expect(await controller.hiddenPeriodDeletionWarning(2), contains('3'));
      expect(store.requested, [1, 2]);
      modules.add({OnboardingModule.meetings, OnboardingModule.sponsor});
      await Future<void>.delayed(Duration.zero);
      expect(
        controller.metricTypes,
        containsAll([HistoryEventType.meeting, HistoryEventType.sponsor]),
      );
      expect(await controller.hiddenPeriodDeletionWarning(1), isEmpty);
      expect(store.requested, [1, 2]);
    },
  );
}
