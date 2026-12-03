class SponsorProfile {
  const SponsorProfile({
    required this.name,
    required this.phone,
    this.sinceLocalDate,
    this.anytime = true,
  });
  final String name, phone;
  final DateTime? sinceLocalDate;
  final bool anytime;
}

class SponsorTimeWindow {
  const SponsorTimeWindow({
    required this.weekday,
    required this.startMinute,
    required this.endMinute,
    this.enabled = true,
  });
  final int weekday, startMinute, endMinute;
  final bool enabled;
}

class SponsorBackup {
  const SponsorBackup({
    required this.id,
    required this.name,
    required this.phone,
  });
  final int id;
  final String name, phone;
}

class SponsorAppointment {
  const SponsorAppointment({
    required this.id,
    required this.localDate,
    required this.minute,
  });
  final int id, minute;
  final DateTime localDate;
}

class SponsorTopic {
  const SponsorTopic({
    required this.id,
    required this.title,
    required this.takeaway,
    required this.takeawayDocument,
    required this.createdAtUtc,
    required this.updatedAtUtc,
    required this.discussedAtUtc,
    required this.discussedPeriodId,
  });
  final int id;
  final String title, takeaway;
  final String? takeawayDocument;
  final DateTime createdAtUtc, updatedAtUtc;
  final DateTime? discussedAtUtc;
  final int? discussedPeriodId;
}

abstract interface class SponsorStore {
  Stream<SponsorProfile?> watchContact();
  Future<void> updateContact({
    String? name,
    String? phone,
    DateTime? sinceLocalDate,
    bool clearSince = false,
    bool? anytime,
  });
  Stream<List<SponsorTimeWindow>> watchAvailability();
  Future<void> setAvailability(SponsorTimeWindow window);
  Stream<List<SponsorBackup>> watchBackups();
  Future<int> saveBackup({
    int? id,
    required String name,
    required String phone,
  });
  Future<void> deleteBackup(int id);
  Stream<List<SponsorAppointment>> watchAppointments();
  Future<int> saveAppointment(DateTime day, int minute);
  Future<void> deleteAppointment(int id);
  Stream<List<SponsorTopic>> watchTopics();
  Future<int> saveTopic(String title, {int? id});
  Future<void> discussTopic(int id, String takeaway, String? document);
  Future<void> updateTakeaway(
    int id,
    String title,
    String takeaway,
    String? document,
  );
  Future<void> deleteTopic(int id);
  Future<void> clearTopics();
}
