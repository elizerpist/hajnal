import '../features/milestones/application/water_board_store.dart';
import '../features/milestones/data/water_board_repository.dart';
import '../features/sponsor/application/time_picker.dart';
import '../core/platform/time_picker.dart';
import '../features/sponsor/application/contact_picker.dart';
import '../core/platform/contact_picker.dart';
import '../features/sponsor/application/sponsor_store.dart';
import '../features/sponsor/application/contact_actions.dart';
import '../core/platform/contact_actions.dart';
import '../core/platform/external_link.dart';
import '../features/meetings/application/meeting_store.dart';
import '../features/meetings/data/meeting_repository.dart';
import '../features/history/application/history_deletion.dart';
import '../features/history/application/history_deletion_coordinator.dart';
import '../features/history/data/history_deletion_repository.dart';
import '../core/reset/application/reset_coordinator.dart';
import '../core/reset/data/platform_reset_marker.dart';
import '../core/reset/data/reset_data.dart';
import '../core/voice/application/voice_coordinator.dart';
import '../core/voice/application/voice_diagnostics.dart';
import '../core/voice/data/voice_platform.dart';
import '../core/voice/data/voice_repository.dart';
import '../features/practice/application/practice_controller.dart';
import '../features/practice/data/practice_repository.dart';
import '../features/reflection/application/reflection_store.dart';
import '../features/reflection/data/reflection_repository.dart';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../core/artwork/artwork_service.dart';
import '../core/artwork/drift_artwork_store.dart';
import '../core/database/hajnal_database.dart';
import '../core/database/history_scroll_fixture.dart';
import '../core/theme/application/style_controller.dart';
import '../core/theme/data/style_repository.dart';
import '../features/recovery/data/drift_recovery_store.dart';
import '../features/recovery/data/recovery_repository.dart';
import '../features/recovery/application/restart_recovery.dart';
import '../features/panic/application/panic_controller.dart';
import '../features/panic/data/panic_repository.dart';
import '../features/history/application/history_store.dart';
import '../features/history/data/history_repository.dart';
import '../core/platform/emergency_dialer.dart';
import '../features/onboarding/application/onboarding_store.dart';
import '../features/onboarding/data/onboarding_repository.dart';
import '../features/sponsor/data/sponsor_repository.dart';
import '../features/app_lock/application/lock_controller.dart';
import '../features/app_lock/data/biometric_adapter.dart';
import '../features/app_lock/data/lock_repository.dart';
import '../features/app_lock/data/pin_hasher.dart';
import '../features/app_lock/data/secure_lock_store.dart';
import '../core/platform/lock_guard.dart';
import 'bootstrap_controller.dart';

class AppServices {
  AppServices._(
    this.database,
    this.controller,
    this.artwork,
    this.lock,
    this.onboarding,
    this.style,
    this.panic,
    this.history,
    this.practice,
    this.reflection,
    this.voice,
    this.meetings,
    this.historyDeletion,
    this.sponsor,
    this.contactActions,
    this.waterBoard,
  );
  final HajnalDatabase database;
  final BootstrapController controller;
  final ArtworkService artwork;
  final LockController lock;
  final OnboardingStore onboarding;
  final StyleOwner style;
  final PanicController panic;
  final HistoryStore history;
  final PracticeController practice;
  final ReflectionStore reflection;
  final VoiceCoordinator voice;
  final MeetingStore meetings;
  final HistoryDeletion historyDeletion;
  final SponsorStore sponsor;
  final ContactActions contactActions;
  final WaterBoardStore waterBoard;
  ContactPicker createContactPicker() => PlatformContactPicker();
  TimePicker createTimePicker() => PlatformTimePicker();
  Future<void> openExternal(String value) => openExternalLink(value);

  static ResetCoordinator<AppServices> resetCoordinator({
    required Future<void> Function() quiesce,
  }) => ResetCoordinator<AppServices>(
    marker: PlatformResetMarker(),
    quiesce: quiesce,
    erase: () async => ResetData(
      await getApplicationSupportDirectory(),
      clearPins: const SecureLockStore().clearHajnalPins,
    ).erase(),
    reopen: open,
    validateFresh: (services) async {
      await services.controller.waitUntilReady();
      if (services.lock.error) {
        throw StateError('Fresh lock initialization failed');
      }
    },
    closeOpened: (services) => services.close(),
  );

