import 'dart:convert';

import 'survival_reassessment.dart';

export 'survival_reassessment.dart';

class SurvivalSession {
  const SurvivalSession({
    required this.startedAt,
    DateTime? stepStartedAt,
    this.step = 0,
    this.reassessment = Reassessment.none,
    this.water,
    this.environment,
    this.note = '',
    this.noteDocument,
    this.title,
    this.draftNoteId,
    this.savedNoteId,
    this.breathingPaused = false,
    this.localDate,
    this.routeToken,
    this.noteRevision = 0,
  }) : stepStartedAt = stepStartedAt ?? startedAt;

  final DateTime startedAt;
  final DateTime stepStartedAt;
  final int step;
  final Reassessment reassessment;
  final String? water, environment;
  final String note;
  final String? noteDocument;
  final String? title;
  final int? draftNoteId;
  final int? savedNoteId;
  final bool breathingPaused;
  final String? localDate, routeToken;
  final int noteRevision;

  Duration remaining(DateTime now) {
    final seconds = 900 - now.difference(startedAt).inSeconds;
    return Duration(seconds: seconds.clamp(0, 900));
  }

  SurvivalSession copyWith({
    int? step,
    Reassessment? reassessment,
    String? water,
    String? environment,
    String? note,
    String? noteDocument,
    String? title,
    int? draftNoteId,
    int? savedNoteId,
    bool? breathingPaused,
    DateTime? stepStartedAt,
    String? localDate,
    String? routeToken,
    int? noteRevision,
  }) => SurvivalSession(
    startedAt: startedAt,
    localDate: localDate ?? this.localDate,
    routeToken: routeToken ?? this.routeToken,
    noteRevision: noteRevision ?? this.noteRevision,
    stepStartedAt: stepStartedAt ?? this.stepStartedAt,
    step: step ?? this.step,
    reassessment: reassessment ?? this.reassessment,
    water: water ?? this.water,
    environment: environment ?? this.environment,
    note: note ?? this.note,
    noteDocument: noteDocument ?? this.noteDocument,
    title: title ?? this.title,
    draftNoteId: draftNoteId ?? this.draftNoteId,
    savedNoteId: savedNoteId ?? this.savedNoteId,
    breathingPaused: breathingPaused ?? this.breathingPaused,
  );

  Map<String, Object?> toJson() => {
    'version': 1,
    if (localDate != null) 'localDate': localDate,
    if (routeToken != null) 'routeToken': routeToken,
    'noteRevision': noteRevision,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'stepStartedAt': stepStartedAt.toUtc().toIso8601String(),
    'step': step,
    'reassessment': reassessment.name,
    'water': water,
    'environment': environment,
    'note': note,
    if (title != null) 'title': title,
    if (draftNoteId != null) 'draftNoteId': draftNoteId,
    if (savedNoteId != null) 'savedNoteId': savedNoteId,
    if (noteDocument != null) 'noteDocument': jsonDecode(noteDocument!),
    'breathingPaused': breathingPaused,
  };

  factory SurvivalSession.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1 ||
        json['step'] is! int ||
        (json['step'] as int) < 0 ||
        (json['step'] as int) > 6) {
      throw const FormatException('Invalid survival session');
    }
    return SurvivalSession(
      startedAt: DateTime.parse(json['startedAt'] as String),
      localDate: json['localDate'] as String?,
      routeToken: json['routeToken'] as String?,
      noteRevision: json['noteRevision'] as int? ?? 0,
      stepStartedAt: DateTime.parse(
        (json['stepStartedAt'] ?? json['startedAt']) as String,
      ),
      step: json['step'] as int,
      reassessment: Reassessment.values.byName(json['reassessment'] as String),
      water: json['water'] as String?,
      environment: json['environment'] as String?,
      note: json['note'] as String? ?? '',
      title: json['title'] as String?,
      draftNoteId: json['draftNoteId'] as int?,
      savedNoteId: json['savedNoteId'] as int?,
      noteDocument: json['noteDocument'] == null
          ? null
          : jsonEncode(json['noteDocument']),
      breathingPaused: json['breathingPaused'] as bool? ?? false,
    );
  }
}
