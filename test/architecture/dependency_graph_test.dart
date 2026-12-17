import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class Dependency {
  const Dependency(this.target, this.isExport);
  final String target;
  final bool isExport;
}

class MutationCalls extends RecursiveAstVisitor<void> {
  MutationCalls(this.source);
  final String source;
  final calls = <String>[];
  final dbUpdates = <String>[];
  final dbTableMethods = <(String, String)>[];
  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (const {
      'into',
      'insertAll',
      'update',
      'delete',
    }.contains(node.methodName.name)) {
      for (final argument in node.argumentList.arguments) {
        final expression = argument.toSource();
        for (final table in const [
          'recoveryPeriods',
          'sponsorContacts',
          'onboardingProfiles',
          'onboardingDrafts',
          'styleSettings',
          'survivalSessions',
          'survivalNotes',
          'practiceCards',
          'dailyReflections',
          'practiceEntries',
          'reflectionPracticeAnswers',
          'voiceMemos',
          'voiceCleanup',
          'meetings',
          'meetingOccurrences',
          'meetingAttendances',
          'meetingMemories',
          'waterInventory',
          'waterTiles',
          'waterGame',
          'waterMilestones',
          'waterRewards',
        ]) {
          if (expression.endsWith('.$table')) {
            dbTableMethods.add((table, node.methodName.name));
          }
        }
      }
    }
    // These are domain/port operations, not File.create.
    if (!(source == 'lib/features/app_lock/data/lock_repository.dart' &&
            node.methodName.name == 'create' &&
            node.target?.toSource() == '_hasher') &&
        !(source == 'lib/core/reset/application/reset_coordinator.dart' &&
            node.methodName.name == 'create' &&
            node.target?.toSource() == 'marker') &&
        // Backup composition builds adapters; only its two composition roots
        // may call this factory. Remove when that factory is retired.
        !(const {
              'lib/main.dart',
              'lib/app/app_services.dart',
            }.contains(source) &&
            node.methodName.name == 'create' &&
            node.target?.toSource() == 'BackupInstallation') &&
        // The backup-key owner deletes one namespaced secret through its port,
        // never a file. Remove when rollback-key ownership changes.
        !(source == 'lib/features/backup/data/backup_key_store.dart' &&
            node.methodName.name == 'delete' &&
            node.target?.toSource() == 'store') &&
        // This typed factory creates an in-memory viewport listener, never a
        // file. Remove when the indexed-list package is no longer used.
        !(source == 'lib/features/history/presentation/history_timeline.dart' &&
            node.methodName.name == 'create' &&
            node.target?.toSource() == 'ItemPositionsListener') &&
        // The history adapter delegates title writes to the canonical typed
        // practice store, never File.rename. Remove if that port is renamed.
        !(source == 'lib/features/history/data/history_repository.dart' &&
            node.methodName.name == 'rename' &&
            node.target?.toSource() == 'PracticeEntryRepository(_db)')) {
      calls.add(node.methodName.name);
    }
    if (node.methodName.name == 'update' &&
        (node.target?.toSource() == '_db' || node.target?.toSource() == 'db')) {
      dbUpdates.add(node.toSource());
    }
    super.visitMethodInvocation(node);
  }
}

List<Dependency> dependencies(String source, String from) {
  final parsed = parseString(content: source, path: from);
  expect(parsed.errors, isEmpty, reason: from);
  final result = <Dependency>[];
  for (final directive
      in parsed.unit.directives.whereType<UriBasedDirective>()) {
    final uris = <String?>[directive.uri.stringValue];
    if (directive is NamespaceDirective) {
      uris.addAll(directive.configurations.map((c) => c.uri.stringValue));
    }
    for (final uri in uris) {
      expect(uri, isNotNull, reason: 'Nonconstant directive in $from');
      final value = uri!;
      final String target;
      if (value.startsWith('package:hajnal/')) {
        target = 'lib/${value.substring('package:hajnal/'.length)}';
      } else if (value.startsWith('dart:') || value.startsWith('package:')) {
        target = value;
      } else {
        target = p.posix.normalize(p.posix.join(p.posix.dirname(from), value));
      }
      result.add(Dependency(target, directive is ExportDirective));
    }
  }
  return result;
}

