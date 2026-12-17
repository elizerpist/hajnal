import '../features/backup/application/backup_controller.dart';
import '../features/backup/presentation/backup_page.dart';
import '../features/reflection/application/practice_entry_controller.dart';
import '../features/reflection/presentation/practice_entry_page.dart';
import '../features/panic/presentation/survival_v2_page.dart';
import '../features/walkable_path/application/walk_controller.dart';
import '../features/walkable_path/presentation/walk_page.dart';
import '../features/milestones/application/water_board_store.dart';
import '../features/milestones/application/water_controller.dart';
import '../features/milestones/application/board_diagnostics.dart';
import '../features/milestones/application/water_entry_diagnostics.dart';
import '../features/milestones/application/water_entry_coordinator.dart';
import '../features/milestones/presentation/water_page.dart';
import '../features/milestones/presentation/board_capture_resources.dart';
import 'package:flutter/foundation.dart'
    show kProfileMode, kReleaseMode, defaultTargetPlatform;
import '../features/milestones/presentation/forest_picture_catalog.dart';
import '../features/sponsor/application/time_picker.dart';
import '../features/sponsor/application/sponsor_store.dart';
import '../features/sponsor/application/contact_actions.dart';
import '../features/sponsor/application/sponsor_controller.dart';
import '../features/sponsor/presentation/sponsor_page.dart';
import '../features/sponsor/application/contact_picker.dart';
import '../features/meetings/application/meeting_store.dart';
import '../features/meetings/application/meetings_controller.dart';
import '../features/meetings/presentation/meetings_page.dart';
import '../features/meetings/presentation/meeting_detail.dart';
import '../features/history/application/history_deletion.dart';
import '../core/voice/application/voice_coordinator.dart';
import '../core/voice/application/voice_diagnostics.dart';
import '../features/practice/application/practice_controller.dart';
import '../features/reflection/application/reflection_store.dart';
import '../features/reflection/application/reflection_controller.dart';
import '../features/reflection/presentation/reflection_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'dart:async';
import '../features/onboarding/application/date_picker.dart';
import '../features/onboarding/application/onboarding_controller.dart';
import '../features/onboarding/application/onboarding_store.dart';
import '../core/theme/application/style_controller.dart';
import '../core/theme/hajnal_theme.dart';
import '../core/theme/presentation/style_editor.dart';
import '../core/artwork/artwork_source.dart';
import '../features/dashboard/presentation/dashboard.dart';
import '../features/onboarding/presentation/onboarding.dart';
import 'bootstrap_controller.dart';
import '../features/app_lock/application/lock_controller.dart';
import '../features/app_lock/presentation/lock_gate.dart';
import '../features/app_lock/presentation/lock_settings.dart';
import '../features/panic/application/panic_controller.dart';
import '../features/panic/presentation/panic_page.dart';
import '../features/history/application/history_store.dart';
import '../features/history/application/history_controller.dart';
import '../features/history/presentation/history_page.dart';

class HajnalApp extends StatefulWidget {
  const HajnalApp({
    super.key,
    required this.controller,
    required this.picker,
    this.artwork,
    this.onRetry,
    this.onApplicationReset,
    this.trackRoute,
    this.lock,
    this.onboardingStore,
    this.style,
    this.panic,
    this.history,
    this.meetings,
    this.sponsor,
    this.contactActions,
    this.createContactPicker,
    this.createTimePicker,
    this.openExternal,
    this.historyDeletion,
    this.practice,
    this.reflection,
    this.voice,
    this.waterBoard,
    this.createWalk,
    this.waterEntryDiagnostics,
    this.backup,
    this.navigatorKey,
  });
  final BootstrapController controller;
  final DatePicker picker;
  final ArtworkSource? artwork;
  final VoidCallback? onRetry;
  final VoidCallback? onApplicationReset;
  final void Function(Future<void>)? trackRoute;
  final LockController? lock;
  final OnboardingStore? onboardingStore;
  final StyleOwner? style;
  final PanicController? panic;
  final HistoryStore? history;
  final MeetingStore? meetings;
  final SponsorStore? sponsor;
  final ContactActions? contactActions;
  final ContactPicker Function()? createContactPicker;
  final TimePicker Function()? createTimePicker;
  final Future<void> Function(String)? openExternal;
  final HistoryDeletion? historyDeletion;
  final PracticeController? practice;
  final ReflectionStore? reflection;
  final VoiceCoordinator? voice;
  final WaterBoardStore? waterBoard;
  final WalkController Function()? createWalk;
  final WaterEntryDiagnostics? waterEntryDiagnostics;
  final BackupController? backup;
  final GlobalKey<NavigatorState>? navigatorKey;
  @override
  State<HajnalApp> createState() => _HajnalAppState();
}

