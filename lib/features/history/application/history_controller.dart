import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../recovery/domain/calendar.dart';
import 'history_store.dart';
import '../../onboarding/application/onboarding_draft.dart';
import 'history_deletion.dart';

class HistoryController extends ChangeNotifier {
  HistoryController(
    HistoryStore store,
    this.now, {
    this.deletion,
    this.renaming,
    this.periodRenaming,
    Stream<Set<OnboardingModule>>? modules,
  }) {
    _summaryReader = store is HistoryPeriodSummaryReader
        ? store as HistoryPeriodSummaryReader
        : null;
    _subscription = store.watch().listen(_receive, onError: _fail);
    _modulesSubscription = modules?.listen((value) {
      _modules = Set.unmodifiable(value);
      notifyListeners();
    }, onError: _fail);
  }
  HistoryPeriodSummaryReader? _summaryReader;
  StreamSubscription<Set<OnboardingModule>>? _modulesSubscription;
  Set<OnboardingModule> _modules = OnboardingModule.values.toSet();
  List<HistoryEventType> get metricTypes => [
    for (final type in HistoryEventType.filterable)
      if ((type != HistoryEventType.meeting ||
              _modules.contains(OnboardingModule.meetings)) &&
          (type != HistoryEventType.sponsor ||
              _modules.contains(OnboardingModule.sponsor)))
        type,
  ];

  Future<String> hiddenPeriodDeletionWarning(int periodId) async {
    final hiddenMeetings = !_modules.contains(OnboardingModule.meetings);
    final hiddenSponsor = !_modules.contains(OnboardingModule.sponsor);
    if (!hiddenMeetings && !hiddenSponsor) return '';
    final reader = _summaryReader;
    if (reader == null) {
      throw StateError('Az időszak tételei nem ellenőrizhetők.');
    }
    final summary = await reader.readPeriodSummary(periodId);
    return [
      if (hiddenMeetings && summary.meetings > 0)
        'Ez az időszak ${summary.meetings}, a kikapcsolt Gyűlés modulhoz tartozó bejegyzést is tartalmaz. Ezek is törlődnek.',
      if (hiddenSponsor && summary.sponsorTopics > 0)
        'Ez az időszak ${summary.sponsorTopics}, a kikapcsolt Szponzor modulhoz tartozó bejegyzést is tartalmaz. Ezek is törlődnek.',
    ].join('\n\n');
  }

  final DateTime Function() now;
  final HistoryDeletion? deletion;
  final HistoryRenaming? renaming;
  final HistoryPeriodRenaming? periodRenaming;
  Future<void> renamePeriod(int id, String title) async {
    final owner = periodRenaming;
    if (owner == null) {
      throw StateError('Az időszak átnevezése nem érhető el.');
    }
    await owner.renamePeriod(id, title);
  }

  Future<void> renameEvent(HistoryEvent event, String title) async {
    final owner = renaming;
    if (owner == null) {
      throw StateError('Az átnevezés nem érhető el.');
    }
    await owner.renameEvent(event, title);
  }

  HistoryEvent? findEvent(HistoryEvent previous) {
    for (final events in _events.values) {
      for (final event in events) {
        if ((previous.periodId == null ||
                event.periodId == previous.periodId) &&
            event.type == previous.type &&
            event.noteId == previous.noteId &&
            event.reflectionId == previous.reflectionId &&
            event.practiceEntryId == previous.practiceEntryId &&
            event.meetingOccurrenceId == previous.meetingOccurrenceId &&
            event.sponsorTopicId == previous.sponsorTopicId &&
            (event.type != HistoryEventType.start &&
                    event.type != HistoryEventType.close ||
                event.date == previous.date)) {
          return event;
        }
      }
    }
    return null;
  }

  Future<void> deleteEvent(HistoryEvent event) async {
    final owner = deletion;
    if (owner == null) {
      throw StateError('A törlés nem érhető el.');
    }
    await owner.deleteEvent(event);
  }

  Future<void> deletePeriod(int id) async {
    final owner = deletion;
    if (owner == null) {
      throw StateError('A törlés nem érhető el.');
    }
    await owner.deletePeriod(id);
  }

  late final StreamSubscription<List<HistoryPeriod>> _subscription;
  List<HistoryPeriod> _periods = const [];
  Map<int, List<HistoryEvent>> _events = const {};
  Map<int, List<HistoryEvent>> _filtered = const {};
  HistoryEventType? _filter;
  HistoryEventType? get filter => _filter;
  int? _selectedId;
  bool _followActive = true;
  bool _loading = true;
  Object? _error;
  List<HistoryPeriod> get periods => _periods;
  int? get selectedId => _selectedId;
  bool get loading => _loading;
  Object? get error => _error;

  HistoryPeriod? get selected {
    for (final period in periods) {
      if (period.id == selectedId) {
        return period;
      }
    }
    return null;
  }

