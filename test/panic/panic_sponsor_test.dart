import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/features/onboarding/application/onboarding_draft.dart';
import 'package:hajnal/features/panic/application/panic_controller.dart';
import 'package:hajnal/features/recovery/application/restart_recovery.dart';
import 'package:hajnal/features/sponsor/application/contact_actions.dart';
import 'package:hajnal/features/sponsor/application/sponsor_store.dart';
import 'panic_flow_test.dart' show FakeDialer, FakeRestart;
import 'survival_controller_test.dart' show MemoryPanicStore;

class FakeContactActions implements ContactActions {
  final calls = <String>[];
  @override
  Future<ContactActionResult> call(String phone) async {
    calls.add('tel:$phone');
    return phone.isEmpty
        ? ContactActionResult.missingNumber
        : ContactActionResult.opened;
  }

  @override
  Future<ContactActionResult> sms(String phone) async {
    calls.add('sms:$phone');
    return ContactActionResult.unavailable;
  }
}

void main() {
  test(
    'sponsor actions track the live module and contact and use the shared port',
    () async {
      final modules = StreamController<Set<OnboardingModule>>.broadcast(
        sync: true,
      );
      final contacts = StreamController<SponsorProfile?>.broadcast(sync: true);
      final actions = FakeContactActions();
      final panic = PanicController(
        MemoryPanicStore(),
        RestartRecovery(FakeRestart(), DateTime.now),
        FakeDialer(),
        () => 1,
        DateTime.now,
        sponsorModules: modules.stream,
        sponsorContacts: contacts.stream,
        contactActions: actions,
      );
      expect(panic.sponsorEnabled, isFalse);
      modules.add({OnboardingModule.sponsor});
      expect(panic.sponsorEnabled, isTrue);
      expect(
        await panic.contactSponsor(sms: false),
        ContactActionResult.missingNumber,
      );
      contacts.add(const SponsorProfile(name: 'Anna', phone: '123'));
      expect(
        await panic.contactSponsor(sms: false),
        ContactActionResult.opened,
      );
      contacts.add(const SponsorProfile(name: 'Anna', phone: '456'));
      expect(
        await panic.contactSponsor(sms: true),
        ContactActionResult.unavailable,
      );
      expect(actions.calls, ['tel:', 'tel:123', 'sms:456']);
      modules.add({});
      expect(panic.sponsorEnabled, isFalse);
      expect(
        await panic.contactSponsor(sms: false),
        ContactActionResult.unavailable,
      );
      expect(actions.calls.length, 3);
      await panic.close();
      panic.dispose();
      await modules.close();
      await contacts.close();
    },
  );
}
