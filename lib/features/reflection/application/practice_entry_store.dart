class PracticeAnswerRequired implements Exception {
  const PracticeAnswerRequired();

  String get message => 'Írd le, hogyan sikerült alkalmaznod a gyakorlatot.';

  @override
  String toString() => message;
}

String practiceAnswerLabel(String? answer) => switch (answer) {
  'applied' => 'Sikerült alkalmaznom',
  'not_applied' => 'Ma nem alkalmaztam',
  'remembered' => 'Eszembe jutott',
  'attempted' => 'Megpróbáltam',
  'no_opportunity' => 'Ma nem volt rá alkalom',
  _ => answer ?? '',
};

/// A saved practice belongs to a period/day, independently of daily reflections
/// and of the mutable card definition. Unknown legacy source IDs stay unknown.
class PracticeEntry {
  const PracticeEntry({
    required this.id,
    required this.periodId,
    required this.date,
    required this.cardText,
    this.cardId,
    this.snapshotTitle,
    this.answer,
    this.note = '',
    this.noteDocument,
    this.title,
    this.completed = false,
  });
  final int id, periodId;
  final DateTime date;
  final int? cardId;
  final String cardText;
  final String? snapshotTitle, answer, noteDocument, title;
  final String note;
  final bool completed;
  bool get hasContent => answer != null || note.trim().isNotEmpty;
  PracticeEntry copyWith({
    String? answer,
    String? note,
    String? noteDocument,
    String? title,
    bool clearTitle = false,
    bool? completed,
  }) => PracticeEntry(
    id: id,
    periodId: periodId,
    date: date,
    cardId: cardId,
    snapshotTitle: snapshotTitle,
    cardText: cardText,
    answer: answer ?? this.answer,
    note: note ?? this.note,
    noteDocument: noteDocument ?? this.noteDocument,
    title: clearTitle ? null : title ?? this.title,
    completed: completed ?? this.completed,
  );
}

abstract interface class PracticeEntryStore {
  Future<PracticeEntry> openById(int id);
  Future<void> saveDraft(PracticeEntry entry);
  Future<void> save(PracticeEntry entry);
  Future<void> rename(int id, String title);
  Future<void> delete(int id);
}