  static Future<AppServices> open() async {
    final directory = await getApplicationSupportDirectory();
    final database = HajnalDatabase(
      NativeDatabase.createInBackground(
        File(p.join(directory.path, 'hajnal.sqlite')),
      ),
    );
    final artwork = ArtworkService(
      DriftArtworkStore(database),
      Directory(p.join(directory.path, 'artwork')),
    );
    BootstrapController? bootstrap;
    LockController? appLock;
    StyleOwner? styleOwner;
    try {
      if (historyScrollFixtureEnabled) {
        await HistoryScrollFixture.install(database, directory);
      }
      await artwork.cleanup();
      final recovery = RecoveryRepository(database);
      final recoveryStore = DriftRecoveryStore(recovery);
      final controller = BootstrapController(recoveryStore, DateTime.now);
      bootstrap = controller;
      final lock = LockController(
        LockRepository(database, const SecureLockStore(), PinHasher()),
        BiometricAdapter(),
        DeviceGuardAdapter(),
      );
      appLock = lock;
      await lock.initialize();
      final style = StyleOwner(StyleRepository(database));
      styleOwner = style;
      await style.load();
      final practiceRepository = PracticeRepository(database);
      final reflection = ReflectionRepository(database, practiceRepository);
      final diagnostics = VoiceDiagnostics();
      final voicePlatform = MobileVoicePlatform(
        directory,
        diagnostics: diagnostics,
      );
      await voicePlatform.initializeDiagnostics();
      final voice = VoiceCoordinator(
        VoiceRepository(
          database,
          reflection.afterVoiceDeletion,
          afterPanicDelete: PanicRepository(database).afterVoiceDeletion,
        ),
        voicePlatform,
        diagnostics: diagnostics,
      );
      final meetings = MeetingRepository(database);
      final sponsors = SponsorRepository(database);
      final onboarding = OnboardingRepository(database, recovery, sponsors);
      const contactActions = PlatformContactActions();
      final deletion = HistoryDeletionCoordinator(
        HistoryDeletionRepository(
          database,
          resolveDueMemoriesForPeriod: meetings.resolveDueMemoriesForPeriod,
          deleteDiscussedForPeriod: sponsors.deleteDiscussedForPeriod,
        ),
        stopAudio: voice.suspendForDeletion,
        cleanupAudio: voice.resumeAfterDeletion,
        revokeAttendance: (id) => meetings.setAttendance(id, false),
        deleteSponsorTopic: sponsors.deleteTopic,
      );
      return AppServices._(
        database,
        controller,
        artwork,
        lock,
        onboarding,
        style,
        PanicController(
          PanicRepository(database),
          RestartRecovery(recoveryStore, DateTime.now),
          const PlatformEmergencyDialer(),
          () => controller.activePeriod?.id,
          DateTime.now,
          sponsorModules: onboarding.watchModules(),
          sponsorContacts: sponsors.watchContact(),
          contactActions: contactActions,
          v2Store: PanicRepository(database, variant: SurvivalVariant.v2),
          voice: voice,
        ),
        HistoryRepository(
          database,
          includeScrollFixture: historyScrollFixtureEnabled,
        ),
        PracticeController(practiceRepository),
        reflection,
        voice,
        meetings,
        deletion,
        sponsors,
        contactActions,
        WaterBoardRepository(database),
      );
    } catch (_) {
      await Future.wait([
        artwork.close(),
        if (bootstrap != null) bootstrap.close(),
        if (appLock != null) appLock.close(),
        if (styleOwner != null) styleOwner.close(),
      ]);
      bootstrap?.dispose();
      appLock?.dispose();
      styleOwner?.dispose();
      artwork.dispose();
      await database.close();
      rethrow;
    }
  }

  Future<void>? _closing;
  bool _disposed = false;
  bool _databaseClosed = false;

  Future<void> close() {
    final active = _closing;
    if (active != null) return active;
    final future = _close();
    _closing = future;
    return future.then(
      (_) {
        _closing = null;
      },
      onError: (Object error, StackTrace stack) {
        _closing = null;
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  Future<void> _close() async {
    if (_databaseClosed) return;
    if (!_disposed) {
      await Future.wait([
        voice.close(),
        controller.close(),
        lock.close(),
        artwork.close(),
        style.close(),
        panic.close(),
        practice.close(),
      ]);
      controller.dispose();
      lock.dispose();
      artwork.dispose();
      style.dispose();
      panic.dispose();
      practice.dispose();
      _disposed = true;
    }
    await database.close();
    _databaseClosed = true;
  }
}