class _HajnalAppState extends State<HajnalApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.lock?.addListener(_voiceLockChanged);
    widget.controller.tracker.resume();
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      widget.lock?.background();
    } else if (state == AppLifecycleState.inactive) {
      widget.lock?.inactive();
    } else {
      _revealAfterFrame();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.tracker.resume();
      widget.lock?.resumed();
      _revealAfterFrame();
    } else {
      widget.controller.tracker.pause();
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden ||
          state == AppLifecycleState.detached) {
        widget.lock?.background();
      } else {
        widget.lock?.inactive();
      }
    }
  }

  void _voiceLockChanged() {
    if (widget.lock?.locked == true) {
      unawaited(widget.voice?.interrupt(VoiceOutcome.appLock));
    }
  }

  void _revealAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.lock != null) {
        unawaited(widget.lock!.revealAfterFrame().catchError((Object _) {}));
      }
    });
  }

  @override
  Future<bool> didPopRoute() async =>
      widget.lock?.locked == true || widget.lock?.obscured == true;

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) =>
      widget.lock?.locked == true || widget.lock?.obscured == true;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.lock?.removeListener(_voiceLockChanged);
    widget.controller.tracker.pause();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.style == null
      ? _app(hajnalTheme())
      : ListenableBuilder(
          listenable: widget.style!,
          builder: (context, _) =>
              _app(hajnalTheme(widget.style!.current.definitions)),
        );

  Widget _app(ThemeData theme) => MaterialApp(
    title: 'Hajnal',
    navigatorKey: widget.navigatorKey,
    debugShowCheckedModeBanner: false,
    locale: const Locale('hu'),
    supportedLocales: const [Locale('hu')],
    localizationsDelegates: const [
      FlutterQuillLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    theme: theme,
    builder: (context, child) => widget.lock == null
        ? child!
        : LockGate(controller: widget.lock!, child: child!),
    home: _Bootstrap(
      controller: widget.controller,
      picker: widget.picker,
      artwork: widget.artwork,
      onRetry: widget.onRetry,
      onApplicationReset: widget.onApplicationReset,
      trackRoute: widget.trackRoute,
      lock: widget.lock,
      onboardingStore: widget.onboardingStore,
      style: widget.style,
      panic: widget.panic,
      history: widget.history,
      meetings: widget.meetings,
      sponsor: widget.sponsor,
      contactActions: widget.contactActions,
      createContactPicker: widget.createContactPicker,
      createTimePicker: widget.createTimePicker,
      openExternal: widget.openExternal,
      historyDeletion: widget.historyDeletion,
      practice: widget.practice,
      reflection: widget.reflection,
      voice: widget.voice,
      waterBoard: widget.waterBoard,
      createWalk: widget.createWalk,
      waterEntryDiagnostics: widget.waterEntryDiagnostics,
      backup: widget.backup,
    ),
  );
}