  void _receive(List<HistoryPeriod> value) {
    final selectedStillExists = value.any((p) => p.id == selectedId);
    HistoryPeriod? active;
    for (final period in value) {
      if (period.active) active = period;
    }
    final previousIndex = _periods.indexWhere((p) => p.id == selectedId);
    _periods = List.unmodifiable(value);
    _events = {for (final period in value) period.id: _makeEvents(period)};
    _updateFiltered();
    if (_followActive || !selectedStillExists) {
      _selectedId = !_followActive && previousIndex >= 0 && value.isNotEmpty
          ? value[previousIndex.clamp(0, value.length - 1)].id
          : active?.id ?? (value.isEmpty ? null : value.last.id);
      if (_selectedId == active?.id) _followActive = true;
    }
    _loading = false;
    _error = null;
    notifyListeners();
  }

  void _fail(Object value) {
    _error = value;
    _loading = false;
    notifyListeners();
  }

  void select(int id) {
    final matches = periods.where((p) => p.id == id);
    if (matches.isEmpty) {
      return;
    }
    _selectedId = id;
    _followActive = matches.single.active;
    notifyListeners();
  }

  int days(HistoryPeriod period) =>
      cleanDays(period.start, period.closedAt?.toLocal() ?? now());

  List<HistoryEvent> events(HistoryPeriod period) =>
      _events[period.id] ?? const [];

  List<HistoryEvent> visibleEvents(HistoryPeriod period) =>
      _filter == null ? events(period) : (_filtered[period.id] ?? const []);

  void toggleFilter(HistoryEventType type) {
    if (!HistoryEventType.filterable.contains(type)) {
      return;
    }
    _filter = _filter == type ? null : type;
    _updateFiltered();
    notifyListeners();
  }

  void _updateFiltered() {
    final filter = _filter;
    _filtered = filter == null
        ? const {}
        : _events.map(
            (id, events) => MapEntry(
              id,
              List.unmodifiable(events.where((event) => event.type == filter)),
            ),
          );
  }

  List<HistoryEvent> _makeEvents(HistoryPeriod period) {
    final result = <HistoryEvent>[
      HistoryEvent(
        HistoryEventType.start,
        period.start,
        'A tiszta időszak kezdete.',
        periodId: period.id,
      ),
      for (final note in period.notes)
        HistoryEvent(
          HistoryEventType.note,
          note.localDate ?? note.createdAt.toLocal(),
          note.text,
          periodId: period.id,
          noteId: note.id,
          document: note.document,
          title: note.title,
        ),
      for (final reflection in period.reflections)
        HistoryEvent(
          HistoryEventType.reflection,
          reflection.date,
          reflection.text,
          periodId: period.id,
          reflectionId: reflection.id,
          document: reflection.document,
          note: reflection.note,
          noteDocument: reflection.noteDocument,
          title: reflection.title,
        ),
      for (final practice in period.practices)
        HistoryEvent(
          HistoryEventType.practice,
          practice.date,
          practice.note,
          periodId: period.id,
          practiceEntryId: practice.id,
          title: practice.title,
          document: practice.document,
          cardId: practice.cardId,
          cardTitle: practice.cardTitle,
          cardText: practice.cardText,
          practiceAnswer: practice.answer,
        ),
      for (final meeting in period.meetings)
        HistoryEvent(
          HistoryEventType.meeting,
          meeting.date,
          meeting.name,
          periodId: period.id,
          meetingOccurrenceId: meeting.occurrenceId,
          meetingMemoryId: meeting.memoryId,
          note: meeting.note,
          noteDocument: meeting.document,
        ),
      for (final topic in period.sponsorTopics)
        HistoryEvent(
          HistoryEventType.sponsor,
          topic.date.toLocal(),
          topic.title,
          periodId: period.id,
          sponsorTopicId: topic.id,
          note: topic.takeaway,
          noteDocument: topic.document,
        ),
      if (period.closedAt != null)
        HistoryEvent(
          HistoryEventType.close,
          period.closedAt!.toLocal(),
          'Az időszak lezárult.',
          periodId: period.id,
        ),
    ];
    result.sort((a, b) {
      final dateOrder = a.date.compareTo(b.date);
      if (dateOrder != 0) {
        return dateOrder;
      }
      final typeOrder = a.type.index.compareTo(b.type.index);
      if (typeOrder != 0) {
        return typeOrder;
      }
      return (a.noteId ??
              a.reflectionId ??
              a.practiceEntryId ??
              a.meetingOccurrenceId ??
              a.sponsorTopicId ??
              0)
          .compareTo(
            b.noteId ??
                b.reflectionId ??
                b.practiceEntryId ??
                b.meetingOccurrenceId ??
                b.sponsorTopicId ??
                0,
          );
    });
    return List.unmodifiable(result);
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    unawaited(_modulesSubscription?.cancel());
    super.dispose();
  }
}
