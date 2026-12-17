import 'app/backup_installation.dart';
import 'features/backup/application/backup_controller.dart';
import 'features/backup/presentation/backup_page.dart';
import 'core/theme/hajnal_theme.dart';
import 'core/platform/lock_guard.dart';
import 'app/walkable_path_factory.dart';
import 'features/milestones/application/water_board_store.dart';
import 'features/sponsor/application/time_picker.dart';
import 'features/sponsor/application/contact_picker.dart';
import 'features/sponsor/application/sponsor_store.dart';
import 'features/sponsor/application/contact_actions.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'features/meetings/application/meeting_store.dart';
import 'features/history/application/history_deletion.dart';
import 'dart:async';
import 'core/voice/application/voice_coordinator.dart';
import 'features/practice/application/practice_controller.dart';
import 'features/reflection/application/reflection_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/app_services.dart';
import 'app/application_lifecycle.dart';
import 'app/bootstrap_controller.dart';
import 'app/hajnal_app.dart';
import 'features/app_lock/application/lock_controller.dart';
import 'core/artwork/artwork_source.dart';
import 'core/platform/date_picker.dart';
import 'core/platform/ime_insets.dart';
import 'core/editor/presentation/hajnal_editor.dart';
import 'features/onboarding/application/onboarding_store.dart';
import 'core/theme/application/style_controller.dart';
import 'features/panic/application/panic_controller.dart';
import 'features/history/application/history_store.dart';

final waterBoardProvider = Provider<WaterBoardStore>(
  (ref) => throw StateError('Water board not initialized'),
);

final bootstrapProvider = Provider<BootstrapController>(
  (ref) => throw StateError('Bootstrap not initialized'),
);
final artworkProvider = Provider<ArtworkSource>(
  (ref) => throw StateError('Artwork not initialized'),
);
final lockProvider = Provider<LockController>(
  (ref) => throw StateError('Lock not initialized'),
);
final onboardingProvider = Provider<OnboardingStore>(
  (ref) => throw StateError('Onboarding not initialized'),
);
final styleProvider = Provider<StyleOwner>(
  (ref) => throw StateError('Style not initialized'),
);
final panicProvider = Provider<PanicController>(
  (ref) => throw StateError('Panic not initialized'),
);
final historyProvider = Provider<HistoryStore>(
  (ref) => throw StateError('History not initialized'),
);

final externalLinkProvider = Provider<Future<void> Function(String)>(
  (ref) => throw StateError('External link not initialized'),
);
final timePickerFactoryProvider = Provider<TimePicker Function()>(
  (ref) => throw StateError('Time picker not initialized'),
);
final contactPickerFactoryProvider = Provider<ContactPicker Function()>(
  (ref) => throw StateError('Contact picker not initialized'),
);
final sponsorProvider = Provider<SponsorStore>(
  (ref) => throw StateError('Sponsor not initialized'),
);
final contactActionsProvider = Provider<ContactActions>(
  (ref) => throw StateError('Contact actions not initialized'),
);
final meetingsProvider = Provider<MeetingStore>(
  (ref) => throw StateError('Meetings not initialized'),
);
final historyDeletionProvider = Provider<HistoryDeletion>(
  (ref) => throw StateError('Deletion not initialized'),
);

final practiceProvider = Provider<PracticeController>(
  (ref) => throw StateError('Practice not initialized'),
);
final reflectionProvider = Provider<ReflectionStore>(
  (ref) => throw StateError('Reflection not initialized'),
);
final voiceProvider = Provider<VoiceCoordinator>(
  (ref) => throw StateError('Voice not initialized'),
);

class _AppScope extends ConsumerWidget {
  const _AppScope({
    required this.onRetry,
    required this.onApplicationReset,
    required this.trackRoute,
    required this.backup,
    required this.navigatorKey,
  });
  final BackupController backup;
  final GlobalKey<NavigatorState> navigatorKey;
  final VoidCallback onRetry;
  final VoidCallback onApplicationReset;
  final void Function(Future<void>) trackRoute;
  @override
  Widget build(BuildContext context, WidgetRef ref) => HajnalImeInsets(
    stream: platformImeInsets(),
    child: HajnalApp(
      controller: ref.watch(bootstrapProvider),
      waterBoard: ref.watch(waterBoardProvider),
      createWalk: createWalkController,
      artwork: ref.watch(artworkProvider),
      picker: PlatformDatePicker(),
      lock: ref.watch(lockProvider),
      onboardingStore: ref.watch(onboardingProvider),
      style: ref.watch(styleProvider),
      panic: ref.watch(panicProvider),
      history: ref.watch(historyProvider),
      meetings: ref.watch(meetingsProvider),
      sponsor: ref.watch(sponsorProvider),
      contactActions: ref.watch(contactActionsProvider),
      createContactPicker: ref.watch(contactPickerFactoryProvider),
      createTimePicker: ref.watch(timePickerFactoryProvider),
      openExternal: ref.watch(externalLinkProvider),
      historyDeletion: ref.watch(historyDeletionProvider),
      practice: ref.watch(practiceProvider),
      reflection: ref.watch(reflectionProvider),
      voice: ref.watch(voiceProvider),
      onRetry: onRetry,
      onApplicationReset: onApplicationReset,
      trackRoute: trackRoute,
      backup: backup,
      navigatorKey: navigatorKey,
    ),
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('hu');
  PaintingBinding.instance.imageCache.maximumSize = 40;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 32 * 1024 * 1024;
  runApp(const _Root());
}

class _Root extends StatefulWidget {
  const _Root();
  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> with WidgetsBindingObserver {
  final appNavigator = GlobalKey<NavigatorState>();
  BackupController? backup;
  AppServices? backupOpened;
  bool backupDetached = false, backupObscured = false;
  AppServices? services;
  final lifecycle = ApplicationLifecycle();
  Object? error;
  bool opening = false;
  bool resetRequested = false;
  late final coordinator = AppServices.resetCoordinator(quiesce: _quiesce);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    open();
  }