class _Bootstrap extends StatefulWidget {
  const _Bootstrap({
    required this.controller,
    required this.picker,
    this.artwork,
    this.onRetry,
    this.onApplicationReset,
    this.trackRoute,
    this.lock,
    this.onboardingStore,
    this.style,
    this.panic,
    this.history,
    this.meetings,
    this.sponsor,
    this.contactActions,
    this.createContactPicker,
    this.createTimePicker,
    this.openExternal,
    this.historyDeletion,
    this.practice,
    this.reflection,
    this.voice,
    this.waterBoard,
    this.createWalk,
    this.waterEntryDiagnostics,
    this.backup,
  });
  final BootstrapController controller;
  final DatePicker picker;
  final ArtworkSource? artwork;
  final VoidCallback? onRetry;
  final VoidCallback? onApplicationReset;
  final void Function(Future<void>)? trackRoute;
  final LockController? lock;
  final OnboardingStore? onboardingStore;
  final StyleOwner? style;
  final PanicController? panic;
  final HistoryStore? history;
  final MeetingStore? meetings;
  final SponsorStore? sponsor;
  final ContactActions? contactActions;
  final ContactPicker Function()? createContactPicker;
  final TimePicker Function()? createTimePicker;
  final Future<void> Function(String)? openExternal;
  final HistoryDeletion? historyDeletion;
  final PracticeController? practice;
  final ReflectionStore? reflection;
  final VoiceCoordinator? voice;
  final WaterBoardStore? waterBoard;
  final WalkController Function()? createWalk;
  final WaterEntryDiagnostics? waterEntryDiagnostics;
  final BackupController? backup;
  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  bool _waterOpen = false;
  late final WaterEntryDiagnostics _entryDiagnostics =
      widget.waterEntryDiagnostics ?? WaterEntryDiagnostics();
  final BoardCaptureResources _entryCaptureResources = BoardCaptureResources();

  @override
  void initState() {
    super.initState();
    _entryDiagnostics.decorateHeader = (header) {
      final size = MediaQuery.sizeOf(context);
      final refresh = View.of(context).display.refreshRate;
      return {
        ...header,
        'buildMode': kProfileMode
            ? 'profile'
            : kReleaseMode
            ? 'release'
            : 'debug',
        'platform': defaultTargetPlatform.name,
        'refreshRate': refresh,
        if (refresh > 0) 'vsyncBudget_us': (1000000 / refresh).round(),
        'screenDp': [size.width, size.height],
        'renderer': _entryDiagnostics.usePreparedTerrain
            ? 'prepared'
            : 'legacy',
        'artworkTheme': 'classic',
      };
    };
    _entryDiagnostics.onStarted = _entryCaptureResources.start;
    _entryDiagnostics.onStopped = _entryCaptureResources.stop;
  }

  AssetBundle? _waterBundle;
  bool? _waterPicturesScheduled;
  ForestPictureCatalog? _waterPictures;

  @override
  void dispose() {
    _entryDiagnostics.dispose();
    _entryCaptureResources.stop();
    _waterPictures?.dispose();
    super.dispose();
  }

  bool _walkOpen = false;
  void _openWalk() {
    if (_walkOpen || widget.createWalk == null) return;
    _walkOpen = true;
    final controller = widget.createWalk!();
    final route = MaterialPageRoute<void>(
      builder: (_) => WalkPage(controller: controller),
    );
    final popped = Navigator.of(context).push(route);
    final completed = popped.whenComplete(() async {
      controller.beginClose();
      await route.completed;
      controller.dispose();
      _walkOpen = false;
    });
    widget.trackRoute?.call(completed);
  }

