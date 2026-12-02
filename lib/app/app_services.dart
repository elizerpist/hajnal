import '../core/voice/application/voice_coordinator.dart';
import '../core/voice/application/voice_diagnostics.dart';
import '../core/voice/data/voice_platform.dart';
import '../core/voice/data/voice_repository.dart';
import '../core/dictation/application/dictation_coordinator.dart';
import '../core/dictation/data/dictation_platform.dart';
import '../core/dictation/data/dictation_settings_repository.dart';
import '../core/dictation/data/mobile_dictation_runtime.dart';
import '../core/dictation/data/model_runtime.dart';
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
    this.dictation,
    this._dictationRuntime,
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
  final DictationCoordinator dictation;
  final MobileDictationRuntime _dictationRuntime;

  static Future<AppServices> open({VoiceDiagnostics? diagnostics}) async {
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
    try {
      await artwork.cleanup();
      final recovery = RecoveryRepository(database);
      final recoveryStore = DriftRecoveryStore(recovery);
      final controller = BootstrapController(recoveryStore, DateTime.now);
      final lock = LockController(
        LockRepository(database, const SecureLockStore(), PinHasher()),
        BiometricAdapter(),
        DeviceGuardAdapter(),
      );
      await lock.initialize();
      final style = StyleOwner(StyleRepository(database));
      await style.load();
      final practiceRepository = PracticeRepository(database);
      final reflection = ReflectionRepository(database, practiceRepository);
      final eventLog = diagnostics ?? VoiceDiagnostics();
      final voicePlatform = MobileVoicePlatform(
        directory,
        diagnostics: eventLog,
      );
      await voicePlatform.initializeDiagnostics();
      final voice = VoiceCoordinator(
        VoiceRepository(database, reflection.afterVoiceDeletion),
        voicePlatform,
        diagnostics: eventLog,
      );
      final dictationRuntime = MobileDictationRuntime(
        voicePlatform,
        NativeModelResolver(),
        ModelRuntime(),
        NativeSystemSpeech(),
        eventLog,
      );
      final dictation = DictationCoordinator(
        DictationSettingsRepository(database),
        dictationRuntime,
        voice.microphone,
        prepareAudio: voice.interrupt,
        diagnostics: eventLog,
      );
      await dictation.load();
      return AppServices._(
        database,
        controller,
        artwork,
        lock,
        OnboardingRepository(database, recovery, SponsorRepository(database)),
        style,
        PanicController(
          PanicRepository(database),
          RestartRecovery(recoveryStore, DateTime.now),
          const PlatformEmergencyDialer(),
          () => controller.activePeriod?.id,
          DateTime.now,
        ),
        HistoryRepository(database),
        PracticeController(practiceRepository),
        reflection,
        voice,
        dictation,
        dictationRuntime,
      );
    } catch (_) {
      artwork.dispose();
      await database.close();
      rethrow;
    }
  }

  Future<void> close() async {
    await dictation.close();
    await _dictationRuntime.close();
    await voice.close();
    controller.dispose();
    lock.dispose();
    artwork.dispose();
    style.dispose();
    panic.dispose();
    practice.dispose();
    await database.close();
  }
}
