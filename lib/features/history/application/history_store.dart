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
  const HistoryMeeting(this.occurrenceId, this.date, this.name);
  final int occurrenceId;
  final DateTime date;
  final String name;
}

class HistoryNote {
  const HistoryNote(this.id, this.text, this.createdAt, {this.document});
  final int id;
  final String text;
  final DateTime createdAt;
  final String? document;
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

class HistoryPeriod {
  HistoryPeriod({
    required this.id,
    required this.start,
    required this.createdAt,
    required this.closedAt,
    required List<HistoryNote> notes,
    List<HistoryReflection> reflections = const [],
    List<HistoryMeeting> meetings = const [],
    List<HistorySponsorTopic> sponsorTopics = const [],
    this.isScrollFixture = false,
  }) : notes = List.unmodifiable(notes),
       reflections = List.unmodifiable(reflections),
       meetings = List.unmodifiable(meetings),
       sponsorTopics = List.unmodifiable(sponsorTopics);
  final int id;
  final DateTime start;
  final DateTime createdAt;
  final DateTime? closedAt;
  final List<HistoryNote> notes;
  final List<HistoryReflection> reflections;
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
  sponsor;

  static const filterable = [reflection, note, meeting, sponsor];
}

class HistoryEvent {
  const HistoryEvent(
    this.type,
    this.date,
    this.detail, {
    this.noteId,
    this.reflectionId,
    this.meetingOccurrenceId,
    this.sponsorTopicId,
    this.document,
    this.note = '',
    this.noteDocument,
    this.title,
  });
  final HistoryEventType type;
  final DateTime date;
  final String detail;
  final String? title;
  final int? noteId;
  final int? reflectionId;
  final int? meetingOccurrenceId;
  final int? sponsorTopicId;
  final String? document;
  final String note;
  final String? noteDocument;
}

abstract interface class HistoryStore {
  Stream<List<HistoryPeriod>> watch();
}