bool allowed(String source, String target) {
  // Backup V1's official adapters own bounded private staging and generation
  // replacement; these exact imports grant no UI/application storage access.
  // Remove/update with the named owner when backup storage/crypto is replaced.
  const backupDependencies = <String, Set<String>>{
    'lib/features/backup/application/backup_ports.dart': {'dart:typed_data'},
    'lib/features/backup/application/backup_service.dart': {'dart:typed_data'},
    'lib/features/backup/data/backup_archive.dart': {
      'dart:io',
      'package:cryptography/dart.dart',
      'package:sodium/sodium_sumo.dart',
    },
    'lib/features/backup/data/backup_workspace.dart': {'dart:io'},
    'lib/features/backup/data/backup_snapshot_repository.dart': {
      'dart:io',
      'package:sqlite3/sqlite3.dart',
    },
    'lib/features/backup/data/backup_snapshot_files.dart': {
      'dart:io',
      'lib/core/database/history_scroll_fixture.dart',
    },
    'lib/features/backup/data/backup_snapshot_worker.dart': {
      'dart:io',
      'package:drift/native.dart',
      'package:sqlite3/sqlite3.dart',
      'lib/core/database/hajnal_database.dart',
      'lib/core/database/history_scroll_fixture.dart',
    },
    'lib/features/backup/data/backup_snapshot_validator.dart': {
      'dart:io',
      'package:drift/native.dart',
      'package:sqlite3/sqlite3.dart',
      'lib/core/database/hajnal_database.dart',
      'lib/core/database/history_scroll_fixture.dart',
    },
    'lib/features/backup/data/backup_sqlite_rows.dart': {
      'package:sqlite3/sqlite3.dart',
    },
    // Input formatters only; the symbol scope is checked in backup_boundary_test.
    'lib/features/backup/presentation/backup_page.dart': {
      'package:flutter/services.dart',
    },
  };
  if (backupDependencies[source]?.contains(target) ?? false) return true;
  // These render-only owners prepare immutable Skia masks and shore data before
  // paint. The component adapter and sampler share the original normal policy.
  // Scope: Path/Rect/Offset only, never I/O, widgets or persistent state.
  // Remove if the preparation engine is migrated to platform-neutral path data.
  final preparedSkiaPath =
      const {
        'lib/features/milestones/presentation/prepared_terrain.dart',
        'lib/features/milestones/presentation/prepared_forest_sources.dart',
        'lib/features/milestones/presentation/prepared_terrain_components.dart',
        'lib/features/milestones/presentation/dusk_shore_geometry.dart',
        // Only Color resource values; all I/O and widgets are injected adapters.
        'lib/features/milestones/presentation/forest_world_preparation_session.dart',
        // Offline walk render contracts prepare Rect/Path/Offset values only;
        // the domain remains platform-neutral and painters receive ready data.
        // Remove when these values have a platform-neutral geometry contract.
        // Exact symbol imports are guarded by walkable_path_boundary_test.
        'lib/features/walkable_path/application/walk_view_data.dart',
        'lib/features/walkable_path/application/walk_catalog.dart',
        'lib/features/walkable_path/application/walk_camera_view.dart',
        'lib/features/walkable_path/application/walk_tiles.dart',
      }.contains(source) &&
      target == 'dart:ui';
  // Only forest geometry parses the checked-in SVG path data; remove when
  // the platform provides an equivalent public path parser.
  final forestPathParser =
      source == 'lib/features/milestones/presentation/forest_geometry.dart' &&
      target == 'package:path_parsing/path_parsing.dart';
  // Only the catalog loader reads its bundled, offline JSON asset.
  final forestCatalogBundle =
      source == 'lib/features/milestones/presentation/forest_catalog.dart' &&
      target == 'package:flutter/services.dart';
  // These two image owners resolve the actual offline bundle variant. Remove
  // the exception when Flutter exposes bundle identity via their image API.
  final milestoneImageBundle =
      const {
        'lib/features/milestones/presentation/forest_picture_catalog.dart',
        'lib/features/milestones/presentation/reward_page.dart',
      }.contains(source) &&
      target == 'package:flutter/services.dart';
  // This passive theme renderer provides AnnotatedRegion overlay values only.
  // No SystemChrome or platform channel access; remove with this fallback.
  final systemSurfaceAnnotation =
      source == 'lib/core/theme/presentation/hajnal_system_surface.dart' &&
      target == 'package:flutter/services.dart';
  if (target.startsWith('package:record/') ||
      target.startsWith('package:just_audio/') ||
      target.startsWith('package:audio_session/')) {
    return source == 'lib/core/voice/data/voice_platform.dart';
  }
  if (target.startsWith('package:flutter_quill/')) {
    return source == 'lib/core/editor/presentation/hajnal_editor.dart' ||
        source == 'lib/app/hajnal_app.dart';
  }
  // The emergency dialer alone owns the external telephone launcher.
  final emergencyLauncher =
      source == 'lib/core/platform/emergency_dialer.dart' &&
      target.startsWith('package:url_launcher/');
  // The meeting link adapter alone owns external map and HTTP(S) launches.
  final meetingLauncher =
      source == 'lib/core/platform/external_link.dart' &&
      target.startsWith('package:url_launcher/');
  // Sponsor dialing and SMS share this single platform adapter.
  final sponsorLauncher =
      source == 'lib/core/platform/contact_actions.dart' &&
      target.startsWith('package:url_launcher/');
  // Flutter SVG exposes its backdrop rendering strategy through this one API.
  final dateSymbolsBootstrap =
      source == 'lib/main.dart' &&
      target == 'package:intl/date_symbol_data_local.dart';
  final meetingDateFormat =
      const {
        'lib/features/history/presentation/history_timeline.dart',
        'lib/features/history/presentation/history_month_index.dart',
        'lib/features/meetings/presentation/meeting_detail.dart',
        'lib/features/meetings/presentation/meeting_form.dart',
        'lib/features/meetings/presentation/meetings_page.dart',
        'lib/core/theme/presentation/hajnal_month_calendar.dart',
        'lib/features/sponsor/presentation/sponsor_appointments.dart',
        'lib/features/sponsor/presentation/sponsor_shared.dart',
        'lib/features/sponsor/presentation/sponsor_details.dart',
      }.contains(source) &&
      target == 'package:intl/intl.dart';
  // History's viewport alone owns index-based lazy scrolling. Remove when
  // Flutter provides equivalent variable-height logical-row jumps publicly.
  final historyIndexedViewport =
      source == 'lib/features/history/presentation/history_timeline.dart' &&
      target ==
          'package:scrollable_positioned_list/scrollable_positioned_list.dart';
  final welcomeRaster =
      source == 'lib/features/onboarding/presentation/onboarding.dart' &&
      target == 'package:vector_graphics/vector_graphics_compat.dart';
  if (target.startsWith('package:local_auth/') &&
      source != 'lib/features/app_lock/data/biometric_adapter.dart') {
    return false;
  }
  if (target.startsWith('package:flutter_secure_storage/') &&
      source != 'lib/features/app_lock/data/secure_lock_store.dart') {
    return false;
  }
  if (target.startsWith('package:cryptography/') &&
      source != 'lib/features/app_lock/data/pin_hasher.dart') {
    return false;
  }
  if (target.contains('/legacy/') ||
      target.contains('exptv2/') ||
      target.startsWith('package:firebase_') ||
      target.startsWith('package:http/') ||
      target.startsWith('package:dio/') ||
      target.startsWith('package:sqflite/')) {
    return false;
  }
  final domain = source.contains('/domain/');
  final presentation =
      source.contains('/presentation/') || source == 'lib/app/hajnal_app.dart';
  final application =
      source.contains('/application/') ||
      source == 'lib/app/bootstrap_controller.dart';
  if (target.startsWith('package:')) {
    final package = target.substring('package:'.length).split('/').first;
    if (!const {
          'flutter',
          'flutter_localizations',
          'flutter_riverpod',
          'drift',
          'path',
          'path_provider',
          'local_auth',
          'flutter_secure_storage',
          'cryptography',
          'flutter_svg',
        }.contains(package) &&
        !historyIndexedViewport &&
        !welcomeRaster &&
        !meetingDateFormat &&
        !dateSymbolsBootstrap &&
        !emergencyLauncher &&
        !meetingLauncher &&
        !sponsorLauncher &&
        !forestPathParser) {
      return false;
    }
    if ((presentation || application) &&
        package != 'flutter' &&
        !historyIndexedViewport &&
        !welcomeRaster &&
        !meetingDateFormat &&
        !forestPathParser &&
        !(presentation &&
            (package == 'flutter_svg' || package == 'flutter_localizations'))) {
      return false;
    }
  }
  if (target.startsWith('package:drift/') &&
      source != 'lib/app/app_services.dart' &&
      source != 'lib/features/recovery/data/recovery_repository.dart' &&
      source != 'lib/features/history/data/history_repository.dart' &&
      source != 'lib/features/history/data/history_deletion_repository.dart' &&
      // Exact read-only event/period guard shared by the two history adapters.
      // Remove with the guard; its focused boundary forbids mutation APIs.
      source != 'lib/features/history/data/history_event_owner.dart' &&
      source != 'lib/features/milestones/data/water_board_repository.dart' &&
      source != 'lib/features/meetings/data/meeting_repository.dart' &&
      source != 'lib/features/panic/data/panic_repository.dart' &&
      source != 'lib/features/practice/data/practice_repository.dart' &&
      source != 'lib/features/reflection/data/reflection_repository.dart' &&
      source != 'lib/features/reflection/data/practice_entry_repository.dart' &&
      source != 'lib/features/onboarding/data/onboarding_repository.dart' &&
      source != 'lib/features/sponsor/data/sponsor_repository.dart' &&
      source != 'lib/features/app_lock/data/lock_repository.dart' &&
      source != 'lib/core/theme/data/style_repository.dart' &&
      source != 'lib/core/database/hajnal_database.dart' &&
      // Read-only daily-owner query shared by the three canonical writers.
      // Remove with that resolver; its boundary test forbids every write API.
      source != 'lib/core/database/daily_entry_slots.dart' &&
      source != 'lib/core/database/history_scroll_fixture.dart' &&
      source != 'lib/core/voice/data/voice_repository.dart') {
    return false;
  }
  if (target == 'dart:io' &&
      !const {
        'lib/app/app_services.dart',
        'lib/core/database/history_scroll_fixture.dart',
        // Sole private-data deletion adapter, retained while full reset exists.
        'lib/core/reset/data/reset_data.dart',
        'lib/core/artwork/artwork_source.dart',
        'lib/core/artwork/artwork_service.dart',
        'lib/core/artwork/artwork_view.dart',
        'lib/core/platform/ime_insets.dart',
        'lib/core/voice/data/voice_platform.dart',
      }.contains(source)) {
    return false;
  }
  if ((domain || presentation || application) &&
      target.startsWith('dart:') &&
      !preparedSkiaPath &&
      !const {
        'dart:core',
        'dart:async',
        'dart:math',
        'dart:collection',
        'dart:convert',
      }.contains(target)) {
    return false;
  }
  if (domain &&
      (target.startsWith('package:') ||
          target == 'dart:io' ||
          target == 'dart:ui')) {
    return false;
  }
  if (domain && target.startsWith('lib/') && !target.contains('/domain/')) {
    return false;
  }
  if ((presentation || application) &&
      (target == 'dart:io' ||
          (target == 'dart:ui' && !preparedSkiaPath) ||
          target.startsWith('package:drift/') ||
          target.startsWith('package:sqlite3/') ||
          (target == 'package:flutter/services.dart' &&
              source != 'lib/app/hajnal_app.dart' &&
              !forestCatalogBundle &&
              !milestoneImageBundle &&
              !systemSurfaceAnnotation) ||
          target.startsWith('lib/core/database/') ||
          target.startsWith('lib/core/platform/') ||
          target.contains('/data/') ||
          target == 'lib/core/artwork/artwork_store.dart' ||
          target == 'lib/core/artwork/drift_artwork_store.dart' ||
          target == 'lib/core/artwork/artwork_service.dart')) {
    return false;
  }
  // These enum-only role files are immutable view contracts, not engines.
  if (presentation &&
      target.contains('/domain/') &&
      target != 'lib/features/app_lock/domain/lock_mode.dart' &&
      target != 'lib/core/theme/domain/style_roles.dart' &&
      target != 'lib/core/editor/domain/editor_document.dart' &&
      // Survival owns these immutable station/answer values, with no I/O or
      // session engine. Remove if the UI receives a separate value contract.
      target != 'lib/features/panic/domain/survival_v2_station.dart' &&
      target != 'lib/features/panic/domain/survival_reassessment.dart' &&
      // Milestones owns these immutable view values; remove this exception if
      // presentation receives a separate view contract without domain values.
      target != 'lib/features/milestones/domain/water_view_data.dart') {
    return false;
  }
  if (application &&
      (target == 'package:flutter/material.dart' ||
          target == 'package:flutter/widgets.dart')) {
    return false;
  }
  if (target.startsWith('lib/core/database/') &&
      source != 'lib/app/app_services.dart' &&
      source != 'lib/features/onboarding/data/onboarding_repository.dart' &&
      source != 'lib/features/sponsor/data/sponsor_repository.dart' &&
      source != 'lib/core/artwork/drift_artwork_store.dart' &&
      source != 'lib/features/recovery/data/recovery_repository.dart' &&
      source != 'lib/features/history/data/history_repository.dart' &&
      source != 'lib/features/history/data/history_deletion_repository.dart' &&
      // Exact read-only event/period guard shared by the two history adapters.
      // Remove with the guard; its focused boundary forbids mutation APIs.
      source != 'lib/features/history/data/history_event_owner.dart' &&
      source != 'lib/features/milestones/data/water_board_repository.dart' &&
      source != 'lib/features/meetings/data/meeting_repository.dart' &&
      source != 'lib/features/panic/data/panic_repository.dart' &&
      source != 'lib/features/practice/data/practice_repository.dart' &&
      source != 'lib/features/reflection/data/reflection_repository.dart' &&
      source != 'lib/features/reflection/data/practice_entry_repository.dart' &&
      source != 'lib/features/app_lock/data/lock_repository.dart' &&
      source != 'lib/core/theme/data/style_repository.dart' &&
      source != 'lib/core/database/hajnal_database.dart' &&
      source != 'lib/core/database/daily_entry_slots.dart' &&
      source != 'lib/core/database/history_scroll_fixture.dart' &&
      source != 'lib/core/voice/data/voice_repository.dart') {
    return false;
  }
  return true;
}

