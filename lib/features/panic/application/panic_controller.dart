import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/lifecycle/operation_tracker.dart';
import '../../recovery/application/restart_recovery.dart';
import '../../onboarding/application/onboarding_draft.dart';
import '../../sponsor/application/contact_actions.dart';
import '../../sponsor/application/sponsor_store.dart';
import 'emergency_dialer.dart';
import 'panic_store.dart';
import 'survival_controller.dart';

class PanicController extends ChangeNotifier {
  PanicController(
    this.store,
    this.restartRecovery,
    this.dialer,
    this.activeId,
    this.now, {
    Stream<Set<OnboardingModule>>? sponsorModules,
    Stream<SponsorProfile?>? sponsorContacts,
    this.contactActions,
  }) {
    if (sponsorModules != null) {
      _subscriptions.add(
        sponsorModules.listen(
          (modules) {
            _sponsorEnabled = modules.contains(OnboardingModule.sponsor);
            _notify();
          },
          onError: (Object _) {
            _sponsorEnabled = false;
            _notify();
          },
        ),
      );
    }
    if (sponsorContacts != null) {
      _subscriptions.add(
        sponsorContacts.listen(
          (contact) {
            _sponsor = contact;
            _notify();
          },
          onError: (Object _) {
            _sponsor = null;
            _notify();
          },
        ),
      );
    }
  }
  final PanicStore store;
  final RestartRecovery restartRecovery;
  final EmergencyDialer dialer;
  final int? Function() activeId;
  final DateTime Function() now;
  final ContactActions? contactActions;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  bool _sponsorEnabled = false;
  SponsorProfile? _sponsor;
  Future<void>? _closingSubscriptions;
  bool get sponsorEnabled => _sponsorEnabled && contactActions != null;
  SponsorProfile? get sponsor => _sponsor;
  String _motivation = '';
  bool _motivationLoading = false;
  bool _motivationFailed = false;
  bool _disposed = false;
  final _operations = OperationTracker();
  final _survivals = <SurvivalController>{};
  Object? _error;
  bool _busy = false;
  String get motivation => _motivation;
  bool get motivationLoading => _motivationLoading;
  bool get motivationFailed => _motivationFailed;
  Object? get error => _error;
  bool get busy => _busy;

  void _notify() {
    if (!_disposed && !_operations.closed) notifyListeners();
  }

  SurvivalController createSurvival() {
    if (_operations.closed) throw StateError('Panic controller is closed');
    final flow = SurvivalController(store, now, onClosed: _survivals.remove);
    _survivals.add(flow);
    return flow;
  }

  Future<void> load() => _operations.closed
      ? Future.value()
      : _operations.run(() async {
          _motivationLoading = true;
          _motivationFailed = false;
          _notify();
          try {
            _motivation = await store.motivation();
          } catch (_) {
            _motivationFailed = true;
          } finally {
            _motivationLoading = false;
            _notify();
          }
        });

  Future<bool> restart(int? expectedId) async {
    if (_busy || expectedId == null || _operations.closed) return false;
    return _operations.run(() async {
      _busy = true;
      _error = null;
      _notify();
      try {
        await restartRecovery(expectedId);
        return true;
      } catch (e) {
        _error = e;
        return false;
      } finally {
        _busy = false;
        _notify();
      }
    });
  }

  Future<ContactActionResult> contactSponsor({required bool sms}) async {
    if (!sponsorEnabled || _operations.closed) {
      return ContactActionResult.unavailable;
    }
    final actions = contactActions!;
    final number = _sponsor?.phone ?? '';
    return _operations.run(
      () => sms ? actions.sms(number) : actions.call(number),
    );
  }

  Future<bool> callEmergency() async {
    if (_operations.closed) return false;
    return _operations.run(() async {
      try {
        return await dialer.open112();
      } catch (_) {
        return false;
      }
    });
  }

  Future<void> close() {
    final pending = _operations.close();
    _closingSubscriptions ??= Future.wait(
      _subscriptions.map((subscription) => subscription.cancel()),
    );
    return Future.wait([
      pending,
      _closingSubscriptions!,
      for (final flow in _survivals.toList()) flow.close(),
    ]);
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(close());
    super.dispose();
  }
}