  void _openWater() {
    final store = widget.waterBoard;
    if (_waterOpen || store == null) return;
    _waterOpen = true;
    final bundle = DefaultAssetBundle.of(context);
    if (!identical(_waterBundle, bundle) ||
        _waterPicturesScheduled != _entryDiagnostics.usePreparedTerrain) {
      _waterPictures?.dispose();
      _waterBundle = bundle;
      _waterPicturesScheduled = _entryDiagnostics.usePreparedTerrain;
      _waterPictures = ForestPictureCatalog(
        bundle: bundle,
        maximumPictures: 128,
        scheduled: _entryDiagnostics.usePreparedTerrain,
      );
    }
    final diagnostics = _entryDiagnostics.takeArmed() ?? BoardDiagnostics();
    final openingOperation = diagnostics.accept('open');
    diagnostics.event('navigation', 'route_start', op: openingOperation);
    final coordinator = WaterEntryCoordinator(
      store,
      diagnostics,
      openingOperation,
    );
    final legacyController = _entryDiagnostics.usePreparedTerrain
        ? null
        : coordinator.start();
    final route = Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => legacyController != null
                ? WaterPage(
                    controller: legacyController,
                    diagnostics: diagnostics,
                    openingOperation: openingOperation,
                    pictures: _waterPictures,
                    usePreparedTerrain: false,
                  )
                : _WaterEntryShell(
                    coordinator: coordinator,
                    diagnostics: diagnostics,
                    openingOperation: openingOperation,
                    pictures: _waterPictures,
                    usePreparedTerrain: _entryDiagnostics.usePreparedTerrain,
                  ),
          ),
        )
        .whenComplete(() async {
          await coordinator.close();
          _waterOpen = false;
        });
    widget.trackRoute?.call(route);
  }

  bool _reflectionOpen = false;
  final _reflectionFocusPreferences = ReflectionFocusPreferences();
  void _openReflection([int? id]) {
    final store = widget.reflection;
    final periodId = widget.controller.activePeriod?.id;
    if (_reflectionOpen || store == null || (id == null && periodId == null)) {
      return;
    }
    _reflectionOpen = true;
    final controller = ReflectionController(
      store,
      voice: widget.voice,
      focusPreferences: _reflectionFocusPreferences,
    );
    final opening = id == null
        ? controller.open(periodId!, DateTime.now())
        : controller.openById(id);
    final route = Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => ReflectionPage(
              controller: controller,
              practiceController: widget.practice,
              writingOnly: id != null,
            ),
          ),
        )
        .whenComplete(() async {
          await opening;
          await controller.close();
          controller.dispose();
          _reflectionOpen = false;
        });
    widget.trackRoute?.call(route);
  }

  bool _first = true;
  bool _onboardingOpen = false;
  void _openOnboarding() {
    final store = widget.onboardingStore;
    if (_onboardingOpen || store == null) return;
    _onboardingOpen = true;
    final flow = OnboardingController(
      store,
      DateTime.now,
      dayChanges: widget.controller.tracker.calendarDay,
    );
    final route = Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => Onboarding(
              controller: flow,
              onRestore: widget.backup == null
                  ? null
                  : () => _openBackup(importOnly: true),
            ),
          ),
        )
        .whenComplete(() async {
          await flow.close();
          flow.dispose();
          _onboardingOpen = false;
        });
    widget.trackRoute?.call(route);
  }

  Future<void> _openBackup({bool importOnly = false}) async {
    final backup = widget.backup;
    if (backup == null ||
        backup.busy ||
        widget.lock?.locked == true ||
        widget.lock?.obscured == true) {
      return;
    }
    await backup.cancel();
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => BackupPage(controller: backup)),
    );
    if (importOnly) unawaited(backup.pickImport());
  }

  void _openLockSettings() {
    final lock = widget.lock;
    if (lock == null || lock.locked) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LockSettingsPage(controller: lock),
      ),
    );
  }

  void _openStyle() {
    final owner = widget.style;
    if (owner == null) return;
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => StyleEditor(owner: owner)));
  }

  void _openMeetingFromHistory(int occurrenceId, int memoryId) {
    final opening = _openMeetingFromHistoryRoute(occurrenceId, memoryId);
    widget.trackRoute?.call(opening);
  }

  Future<void> _openMeetingFromHistoryRoute(
    int occurrenceId,
    int memoryId,
  ) async {
    final store = widget.meetings;
    if (store == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MeetingMemoryPage(
          store: store,
          occurrenceId: occurrenceId,
          expectedMemoryId: memoryId,
          voice: widget.voice,
          trackRoute: widget.trackRoute,
        ),
      ),
    );
  }

  bool _sponsorOpen = false;
  void _openSponsor() {
    final store = widget.sponsor;
    final actions = widget.contactActions;
    final createPicker = widget.createContactPicker;
    if (_sponsorOpen ||
        store == null ||
        actions == null ||
        createPicker == null) {
      return;
    }
    _sponsorOpen = true;
    final controller = SponsorController(store, actions);
    final picker = createPicker();
    final timePicker = widget.createTimePicker?.call();
    final route = Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => SponsorPage(
              controller: controller,
              picker: picker,
              datePicker: widget.picker,
              timePicker: timePicker,
            ),
          ),
        )
        .whenComplete(() async {
          picker.dispose();
          await controller.close();
          controller.dispose();
          _sponsorOpen = false;
        });
    widget.trackRoute?.call(route);
  }

  bool _meetingsOpen = false;
  void _openMeetings() {
    final store = widget.meetings;
    if (_meetingsOpen || store == null) return;
    _meetingsOpen = true;
    final controller = MeetingsController(store);
    final route = Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => MeetingsPage(
              controller: controller,
              voice: widget.voice,
              openExternal: widget.openExternal ?? (_) async {},
              trackRoute: widget.trackRoute,
            ),
          ),
        )
        .whenComplete(() async {
          await controller.close();
          controller.dispose();
          _meetingsOpen = false;
        });
    widget.trackRoute?.call(route);
  }

  bool _practiceEntryOpen = false;
  void _openPracticeEntry(int id) {
    final opening = _openPracticeEntryRoute(id);
    widget.trackRoute?.call(opening);
  }

  Future<void> _openPracticeEntryRoute(int id) async {
    final store = widget.reflection;
    if (_practiceEntryOpen || store is! ReflectionPracticeEntryProvider) return;
    _practiceEntryOpen = true;
    final controller = PracticeEntryController(
      (store as ReflectionPracticeEntryProvider).practiceEntries,
    );
    try {
      await controller.openById(id);
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PracticeEntryPage(
            controller: controller,
            focusPreferences: _reflectionFocusPreferences,
          ),
        ),
      );
    } finally {
      await controller.close();
      controller.dispose();
      _practiceEntryOpen = false;
    }
  }

  bool _panicNoteOpen = false;
  void _openPanicNote(int id) {
    final opening = _openPanicNoteRoute(id);
    widget.trackRoute?.call(opening);
  }

  Future<void> _openPanicNoteRoute(int id) async {
    final panic = widget.panic;
    if (_panicNoteOpen || panic == null) return;
    _panicNoteOpen = true;
    try {
      final flow = await panic.openSavedNote(id);
      if (flow == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('A pánikjegyzet nem tölthető be.')),
          );
        }
        return;
      }
      if (!mounted) {
        await flow.close();
        flow.dispose();
        return;
      }
      try {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => SurvivalV2Page(
              controller: flow,
              panic: panic,
              focusPreferences: _reflectionFocusPreferences,
            ),
          ),
        );
      } finally {
        await flow.close();
      }
    } finally {
      _panicNoteOpen = false;
    }
  }

  bool _panicOpen = false;
  bool _historyOpen = false;
  void _openHistory() {
    final history = widget.history;
    if (_historyOpen || history == null) return;
    _historyOpen = true;
    final controller = HistoryController(
      history,
      DateTime.now,
      modules: widget.onboardingStore?.watchModules(),
      deletion: widget.historyDeletion,
      renaming: history is HistoryRenaming ? history as HistoryRenaming : null,
      periodRenaming: history is HistoryPeriodRenaming
          ? history as HistoryPeriodRenaming
          : null,
    );
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => HistoryPage(
              controller: controller,
              onPractice: _openPracticeEntry,
              voice: widget.voice,
              onPanicNote: _openPanicNote,
              onReflection: _openReflection,
              onMeeting: _openMeetingFromHistory,
            ),
          ),
        )
        .whenComplete(() {
          controller.dispose();
          _historyOpen = false;
        });
  }

  void _openPanic() {
    final panic = widget.panic;
    if (_panicOpen || panic == null) return;
    _panicOpen = true;
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => PanicPage(
              controller: panic,
              focusPreferences: _reflectionFocusPreferences,
            ),
          ),
        )
        .whenComplete(() => _panicOpen = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final controller = widget.controller;
      if (controller.loading) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (controller.error != null) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Az adatok nem tölthetők be.'),
                TextButton(
                  onPressed: widget.onRetry ?? controller.retry,
                  child: const Text('Újrapróbálás'),
                ),
              ],
            ),
          ),
        );
      }
      if (_first) {
        _first = false;
        if (controller.startDate == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openOnboarding();
          });
        }
      }
      final dashboard = Dashboard(
        controller: controller,
        onOnboarding: _openOnboarding,
        modules: widget.onboardingStore?.watchModules(),
        onMeetings: widget.meetings == null ? null : _openMeetings,
        onSponsor: widget.sponsor == null || widget.createContactPicker == null
            ? null
            : _openSponsor,
        onLockSettings: widget.lock == null ? null : _openLockSettings,
        onBackup: widget.backup == null ? null : () => _openBackup(),
        onStyle: widget.style == null ? null : _openStyle,
        onApplicationReset: widget.onApplicationReset,
        artwork: widget.artwork,
        onPanic: widget.panic == null ? null : _openPanic,
        onHistory: widget.history == null ? null : _openHistory,
        practice: widget.practice,
        reflection: widget.reflection,
        onMilestones: widget.waterBoard == null ? null : _openWater,
        onWalkablePath: widget.createWalk == null ? null : _openWalk,
        onMilestonesPointerDown: (event) => _entryDiagnostics.armed
            ?.pointerDown('open', event.pointer, event.timeStamp, const {}),
        onMilestonesPointerUp: (event) =>
            _entryDiagnostics.armed?.pointerUp(event.pointer, event.timeStamp),
        onMilestonesPointerCancel: (event) => _entryDiagnostics.armed
            ?.pointerUp(event.pointer, event.timeStamp, cancelled: true),
        onReflection: widget.reflection == null
            ? null
            : () => _openReflection(),
      );
      if (widget.waterBoard == null) return dashboard;
      return Stack(
        children: [
          dashboard,
          Positioned(
            top: MediaQuery.paddingOf(context).top,
            right: 80,
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              shape: const CircleBorder(),
              child: PopupMenuButton<String>(
                tooltip: 'Térképdiagnosztika',
                icon: const Icon(Icons.bug_report_outlined),
                onSelected: (choice) {
                  if (choice == 'arm') {
                    _entryDiagnostics.arm({
                      'appSha': const String.fromEnvironment(
                        'HAJNAL_BUILD_SHA',
                        defaultValue: 'ismeretlen',
                      ),
                    });
                    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                      const SnackBar(
                        content: Text('A mérés 20 másodpercre élesítve.'),
                      ),
                    );
                  } else {
                    setState(
                      () => _entryDiagnostics.usePreparedTerrain =
                          choice == 'new',
                    );
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'arm',
                    child: Text('Mérés élesítése'),
                  ),
                  CheckedPopupMenuItem(
                    value: 'old',
                    checked: !_entryDiagnostics.usePreparedTerrain,
                    child: const Text('Régi renderer'),
                  ),
                  CheckedPopupMenuItem(
                    value: 'new',
                    checked: _entryDiagnostics.usePreparedTerrain,
                    child: const Text('Új renderer'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class _WaterEntryShell extends StatefulWidget {
  const _WaterEntryShell({
    required this.coordinator,
    required this.diagnostics,
    required this.openingOperation,
    required this.pictures,
    required this.usePreparedTerrain,
  });
  final WaterEntryCoordinator coordinator;
  final BoardDiagnostics diagnostics;
  final int? openingOperation;
  final ForestPictureCatalog? pictures;
  final bool usePreparedTerrain;

  @override
  State<_WaterEntryShell> createState() => _WaterEntryShellState();
}

class _WaterEntryShellState extends State<_WaterEntryShell> {
  WaterController? _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.diagnostics.event(
        'navigation',
        'shell_ready',
        op: widget.openingOperation,
      );
      WidgetsBinding.instance.scheduleFrameCallback((_) {
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        setState(() => _controller = widget.coordinator.start());
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  @override
  void dispose() {
    if (_controller == null) widget.diagnostics.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _controller == null
      ? Scaffold(
          key: Key('water-entry-shell'),
          appBar: AppBar(title: const Text('Mérföldkövek')),
          body: const Center(child: CircularProgressIndicator()),
        )
      : WaterPage(
          controller: _controller!,
          diagnostics: widget.diagnostics,
          openingOperation: widget.openingOperation,
          pictures: widget.pictures,
          usePreparedTerrain: widget.usePreparedTerrain,
        );
}
