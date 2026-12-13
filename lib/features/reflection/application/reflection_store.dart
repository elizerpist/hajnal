import '../../practice/application/practice_store.dart';

class ReflectionEntry {
  const ReflectionEntry({
    required this.id,
    required this.periodId,
    required this.date,
    this.mood,
    this.prompt = 'best',
    this.title,
    this.text = '',
    this.textDocument,
    this.noteDocument,
    this.snapshot,
    this.observation,
    this.note = '',
    this.completed = false,
  });
  final int id, periodId;
  final DateTime date;
  final int? mood;
  final String prompt, text, note;
  final String? title, textDocument, noteDocument;
  final PracticeSnapshot? snapshot;
  final String? observation;
  final bool completed;
  bool get hasContent =>
      mood != null ||
      text.trim().isNotEmpty ||
      observation != null ||
      note.trim().isNotEmpty;
  ReflectionEntry copyWith({
    int? mood,
    bool clearMood = false,
    String? prompt,
    String? title,
    String? text,
    String? textDocument,
    String? noteDocument,
    PracticeSnapshot? snapshot,
    bool clearSnapshot = false,
    String? observation,
    bool clearObservation = false,
    String? note,
    bool? completed,
  }) => ReflectionEntry(
    id: id,
    periodId: periodId,
    date: date,
    mood: clearMood ? null : mood ?? this.mood,
    prompt: prompt ?? this.prompt,
    title: title ?? this.title,
    text: text ?? this.text,
    textDocument: textDocument ?? this.textDocument,
    noteDocument: noteDocument ?? this.noteDocument,
    snapshot: clearSnapshot ? null : snapshot ?? this.snapshot,
    observation: clearObservation ? null : observation ?? this.observation,
    note: note ?? this.note,
    completed: completed ?? this.completed,
  );
}

class ReflectionPracticeAnswer {
  const ReflectionPracticeAnswer({
    required this.reflectionId,
    required this.cardId,
    required this.cardText,
    this.title,
    this.observation,
    this.note = '',
    this.noteDocument,
  });
  final int reflectionId, cardId;
  final String cardText, note;
  final String? title, observation, noteDocument;
  bool get hasContent => observation != null || note.trim().isNotEmpty;
  ReflectionPracticeAnswer copyWith({
    String? observation,
    bool clearObservation = false,
    String? note,
    String? noteDocument,
  }) => ReflectionPracticeAnswer(
    reflectionId: reflectionId,
    cardId: cardId,
    cardText: cardText,
    title: title,
    observation: clearObservation ? null : observation ?? this.observation,
    note: note ?? this.note,
    noteDocument: noteDocument ?? this.noteDocument,
  );
}

class ReflectionPracticeView {
  const ReflectionPracticeView({
    required this.live,
    this.activeCard,
    this.answers = const [],
  });
  final bool live;
  final PracticeCard? activeCard;
  final List<ReflectionPracticeAnswer> answers;
}

abstract interface class ReflectionStore {
  Stream<bool> watchEnabled();
  Future<ReflectionEntry> open(int periodId, DateTime date);
  Future<ReflectionEntry> openById(int id);
  Future<ReflectionPracticeView> loadPractice(int reflectionId);
  Future<void> savePracticeAnswer(
    int reflectionId,
    ReflectionPracticeAnswer answer,
  );
  Future<void> saveDraft(ReflectionEntry entry);
  Future<void> finish(ReflectionEntry entry);
}
