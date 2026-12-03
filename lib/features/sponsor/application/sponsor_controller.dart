import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/lifecycle/operation_tracker.dart';
import 'contact_actions.dart';
import 'sponsor_store.dart';

class SponsorController extends ChangeNotifier {
  SponsorController(this.store, this.contacts) {
    _subscriptions.add(
      store.watchContact().listen((v) {
        profile = v;
        _notify();
      }, onError: _failed),
    );
    _subscriptions.add(
      store.watchAvailability().listen((v) {
        availability = v;
        _notify();
      }, onError: _failed),
    );
    _subscriptions.add(
      store.watchBackups().listen((v) {
        backups = v;
        _notify();
      }, onError: _failed),
    );
    _subscriptions.add(
      store.watchAppointments().listen((v) {
        appointments = v;
        _notify();
      }, onError: _failed),
    );
    _subscriptions.add(
      store.watchTopics().listen((v) {
        topics = v;
        _notify();
      }, onError: _failed),
    );
  }
  final SponsorStore store;
  final ContactActions contacts;
  final _operations = OperationTracker();
  final _subscriptions = <StreamSubscription<dynamic>>[];
  SponsorProfile? profile;
  List<SponsorTimeWindow> availability = const [];
  List<SponsorBackup> backups = const [];
  List<SponsorAppointment> appointments = const [];
  List<SponsorTopic> topics = const [];
  Object? error;
  bool _disposed = false;
  bool get closed => _operations.closed;
  void _notify() {
    if (!_disposed && !closed) notifyListeners();
  }

  void _failed(Object value) {
    error = value;
    _notify();
  }

  Future<T> _run<T>(Future<T> Function() action) => _operations.run(action);
  Future<void> updateContact({
    String? name,
    String? phone,
    DateTime? sinceLocalDate,
    bool? anytime,
  }) => _run(
    () => store.updateContact(
      name: name,
      phone: phone,
      sinceLocalDate: sinceLocalDate,
      anytime: anytime,
    ),
  );
  Future<void> setAvailability(SponsorTimeWindow value) =>
      _run(() => store.setAvailability(value));
  Future<int> saveBackup({
    int? id,
    required String name,
    required String phone,
  }) => _run(() => store.saveBackup(id: id, name: name, phone: phone));
  Future<void> deleteBackup(int id) => _run(() => store.deleteBackup(id));
  Future<int> saveAppointment(DateTime day, int minute) =>
      _run(() => store.saveAppointment(day, minute));
  ({
    List<SponsorAppointment> onDay,
    List<SponsorAppointment> upcoming,
    List<SponsorAppointment> past,
    Set<DateTime> days,
  })
  appointmentGroups(DateTime now, DateTime day) {
    final sorted = List<SponsorAppointment>.of(appointments)
      ..sort((a, b) {
        final date = a.localDate.compareTo(b.localDate);
        final time = a.minute.compareTo(b.minute);
        return date != 0
            ? date
            : time != 0
            ? time
            : a.id.compareTo(b.id);
      });
    bool earlier(SponsorAppointment item) => DateTime(
      item.localDate.year,
      item.localDate.month,
      item.localDate.day,
      item.minute ~/ 60,
      item.minute % 60,
    ).isBefore(now);
    return (
      onDay: List.unmodifiable(
        sorted.where(
          (a) =>
              a.localDate.year == day.year &&
              a.localDate.month == day.month &&
              a.localDate.day == day.day,
        ),
      ),
      upcoming: List.unmodifiable(sorted.where((a) => !earlier(a))),
      past: List.unmodifiable(sorted.reversed.where(earlier)),
      days: Set.unmodifiable(
        sorted.map(
          (a) => DateTime(a.localDate.year, a.localDate.month, a.localDate.day),
        ),
      ),
    );
  }

  Future<void> deleteAppointment(int id) =>
      _run(() => store.deleteAppointment(id));
  Future<int> saveTopic(String title, {int? id}) =>
      _run(() => store.saveTopic(title, id: id));
  Future<void> discussTopic(int id, String text, String? document) =>
      _run(() => store.discussTopic(id, text, document));
  Future<void> updateTakeaway(
    int id,
    String title,
    String text,
    String? document,
  ) => _run(() => store.updateTakeaway(id, title, text, document));
  Future<void> deleteTopic(int id) => _run(() => store.deleteTopic(id));
  Future<void> clearTopics() => _run(store.clearTopics);
  Future<ContactActionResult> call(String phone) =>
      _run(() => contacts.call(phone));
  Future<ContactActionResult> sms(String phone) =>
      _run(() => contacts.sms(phone));
  Future<void>? _closing;
  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    final pending = _operations.close();
    for (final s in _subscriptions) {
      await s.cancel();
    }
    await pending;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(close());
    super.dispose();
  }
}
