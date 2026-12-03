class MeetingDraft {
  const MeetingDraft({
    required this.name,
    required this.startDay,
    required this.startMinute,
    required this.endMinute,
    this.weekdays = const {},
    this.online = false,
    this.location = '',
    this.address = '',
    this.link = '',
    this.closed = false,
  });
  final String name;
  final DateTime startDay;
  final int startMinute, endMinute;

  /// ISO weekdays 1 (Monday) through 7 (Sunday); empty means one meeting.
  final Set<int> weekdays;
  final bool online, closed;
  final String location, address, link;
}

class MeetingOccurrence {
  const MeetingOccurrence({
    required this.meetingId,
    required this.meeting,
    required this.day,
    required this.startMinute,
    required this.endMinute,
    this.id,
    this.attended = false,
    this.memoryId,
    this.periodId,
    this.body = '',
    this.bodyDocument,
  });
  final int meetingId;
  final MeetingDraft meeting;
  final DateTime day;
  final int startMinute, endMinute;
  final int? id, memoryId, periodId;
  final bool attended;
  final String body;
  final String? bodyDocument;
  DateTime get startsAt => DateTime(
    day.year,
    day.month,
    day.day,
  ).add(Duration(minutes: startMinute));
}

abstract interface class MeetingStore {
  /// Half-open local calendar range; recurring meetings are expanded only here.
  Stream<List<MeetingOccurrence>> watchRange(DateTime start, DateTime end);
  Stream<MeetingOccurrence?> watchOccurrence(int id);
  Future<MeetingOccurrence> getOccurrence(int id);
  Future<int> saveMeeting(MeetingDraft draft, {int? id});
  Future<int> ensureOccurrence(int meetingId, DateTime day);
  Future<void> setAttendance(int occurrenceId, bool attended);
  Future<int> ensureMemory(int occurrenceId);
  Future<int> saveMemory(
    int occurrenceId,
    String text,
    String? document, {
    required int expectedMemoryId,
  });
}