  Future<void> _quiesce() async {
    if (!resetRequested && mounted) setState(() => resetRequested = true);
    if (mounted) await WidgetsBinding.instance.endOfFrame;
    await lifecycle.close();
  }

  Future<void> open() async {
    if (opening) return;
    opening = true;
    if (mounted) setState(() => error = null);
    try {
      backup ??= BackupController(
        await BackupInstallation.create(
          CallbackBackupRuntime(close: _quiesceBackup, open: _reopenBackup),
        ),
      );
      final result = resetRequested
          ? await coordinator.start()
          : await coordinator.resumeOrOpen();
      if (!mounted) {
        await result.close();
        return;
      }
      setState(() {
        services = result;
        resetRequested = false;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      opening = false;
    }
  }

  Future<void> _quiesceBackup() async {
    if (!backupDetached) {
      appNavigator.currentState?.popUntil((route) => route.isFirst);
      lifecycle.closeServices = services?.close;
      if (mounted) {
        setState(() {
          services = null;
          backupDetached = true;
        });
      }
      if (mounted) await WidgetsBinding.instance.endOfFrame;
    }
    await lifecycle.close();
    final opened = backupOpened;
    if (opened != null) {
      await opened.close();
      backupOpened = null;
    }
  }

  Future<void> _reopenBackup() async {
    final opened = await AppServices.open(skipBackupRecovery: true);
    try {
      await opened.prepareBackupReopen();
    } catch (_) {
      await opened.close();
      rethrow;
    }
    if (!mounted) {
      await opened.close();
      return;
    }
    backupOpened = opened;
    setState(() {});
  }

  void _finishBackup() {
    if (backup?.busy == true ||
        backup?.step != BackupStep.success ||
        backupOpened == null) {
      return;
    }
    setState(() {
      services = backupOpened;
      backupOpened = null;
      backupDetached = false;
      error = null;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!backupDetached || !mounted) return;
    setState(() => backupObscured = state != AppLifecycleState.resumed);
    if (state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(
          DeviceGuardAdapter().revealAfterFrame().catchError((Object _) {}),
        );
      });
    }
  }

  void reset() {
    if (opening || resetRequested) return;
    setState(() {
      lifecycle.closeServices = services?.close;
      services = null;
      resetRequested = true;
      error = null;
    });
    unawaited(open());
  }

  void retry() {
    if (opening) return;
    lifecycle.closeServices = services?.close;
    setState(() {
      services = null;
      error = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await lifecycle.close();
        if (mounted) await open();
      } catch (e) {
        if (mounted) setState(() => error = e);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(services?.close());
    unawaited(backupOpened?.close());
    backup?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (backupDetached && backup != null) {
      return MaterialApp(
        theme: hajnalTheme(),
        home: backupObscured
            ? const Scaffold(body: SizedBox.expand())
            : BackupOperationPage(
                controller: backup!,
                onDone: backupOpened == null ? null : _finishBackup,
                onRetry: () => unawaited(backup!.retryRecovery()),
              ),
      );
    }
    final current = services;
    if (current != null) {
      return ProviderScope(
        overrides: [
          bootstrapProvider.overrideWithValue(current.controller),
          waterBoardProvider.overrideWithValue(current.waterBoard),
          artworkProvider.overrideWithValue(current.artwork),
          lockProvider.overrideWithValue(current.lock),
          onboardingProvider.overrideWithValue(current.onboarding),
          styleProvider.overrideWithValue(current.style),
          panicProvider.overrideWithValue(current.panic),
          historyProvider.overrideWithValue(current.history),
          meetingsProvider.overrideWithValue(current.meetings),
          sponsorProvider.overrideWithValue(current.sponsor),
          contactActionsProvider.overrideWithValue(current.contactActions),
          timePickerFactoryProvider.overrideWithValue(current.createTimePicker),
          contactPickerFactoryProvider.overrideWithValue(
            current.createContactPicker,
          ),
          externalLinkProvider.overrideWithValue(current.openExternal),
          historyDeletionProvider.overrideWithValue(current.historyDeletion),
          practiceProvider.overrideWithValue(current.practice),
          reflectionProvider.overrideWithValue(current.reflection),
          voiceProvider.overrideWithValue(current.voice),
        ],
        child: _AppScope(
          onRetry: retry,
          onApplicationReset: reset,
          trackRoute: lifecycle.trackRoute,
          backup: backup!,
          navigatorKey: appNavigator,
        ),
      );
    }
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: error == null
              ? resetRequested
                    ? const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text('Törlés folyamatban…'),
                        ],
                      )
                    : const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      resetRequested
                          ? 'A törlés nem sikerült. Próbáld újra.'
                          : 'Az adatok nem tölthetők be.',
                    ),
                    TextButton(
                      onPressed: open,
                      child: const Text('Újrapróbálás'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
