import '../../reflection/application/practice_entry_store.dart';

class HistorySponsorTopic {
  const HistorySponsorTopic(
    this.id,
    this.date,
    this.title,
    this.takeaway, {
    this.document,
  });
  final int id;
  final DateTime date;
  final String title, takeaway;
  final String? document;
}

class HistoryMeeting {
  const HistoryMeeting(
    this.occurrenceId,
    this.date,
    this.name, {
    this.memoryId,
    this.note = '',
    this.document,
  });
  final int occurrenceId;
  final int? memoryId;
  final DateTime date;
  final String name, note;
  final String? document;
}

class HistoryNote {
  const HistoryNote(
    this.id,
    this.text,
    this.createdAt, {
    this.document,
    this.title,
    this.localDate,
  });
  final int id;
  final String text;
  final DateTime createdAt;
  final DateTime? localDate;
  final String? document;
  final String? title;
}

class HistoryReflection {
  const HistoryReflection(
    this.id,
    this.date,
    this.text, {
    this.document,
    this.note = '',
    this.noteDocument,
    this.title,
  });
  final int id;
  final DateTime date;
  final String text;
  final String? document;
  final String note;
  final String? title;
  final String? noteDocument;
}

class HistoryPractice {
  const HistoryPractice(
    this.id,
    this.date,
    this.note, {
    this.title,
    this.document,
    this.cardId,
    this.cardTitle,
    required this.cardText,
    this.answer,
  });
  final int id;
  final DateTime date;
  final String note, cardText;
  final String? title, document, cardTitle, answer;
  final int? cardId;
}

class HistoryPeriod {
  HistoryPeriod({
    required this.id,
    required this.start,
    required this.createdAt,
    required this.closedAt,
    required List<HistoryNote> notes,
    List<HistoryReflection> reflections = const [],
    List<HistoryPractice> practices = const [],
    List<HistoryMeeting> meetings = const [],
    List<HistorySponsorTopic> sponsorTopics = const [],
    this.isScrollFixture = false,
    this.name,
  }) : notes = List.unmodifiable(notes),
       reflections = List.unmodifiable(reflections),
       practices = List.unmodifiable(practices),
       meetings = List.unmodifiable(meetings),
       sponsorTopics = List.unmodifiable(sponsorTopics);
  final int id;
  final String? name;
  final DateTime start;
  final DateTime createdAt;
  final DateTime? closedAt;
  final List<HistoryNote> notes;
  final List<HistoryReflection> reflections;
  final List<HistoryPractice> practices;
  final List<HistoryMeeting> meetings;
  final List<HistorySponsorTopic> sponsorTopics;
  final bool isScrollFixture;
  bool get active => closedAt == null;
}

enum HistoryEventType {
  start,
  note,
  close,
  reflection,
  meeting,
  sponsor,
  practice;

  static const filterable = [reflection, note, meeting, sponsor, practice];
}

class HistoryEvent {
  const HistoryEvent(
    this.type,
    this.date,
    this.detail, {
    this.periodId,
    this.noteId,
    this.reflectionId,
    this.practiceEntryId,
    this.cardId,
    this.cardTitle,
    this.cardText,
    this.practiceAnswer,
    this.meetingOccurrenceId,
    this.meetingMemoryId,
    this.sponsorTopicId,
    this.document,
    this.note = '',
    this.noteDocument,
    this.title,
  });
  final HistoryEventType type;
  final int? periodId;
  final DateTime date;
  final String detail;
  final String? title;
  final int? noteId;
  final int? reflectionId;
  final int? practiceEntryId, cardId;
  final String? cardTitle, cardText, practiceAnswer;
  String get practiceAnswerLabel =>
      practiceAnswerLabelForHistory(practiceAnswer);
  final int? meetingOccurrenceId;
  final int? meetingMemoryId;
  final int? sponsorTopicId;
  final String? document;
  final String note;
  final String? noteDocument;
}

abstract interface class HistoryStore {
  Stream<List<HistoryPeriod>> watch();
}

abstract interface class HistoryRenaming {
  Future<void> renameEvent(HistoryEvent event, String title);
}

abstract interface class HistoryPeriodRenaming {
  Future<void> renamePeriod(int id, String title);
}

String practiceAnswerLabelForHistory(String? answer) =>
    practiceAnswerLabel(answer);

/// Exact persisted module records owned by a period, independent of filters.
class HistoryPeriodSummary {
  const HistoryPeriodSummary({
    required this.meetings,
    required this.sponsorTopics,
  });
  final int meetings, sponsorTopics;
}

abstract interface class HistoryPeriodSummaryReader {
  Future<HistoryPeriodSummary> readPeriodSummary(int periodId);
}
