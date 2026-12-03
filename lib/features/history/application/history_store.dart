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
  });
  final int id;
  final DateTime date;
  final String text;
  final String? document;
  final String note;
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
    this.isScrollFixture = false,
  }) : notes = List.unmodifiable(notes),
       reflections = List.unmodifiable(reflections);
  final int id;
  final DateTime start;
  final DateTime createdAt;
  final DateTime? closedAt;
  final List<HistoryNote> notes;
  final List<HistoryReflection> reflections;
  final bool isScrollFixture;
  bool get active => closedAt == null;
}

enum HistoryEventType {
  start,
  note,
  close,
  reflection;

  static const filterable = [reflection, note];
}

class HistoryEvent {
  const HistoryEvent(
    this.type,
    this.date,
    this.detail, {
    this.noteId,
    this.reflectionId,
    this.document,
    this.note = '',
    this.noteDocument,
  });
  final HistoryEventType type;
  final DateTime date;
  final String detail;
  final int? noteId;
  final int? reflectionId;
  final String? document;
  final String note;
  final String? noteDocument;
}

abstract interface class HistoryStore {
  Stream<List<HistoryPeriod>> watch();
}