List<String> violations(Map<String, List<Dependency>> graph) {
  final found = <String>[];
  for (final entry in graph.entries) {
    for (final dependency in entry.value) {
      final pending = [dependency.target];
      final visited = <String>{};
      while (pending.isNotEmpty) {
        final target = pending.removeLast();
        if (!visited.add(target)) continue;
        if (!allowed(entry.key, target)) found.add('${entry.key} -> $target');
        if (target.startsWith('lib/') &&
            !target.endsWith('.g.dart') &&
            !graph.containsKey(target)) {
          found.add('${entry.key} -> missing $target');
        }
        pending.addAll(
          (graph[target] ?? const <Dependency>[])
              .where((d) => d.isExport)
              .map((d) => d.target),
        );
      }
    }
  }
  return found;
}

void main() {
  test(
    'imports, conditional imports, exports, and reexports obey boundaries',
    () {
      final graph = <String, List<Dependency>>{};
      for (final file in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>()) {
        if (!file.path.endsWith('.dart') || file.path.endsWith('.g.dart')) {
          continue;
        }
        graph[p.posix.normalize(file.path)] = dependencies(
          file.readAsStringSync(),
          file.path,
        );
      }
      expect(graph, isNotEmpty);
      expect(violations(graph), isEmpty);
    },
  );

  test(
    'boundary detects aliases, conditional imports and exported adapters',
    () {
      const view = 'lib/features/demo/presentation/view.dart';
      final fixtures = <String, List<Dependency>>{
        view: dependencies(
          "import 'package:hajnal/core/barrel.dart' as x;",
          view,
        ),
        'lib/core/barrel.dart': dependencies(
          "export 'database/hajnal_database.dart';",
          'lib/core/barrel.dart',
        ),
        'lib/core/database/hajnal_database.dart': const [],
      };
      expect(violations(fixtures), isNotEmpty);
      expect(
        allowed(
          view,
          dependencies(
            "import 'dart:math' if (dart.library.io) 'dart:io';",
            view,
          ).last.target,
        ),
        isFalse,
      );
      expect(
        allowed(
          view,
          dependencies(
            "import '../../../core/database/hajnal_database.dart' as hidden;",
            view,
          ).single.target,
        ),
        isFalse,
      );
      expect(
        allowed('lib/features/demo/domain/model.dart', 'dart:io'),
        isFalse,
      );
      expect(
        allowed(
          'lib/features/demo/application/controller.dart',
          'package:flutter/widgets.dart',
        ),
        isFalse,
      );
      expect(
        allowed(view, 'lib/core/artwork/drift_artwork_store.dart'),
        isFalse,
      );
      expect(allowed(view, 'package:record/record.dart'), isFalse);
      expect(
        allowed(
          'lib/core/voice/data/voice_platform.dart',
          'package:record/record.dart',
        ),
        isTrue,
      );
      expect(allowed(view, 'package:unexpected/client.dart'), isFalse);
      expect(allowed(view, 'package:url_launcher/url_launcher.dart'), isFalse);
      expect(
        allowed(
          'lib/core/platform/emergency_dialer.dart',
          'package:url_launcher/url_launcher.dart',
        ),
        isTrue,
      );
      expect(
        allowed(view, 'lib/features/panic/data/panic_repository.dart'),
        isFalse,
      );
      expect(allowed('lib/core/other.dart', 'dart:io'), isFalse);
      expect(
        allowed('lib/core/other.dart', 'package:drift/drift.dart'),
        isFalse,
      );
      expect(
        allowed(
          'lib/features/demo/domain/model.dart',
          'lib/core/platform/date_picker.dart',
        ),
        isFalse,
      );
    },
  );

  test(
    'Quill belongs only to the shared editor presentation and localization root',
    () {
      const quill = 'package:flutter_quill/flutter_quill.dart';
      expect(
        allowed('lib/core/editor/presentation/hajnal_editor.dart', quill),
        isTrue,
      );
      expect(allowed('lib/app/hajnal_app.dart', quill), isTrue);
      expect(
        allowed(
          'lib/features/reflection/application/reflection_store.dart',
          quill,
        ),
        isFalse,
      );
      expect(
        allowed('lib/features/panic/data/panic_repository.dart', quill),
        isFalse,
      );
      expect(
        allowed(
          'lib/features/reflection/presentation/reflection_page.dart',
          quill,
        ),
        isFalse,
      );
    },
  );

  test('backup factories and secret ports do not permit file mutations', () {
    final factory = MutationCalls('lib/main.dart');
    parseString(
      content:
          "void f() { BackupInstallation.create(); File('x').create(); other.create(); }",
    ).unit.accept(factory);
    expect(factory.calls.where((name) => name == 'create'), hasLength(2));
    final secrets = MutationCalls(
      'lib/features/backup/data/backup_key_store.dart',
    );
    parseString(
      content: "void f() { store.delete('backup'); File('x').delete(); }",
    ).unit.accept(secrets);
    expect(secrets.calls.where((name) => name == 'delete'), hasLength(1));
    expect(
      allowed('lib/features/backup/application/backup_service.dart', 'dart:io'),
      isFalse,
    );
    expect(
      allowed(
        'lib/features/backup/presentation/backup_page.dart',
        'package:sodium/sodium_sumo.dart',
      ),
      isFalse,
    );
  });

  test('the viewport listener factory is distinct from file creation', () {
    final visitor = MutationCalls(
      'lib/features/history/presentation/history_timeline.dart',
    );
    parseString(
      content: 'void f() { ItemPositionsListener.create(); file.create(); }',
    ).unit.accept(visitor);
    expect(visitor.calls, ['create']); // File.create remains forbidden.
    final elsewhere = MutationCalls(
      'lib/features/history/application/history_controller.dart',
    );
    parseString(
      content: 'void f() { ItemPositionsListener.create(); }',
    ).unit.accept(elsewhere);
    expect(elsewhere.calls, ['create']);
  });

  test('typed practice title delegation does not permit file renames', () {
    final visitor = MutationCalls(
      'lib/features/history/data/history_repository.dart',
    );
    parseString(
      content:
          'void f() { PracticeEntryRepository(_db).rename(1, "A"); '
          'file.rename("B"); }',
    ).unit.accept(visitor);
    expect(visitor.calls.where((name) => name == 'rename'), ['rename']);
    final elsewhere = MutationCalls(
      'lib/features/history/application/history_controller.dart',
    );
    parseString(
      content: 'void f() { PracticeEntryRepository(_db).rename(1, "A"); }',
    ).unit.accept(elsewhere);
    expect(elsewhere.calls.where((name) => name == 'rename'), ['rename']);
  });

  test('system surface services scope is passive and has one owner', () {
    const owner = 'lib/core/theme/presentation/hajnal_system_surface.dart';
    const services = 'package:flutter/services.dart';
    expect(allowed(owner, services), isTrue);
    expect(
      allowed(
        'lib/features/panic/presentation/survival_v2_page.dart',
        services,
      ),
      isFalse,
    );
    final source = File(owner).readAsStringSync();
    expect(source, contains('AnnotatedRegion<SystemUiOverlayStyle>'));
    for (final forbidden in [
      'SystemChrome',
      'SystemUiMode',
      'MethodChannel',
      'SystemChannels',
      'EventChannel',
      'BinaryMessenger',
    ]) {
      expect(source, isNot(contains(forbidden)), reason: forbidden);
    }
  });

  test('only the history viewport imports the indexed presentation list', () {
    const indexed =
        'package:scrollable_positioned_list/scrollable_positioned_list.dart';
    expect(
      allowed(
        'lib/features/history/presentation/history_timeline.dart',
        indexed,
      ),
      isTrue,
    );
    expect(
      allowed('lib/features/history/presentation/history_page.dart', indexed),
      isFalse,
    );
    expect(
      allowed(
        'lib/features/history/application/history_controller.dart',
        indexed,
      ),
      isFalse,
    );
    expect(allowed('lib/features/history/domain/model.dart', indexed), isFalse);
  });

  test('writing fields and history reuse one editor and one inset owner', () {
    final reflection = File(
      'lib/features/reflection/presentation/reflection_page.dart',
    ).readAsStringSync();
    final panic = File(
      'lib/features/panic/presentation/survival_page.dart',
    ).readAsStringSync();
    final history = File(
      'lib/features/history/presentation/history_event_reader.dart',
    ).readAsStringSync();
    final historyTile = File(
      'lib/features/history/presentation/history_event_tile.dart',
    ).readAsStringSync();
    final editor = File(
      'lib/core/editor/presentation/hajnal_editor.dart',
    ).readAsStringSync();
    final pane = File(
      'lib/core/editor/presentation/writing_editor_pane.dart',
    ).readAsStringSync();
    final shell = File(
      'lib/core/editor/presentation/full_page_writing_shell.dart',
    ).readAsStringSync();
    final panicV2 = File(
      'lib/features/panic/presentation/survival_v2_page.dart',
    ).readAsStringSync();
    for (final source in [reflection, panicV2]) {
      expect(source, contains('FullPageWritingShell('));
      expect(source, contains('WritingEditorPane('));
      expect(source, isNot(contains('HajnalEditorHost(')));
      expect(source, isNot(contains('TextField(')));
      expect(source, isNot(contains('HajnalImeHeaderMotion(')));
    }
    expect('HajnalEditor('.allMatches(pane), hasLength(1));
    expect('HajnalEditorHost('.allMatches(shell), hasLength(1));
    expect('HajnalEditor('.allMatches(panic), hasLength(1));
    expect(history, contains('HajnalEditorReader('));
    expect(historyTile, contains('showHistoryEventReader('));
    expect(historyTile, isNot(contains('HajnalEditorReader(')));
    expect('TextField('.allMatches(pane), hasLength(1));
    expect(pane, contains("Key('reflection-title')"));
    expect(panic, isNot(contains('TextField(')));
    for (final source in [reflection, panic, panicV2, pane, shell]) {
      expect(source, isNot(contains('MediaQuery.viewInsetsOf')));
    }
    expect('quill.QuillController('.allMatches(editor), hasLength(1));
    expect('MediaQuery.viewInsetsOf'.allMatches(editor), hasLength(1));
  });

  test('lifecycle root imports only the predictive back event type', () {
    final source = File('lib/app/hajnal_app.dart').readAsStringSync();
    final imports = parseString(content: source).unit.directives
        .whereType<ImportDirective>()
        .where((d) => d.uri.stringValue == 'package:flutter/services.dart')
        .toList();
    expect(imports, hasLength(1));
    expect(
      imports.single.toSource(),
      "import 'package:flutter/services.dart' show PredictiveBackEvent;",
    );
  });

  test('storage mutations are owned by the designated adapters', () {
    const dbWriters = {
      'lib/features/recovery/data/recovery_repository.dart',
      'lib/features/history/data/history_deletion_repository.dart',
      'lib/features/meetings/data/meeting_repository.dart',
      'lib/features/milestones/data/water_board_repository.dart',
      'lib/core/voice/data/voice_repository.dart',
      'lib/features/panic/data/panic_repository.dart',
      'lib/features/practice/data/practice_repository.dart',
      'lib/features/reflection/data/reflection_repository.dart',
      'lib/features/reflection/data/practice_entry_repository.dart',
      'lib/features/onboarding/data/onboarding_repository.dart',
      'lib/features/sponsor/data/sponsor_repository.dart',
      'lib/features/app_lock/data/lock_repository.dart',
      'lib/core/artwork/drift_artwork_store.dart',
      'lib/core/theme/data/style_repository.dart',
    };
    const fileOwner = 'lib/core/artwork/artwork_service.dart';
    // Private workspace/archive/generation adapters only, while Backup V1 uses
    // files. No presentation/controller or row-level live writer is exempted.
    const backupFileWrites = <String, Set<String>>{
      'lib/features/backup/data/backup_archive.dart': {
        'create',
        'rename',
        'delete',
      },
      'lib/features/backup/data/backup_workspace.dart': {
        'create',
        'writeAsString',
        'rename',
        'delete',
      },
      'lib/features/backup/data/backup_snapshot_repository.dart': {
        'create',
        'delete',
      },
      'lib/features/backup/data/backup_snapshot_files.dart': {'create'},
    };

    // The flagged scroll fixture owns only its marker and three seeded tables;
    // remove this exception when the signed scroll-test build is retired.
    const testFixture = 'lib/core/database/history_scroll_fixture.dart';
    const fileMutations = {
      'writeAsBytes',
      'writeAsString',
      'writeAsBytesSync',
      'writeAsStringSync',
      'rename',
      'renameSync',
      'copy',
      'copySync',
      'openWrite',
      'create',
      'createSync',
      'deleteSync',
    };
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') || file.path.endsWith('.g.dart')) {
        continue;
      }
      final visitor = MutationCalls(file.path);
      parseString(
        content: file.readAsStringSync(),
        path: file.path,
      ).unit.accept(visitor);
      const tableOwners = {
        'waterInventory':
            'lib/features/milestones/data/water_board_repository.dart',
        'waterTiles':
            'lib/features/milestones/data/water_board_repository.dart',
        'waterGame': 'lib/features/milestones/data/water_board_repository.dart',
        'waterMilestones':
            'lib/features/milestones/data/water_board_repository.dart',
        'waterRewards':
            'lib/features/milestones/data/water_board_repository.dart',
        'recoveryPeriods':
            'lib/features/recovery/data/recovery_repository.dart',
        'sponsorContacts': 'lib/features/sponsor/data/sponsor_repository.dart',
        'onboardingProfiles':
            'lib/features/onboarding/data/onboarding_repository.dart',
        'onboardingDrafts':
            'lib/features/onboarding/data/onboarding_repository.dart',
        'styleSettings': 'lib/core/theme/data/style_repository.dart',
        'survivalSessions': 'lib/features/panic/data/panic_repository.dart',
        'survivalNotes': 'lib/features/panic/data/panic_repository.dart',
        'practiceCards': 'lib/features/practice/data/practice_repository.dart',
        'dailyReflections':
            'lib/features/reflection/data/reflection_repository.dart',
        // Independent saved entries and private per-card wizard drafts share one adapter.
        'practiceEntries':
            'lib/features/reflection/data/practice_entry_repository.dart',
        'reflectionPracticeAnswers':
            'lib/features/reflection/data/practice_entry_repository.dart',
        'voiceMemos': 'lib/core/voice/data/voice_repository.dart',
        'voiceCleanup': 'lib/core/voice/data/voice_repository.dart',
        'meetings': 'lib/features/meetings/data/meeting_repository.dart',
        'meetingOccurrences':
            'lib/features/meetings/data/meeting_repository.dart',
        'meetingAttendances':
            'lib/features/meetings/data/meeting_repository.dart',
        'meetingMemories': 'lib/features/meetings/data/meeting_repository.dart',
      };
      for (final (table, method) in visitor.dbTableMethods) {
        // Transactional period/event deletion may delete these rows only; it cannot insert or update another owner's data.
        if (file.path ==
                'lib/features/history/data/history_deletion_repository.dart' &&
            method == 'delete' &&
            const {
              'recoveryPeriods',
              'survivalNotes',
              'dailyReflections',
              'meetingAttendances',
              'meetingMemories',
            }.contains(table)) {
          continue;
        }
        if (file.path == testFixture) {
          expect(
            table,
            isIn(['recoveryPeriods', 'survivalNotes', 'dailyReflections']),
          );
        } else {
          expect(
            file.path,
            tableOwners[table],
            reason: 'write owner of $table',
          );
        }
      }
      if (file.path ==
              'lib/features/history/data/history_deletion_repository.dart' ||
          file.path == 'lib/features/meetings/data/meeting_repository.dart') {
        for (final method in ['customInsert', 'customUpdate', 'customDelete']) {
          expect(visitor.calls, isNot(contains(method)), reason: file.path);
        }
      }
      if (file.path ==
          'lib/features/history/data/history_deletion_repository.dart') {
        expect(visitor.calls, isNot(contains('into')), reason: file.path);
        expect(visitor.calls, isNot(contains('update')), reason: file.path);
      }
      if (!dbWriters.contains(file.path)) {
        expect(visitor.dbUpdates, isEmpty, reason: file.path);
        if (file.path != testFixture) {
          expect(visitor.calls, isNot(contains('into')), reason: file.path);
        }
        for (final method in ['customInsert', 'customUpdate', 'customDelete']) {
          expect(visitor.calls, isNot(contains(method)), reason: file.path);
        }
      }
      if (file.path != fileOwner &&
          file.path != 'lib/core/reset/data/reset_data.dart' &&
          file.path != 'lib/features/app_lock/data/secure_lock_store.dart' &&
          file.path != 'lib/core/voice/data/voice_platform.dart' &&
          !dbWriters.contains(file.path) &&
          !(backupFileWrites[file.path]?.contains('delete') ?? false)) {
        expect(visitor.calls, isNot(contains('delete')), reason: file.path);
      }
      if (file.path != 'lib/core/database/hajnal_database.dart') {
        expect(
          visitor.calls,
          isNot(contains('customStatement')),
          reason: file.path,
        );
      }
      if (file.path != fileOwner &&
          file.path != 'lib/core/reset/data/reset_data.dart' &&
          file.path != 'lib/core/voice/data/voice_platform.dart') {
        final permitted = file.path == testFixture
            ? const {'writeAsString'}
            : backupFileWrites[file.path] ?? const <String>{};
        expect(
          visitor.calls.where(
            (call) => fileMutations.contains(call) && !permitted.contains(call),
          ),
          isEmpty,
          reason: file.path,
        );
      }
    }
  });
}
