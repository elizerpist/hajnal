import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reflection writes have one repository owner', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      if (file.path !=
          'lib/features/reflection/data/reflection_repository.dart') {
        expect(
          source,
          isNot(contains('into(_db.dailyReflections)')),
          reason: file.path,
        );
        expect(
          source,
          isNot(contains('update(_db.dailyReflections)')),
          reason: file.path,
        );
      }
    }
  });
  test('reflection session state is exposed read only', () {
    final source = File(
      'lib/features/reflection/application/reflection_controller.dart',
    ).readAsStringSync();
    for (final name in ['entry', 'error', 'step', 'saving']) {
      expect(source, contains('get $name'), reason: name);
    }
    expect(
      RegExp(
        r'\b(?:ReflectionEntry\?|Object\?|int|bool)\s+(entry|error|step|saving)\s*[;=]',
      ).hasMatch(source),
      isFalse,
    );
  });
  test('practice persistence has one repository owner', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      if (file.path != 'lib/features/practice/data/practice_repository.dart' &&
          file.path != 'lib/core/database/hajnal_database.dart') {
        expect(source, isNot(contains('_db.practiceCards')), reason: file.path);
      }
    }
    expect(
      File('lib/features/practice/data/practice_repository.dart').existsSync(),
      isTrue,
    );
  });
  test('domain and presentation do not depend on platform or storage', () {
    final root = Directory('lib/features');
    expect(root.existsSync(), isTrue);
    final files = root
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) =>
              file.path.endsWith('.dart') &&
              (file.path.contains('/domain/') ||
                  file.path.contains('/presentation/')),
        );
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      expect(source, isNot(contains('package:drift/')), reason: file.path);
      expect(source, isNot(contains('package:sqlite3/')), reason: file.path);
      expect(source, isNot(contains('MethodChannel')), reason: file.path);
      if (file.path.contains('/domain/')) {
        expect(source, isNot(contains('package:flutter/')), reason: file.path);
        expect(source, isNot(contains('dart:io')), reason: file.path);
      }
    }
  });
  test(
    'production layers keep storage, platform and state ownership boundaries',
    () {
      final root = Directory('lib');
      final files = root
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (file) =>
                file.path.endsWith('.dart') && !file.path.endsWith('.g.dart'),
          )
          .toList();
      expect(files.length, greaterThan(8));
      for (final file in files) {
        final source = file.readAsStringSync();
        final presentation = file.path.contains('/presentation/');
        final application = file.path.contains('/application/');
        if (presentation || application) {
          for (final forbidden in [
            'package:drift/',
            'package:sqlite3/',
            'dart:io',
            'MethodChannel',
            '/data/',
            'core/database/',
            'core/platform/',
            'artwork_service.dart',
            'getApplicationSupportDirectory',
            'customStatement',
          ]) {
            expect(
              source,
              isNot(contains(forbidden)),
              reason: '${file.path}: $forbidden',
            );
          }
        }
        if (application) {
          for (final forbidden in [
            'package:flutter/material.dart',
            'package:flutter/widgets.dart',
            'BuildContext',
          ]) {
            expect(source, isNot(contains(forbidden)), reason: file.path);
          }
        }
        if (file.path !=
            'lib/features/recovery/data/recovery_repository.dart') {
          expect(
            source,
            isNot(contains('into(_db.recoveryPeriods)')),
            reason: file.path,
          );
        }
        if (file.path != 'lib/core/artwork/artwork_catalog.dart') {
          expect(
            source,
            isNot(contains('assets/artwork/dashboard/placeholder.png')),
            reason: file.path,
          );
        }
      }
      expect(
        File(
          'lib/features/recovery/data/recovery_repository.dart',
        ).readAsStringSync(),
        contains('into(_db.recoveryPeriods)'),
      );
      expect(
        File(
          'lib/features/dashboard/application/day_tracker.dart',
        ).existsSync(),
        isTrue,
      );
      expect(
        File('lib/core/artwork/artwork_service.dart').existsSync(),
        isTrue,
      );
    },
  );
  test('platform channels and each vertical gesture have declared owners', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))
        .toList();
    final channelOwners = files
        .where((f) => f.readAsStringSync().contains('MethodChannel('))
        .map((f) => f.path)
        .toList();
    expect(channelOwners.toSet(), {
      'lib/core/reset/data/platform_reset_marker.dart',
      // Sole Backup V1 document/capacity/fsync channel owner.
      'lib/features/backup/data/native_backup_files.dart',
      'lib/core/platform/date_picker.dart',
      'lib/core/platform/time_picker.dart',
      'lib/core/platform/contact_picker.dart',
      'lib/core/platform/lock_guard.dart',
      'lib/core/voice/data/voice_platform.dart',
    });
    final gestureOwners = files
        .where((f) => f.readAsStringSync().contains('onVerticalDragUpdate:'))
        .map((f) => f.path)
        .toList();
    // Dashboard drag moves its card; the history index only emits discrete
    // month intents. Neither duplicates the other's scrolling mechanism.
    expect(gestureOwners.toSet(), {
      'lib/features/dashboard/presentation/dashboard.dart',
      'lib/features/history/presentation/history_month_index.dart',
    });
  });
  test(
    'app controller and rendering stay independent of concrete adapters',
    () {
      final controller = File(
        'lib/app/bootstrap_controller.dart',
      ).readAsStringSync();
      for (final forbidden in [
        'BuildContext',
        'package:flutter/material.dart',
        'core/database/',
        'core/platform/',
        '/data/',
      ]) {
        expect(controller, isNot(contains(forbidden)), reason: forbidden);
      }
      final app = File('lib/app/hajnal_app.dart').readAsStringSync();
      for (final forbidden in [
        'core/database/',
        'core/platform/',
        'artwork_service.dart',
        'MethodChannel',
      ]) {
        expect(app, isNot(contains(forbidden)), reason: forbidden);
      }
    },
  );
  test('root widget does not coordinate storage or concrete repositories', () {
    final root = File('lib/main.dart').readAsStringSync();
    for (final forbidden in [
      'getApplicationSupportDirectory',
      'NativeDatabase',
      'RecoveryRepository',
      '.cleanup()',
    ]) {
      expect(root, isNot(contains(forbidden)), reason: forbidden);
    }
  });
  test('day count is derived and has no public write path', () {
    final source = File(
      'lib/features/dashboard/application/day_tracker.dart',
    ).readAsStringSync();
    expect(source, contains('int? get days'));
    expect(source, isNot(contains('int? days;')));
  });
  test('bootstrap state is exposed read only', () {
    final source = File('lib/app/bootstrap_controller.dart').readAsStringSync();
    for (final name in [
      'startDate',
      'error',
      'saveError',
      'loading',
      'saving',
    ]) {
      expect(source, contains('get $name'), reason: name);
    }
    final publicFields = RegExp(
      r'\b(?:DateTime\?|Object\?|bool)\s+(startDate|error|saveError|loading|saving)\s*[;=]',
    );
    expect(publicFields.hasMatch(source), isFalse);
  });
  test('feature imports and persistent write owners fail closed', () {
    const presentationImports = {
      'dart:math',
      'package:flutter/material.dart',
      '../../../app/bootstrap_controller.dart',
      '../../../core/artwork/artwork_source.dart',
      '../../../core/artwork/artwork_catalog.dart',
      '../../../core/artwork/artwork_view.dart',
      '../application/date_picker.dart',
      '../application/onboarding_controller.dart',
      '../application/onboarding_draft.dart',
      'onboarding_calendar.dart',
      'dashboard_layout.dart',
      'package:flutter_svg/flutter_svg.dart',
      '../../../core/brand/brand_assets.dart',
      '../../../core/brand/fingerprint_icon.dart',
      '../../../core/brand/security_icons.dart',
      '../application/biometrics.dart',
      '../application/lock_controller.dart',
      '../application/lock_settings_coordinator.dart',
      '../domain/lock_mode.dart',
      'lock_auth_page.dart',
      'pin_pad.dart',
      'pin_setup.dart',
    };
    // These consumers render the shared style adapter and enum-only role contract.
    const themeConsumers = {
      'lib/features/dashboard/presentation/dashboard.dart',
      'lib/features/onboarding/presentation/onboarding.dart',
      'lib/features/onboarding/presentation/onboarding_calendar.dart',
      'lib/features/app_lock/presentation/pin_pad.dart',
      'lib/features/app_lock/presentation/lock_auth_page.dart',
      'lib/features/app_lock/presentation/lock_settings.dart',
      'lib/features/app_lock/presentation/lock_gate.dart',
      'lib/features/panic/presentation/panic_page.dart',
      'lib/features/panic/presentation/panic_dialogs.dart',
      'lib/features/panic/presentation/relapse_page.dart',
      'lib/features/panic/presentation/survival_page.dart',
      'lib/features/history/presentation/history_page.dart',
      'lib/features/history/presentation/history_calendar.dart',
      'lib/features/history/presentation/history_event_appearance.dart',
      'lib/features/history/presentation/history_event_list.dart',
      'lib/features/history/presentation/history_event_tile.dart',
      'lib/features/history/presentation/history_timeline.dart',
      'lib/features/history/presentation/history_month_index.dart',
      'lib/features/history/presentation/history_switch.dart',
      'lib/features/reflection/presentation/reflection_page.dart',
    };
    const themeImports = {
      '../../../core/theme/hajnal_theme.dart',
      '../../../core/theme/hajnal_components.dart',
      '../../../core/theme/domain/style_roles.dart',
    };
    const editorImports = {
      'package:flutter/material.dart',
      '../application/style_controller.dart',
      '../domain/style_roles.dart',
      '../hajnal_components.dart',
      '../hajnal_theme.dart',
    };
    // Offline walk renderers: immutable view data, camera, controller and shared visual policy only.
    const walkImports = <String, Set<String>>{
      'lib/features/walkable_path/presentation/walk_page.dart': {
        'dart:math',
        'package:flutter/material.dart',
        'package:flutter/gestures.dart',
        'package:flutter/scheduler.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/water_visual.dart',
        // Immutable viewport value only; remove if Page no longer supplies it.
        '../application/walk_camera_view.dart',
        '../application/walk_controller.dart',
        '../application/walk_tap_sequence.dart',
        'walk_hud.dart',
        'walk_diagnostics_dialog.dart',
        'walk_painters.dart',
      },
      // Stateless intent/render composition extracted from WalkPage. No I/O,
      // domain or concrete adapter imports; remove when this component retires.
      'lib/features/walkable_path/presentation/walk_hud.dart': {
        'package:flutter/material.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/water_visual.dart',
        '../application/walk_controller.dart',
        'walk_diagnostics_dialog.dart',
      },
      'lib/features/walkable_path/presentation/walk_painters.dart': {
        'package:flutter/material.dart',
        '../../../core/theme/water_visual.dart',
        '../application/walk_controller.dart',
        '../application/walk_view_data.dart',
      },
      'lib/features/walkable_path/presentation/walk_diagnostics_dialog.dart': {
        'package:flutter/material.dart',
        '../../../core/diagnostics/diagnostic_clipboard.dart',
        '../application/walk_diagnostics.dart',
      },
    };
    const milestoneImports = <String, Set<String>>{
      // These render adapters own prepared Skia paths and offline resources;
      // storage and application state remain forbidden by dependency_graph_test.
      'lib/features/milestones/presentation/prepared_terrain.dart': {'dart:ui'},
      'lib/features/milestones/presentation/forest_asset_manifest.dart': {
        'forest_catalog.dart',
      },
      'lib/features/milestones/presentation/dusk_shore_geometry.dart': {
        'dart:ui',
      },
      'lib/features/milestones/presentation/prepared_terrain_components.dart': {
        '../../../core/world_bounds_index.dart',
        'dart:ui',
        'prepared_terrain.dart',
        'dusk_shore_geometry.dart',
      },
      'lib/features/milestones/presentation/board_capture_resources.dart': {
        '../../../core/diagnostics/frame_timings.dart',
        '../application/board_diagnostics.dart',
        'board_metrics.dart',
      },
      'lib/features/milestones/presentation/prepared_forest_sources.dart': {
        'dart:ui',
        'forest_geometry.dart',
        'prepared_terrain.dart',
      },
      'lib/features/milestones/presentation/world_scene.dart': {
        '../domain/water_view_data.dart',
        'forest_catalog.dart',
      },
      'lib/features/milestones/presentation/world_readiness_builder.dart': {
        'package:flutter/widgets.dart',
      },
      'lib/features/milestones/presentation/forest_world_preparer.dart': {
        'package:flutter/foundation.dart',
        '../application/water_controller.dart',
        'board_frame.dart',
        'world_scene.dart',
        '../application/world_preparation_coordinator.dart',
        '../application/serial_preparation.dart',
        'forest_catalog.dart',
        'forest_picture_catalog.dart',
        'map_artwork_theme.dart',
      },
      // Route-scoped resource orchestration; injected platform adapters only.
      // Remove this adapter when world resources become platform-neutral.
      'lib/features/milestones/presentation/forest_world_preparation_session.dart':
          {
            'dart:async',
            'dart:ui',
            'package:flutter/foundation.dart',
            '../application/board_diagnostics.dart',
            '../application/world_preparation_coordinator.dart',
            '../domain/water_view_data.dart',
            'board_frame.dart',
            'board_metrics.dart',
            'forest_catalog.dart',
            'forest_geometry.dart',
            'forest_picture_catalog.dart',
            'forest_asset_manifest.dart',
            'forest_world_preparer.dart',
            'map_artwork_theme.dart',
            'world_scene.dart',
          },
      'lib/features/milestones/presentation/water_page.dart': {
        'world_readiness_builder.dart',
        'board_capture_resources.dart',
        'forest_world_preparer.dart',
        'dart:async',
        'package:flutter/foundation.dart',
        'package:flutter/rendering.dart',
        '../../../core/diagnostics/frame_timings.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/water_visual.dart',
        '../application/board_diagnostics.dart',
        '../application/water_board_store.dart',
        '../application/water_controller.dart',
        'board_diagnostic_console.dart',
        'board_diagnostic_probe.dart',
        'board_metrics.dart',
        'board_camera.dart',
        'board_focus.dart',
        'board_frame.dart',
        'board_projection.dart',
        'forest_catalog.dart',
        // WaterPage owns the route-scoped picture handles and renderer reports.
        'forest_picture_catalog.dart',
        'forest_terrain.dart',
        'map_artwork_theme.dart',
        'reward_page.dart',
        'water_board_view.dart',
        'water_tile_view.dart',
      },
      'lib/features/milestones/presentation/board_diagnostic_console.dart': {
        'dart:convert',
        'package:flutter/rendering.dart',
        '../../../core/diagnostics/diagnostic_clipboard.dart',
        '../../../core/theme/water_visual.dart',
        '../application/board_diagnostics.dart',
      },
      'lib/features/milestones/presentation/board_diagnostic_probe.dart': {
        'package:flutter/rendering.dart',
        'package:flutter/widgets.dart',
        '../application/board_diagnostics.dart',
      },
      'lib/features/milestones/presentation/board_projection.dart': {
        'package:flutter/rendering.dart',
      },
      'lib/features/milestones/presentation/board_camera.dart': {
        'package:flutter/rendering.dart',
        '../domain/water_view_data.dart',
        'board_metrics.dart',
        'board_projection.dart',
      },
      'lib/features/milestones/presentation/board_focus.dart': {
        'package:flutter/rendering.dart',
        '../domain/water_view_data.dart',
        'board_camera.dart',
      },
      'lib/features/milestones/presentation/board_metrics.dart': {},
      'lib/features/milestones/presentation/board_frame.dart': {
        'package:flutter/foundation.dart',
        '../../../core/theme/water_visual.dart',
        '../application/water_board_store.dart',
        '../application/water_controller.dart',
        'board_camera.dart',
        'board_metrics.dart',
        'board_projection.dart',
      },
      'lib/features/milestones/presentation/forest_catalog.dart': {
        'dart:convert',
        'package:flutter/painting.dart',
        'package:flutter/services.dart',
        '../../../core/theme/water_visual.dart',
      },
      'lib/features/milestones/presentation/forest_geometry.dart': {
        'dart:collection',
        'dart:convert',
        'package:path_parsing/path_parsing.dart',
        '../../../core/theme/water_visual.dart',
        // Pure indexed template decoding belongs to this shared core owner.
        '../../../core/forest_template_archive.dart',
        '../domain/water_view_data.dart',
        'board_metrics.dart',
        'forest_catalog.dart',
      },
      'lib/features/milestones/presentation/forest_terrain.dart': {
        '../../../core/world_bounds_index.dart',
        'forest_asset_manifest.dart',
        'prepared_terrain_components.dart',
        'prepared_terrain.dart',
        'prepared_forest_sources.dart',
        'package:flutter/foundation.dart',
        'map_artwork_theme.dart',
        // Shared Basic/Extended shore painter; remove when this renderer is retired.
        'dusk_shore_painter.dart',
        'dusk_materials.dart',
        'dusk_surface.dart',
        // Retained-picture adapter owns engine handles; remove when Flutter exposes them here.
        '../../../core/retained_picture.dart',
        '../../../core/theme/water_visual.dart',
        '../domain/water_view_data.dart',
        'board_camera.dart',
        'board_metrics.dart',
        'board_projection.dart',
        'forest_catalog.dart',
        'forest_geometry.dart',
        'forest_picture_catalog.dart',
      },
      // The ground picture owner decodes bundled vectors and disposes their handles.
      'lib/features/milestones/presentation/forest_picture_catalog.dart': {
        '../application/serial_preparation.dart',
        // Existing resource owner also prepares and disposes the atomic material set.
        'dart:convert',
        '../../../core/raster_material.dart',
        'forest_geometry.dart',
        'dusk_materials.dart',
        'dart:async',
        'package:flutter/painting.dart',
        'package:flutter/services.dart',
      },
      // Dimensions belong to the presentation image variant, with no I/O.
      'lib/features/milestones/presentation/reward_image_sizes.dart': {
        'package:flutter/widgets.dart',
      },
      'lib/features/milestones/presentation/station_card.dart': {
        // Flutter value equality is used only for the retained layout inputs.
        'package:flutter/foundation.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/water_visual.dart',
        'board_metrics.dart',
      },
      'lib/features/milestones/presentation/reward_page.dart': {
        'package:flutter/services.dart',
        'reward_image_sizes.dart',
        '../../../core/theme/water_visual.dart',
        '../domain/water_view_data.dart',
      },
      'lib/features/milestones/presentation/water_tile_view.dart': {
        'map_artwork_theme.dart',
        '../../../core/theme/water_visual.dart',
        '../application/water_board_store.dart',
      },
      'lib/features/milestones/presentation/water_board_view.dart': {
        'forest_world_preparation_session.dart',
        'world_scene.dart',
        'forest_world_preparer.dart',
        '../application/serial_preparation.dart',
        // The scene owner observes optional preparations without blocking a new scene.
        'dart:async',
        'dart:convert',
        'map_artwork_theme.dart',
        'package:flutter/foundation.dart',
        'forest_picture_catalog.dart',
        'board_land_shapes.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/water_visual.dart',
        '../application/water_board_store.dart',
        '../application/water_controller.dart',
        'board_camera.dart',
        'board_metrics.dart',
        'board_projection.dart',
        'board_frame.dart',
        'forest_terrain.dart',
        'station_card.dart',
        'water_tile_view.dart',
      },
      'lib/features/milestones/presentation/dusk_shore_painter.dart': {
        'package:flutter/rendering.dart',
        // Mesh submission owns engine primitives; remove when Flutter exposes Vertices here.
        '../../../core/colored_triangles.dart',
        'board_camera.dart',
        'dusk_materials.dart',
        'dusk_surface.dart',
      },
      'lib/features/milestones/presentation/board_land_shapes.dart': {
        'package:flutter/painting.dart',
      },
      // Render-only material values; I/O and lifetime remain in ForestPictureCatalog.
      'lib/features/milestones/presentation/dusk_materials.dart': {
        'package:flutter/rendering.dart',
        '../../../core/raster_material.dart',
      },
      'lib/features/milestones/presentation/dusk_surface.dart': {
        'dusk_shore_geometry.dart',
        'prepared_terrain.dart',
        'package:flutter/rendering.dart',
        '../domain/water_view_data.dart',
        'board_land_shapes.dart',
        'dusk_materials.dart',
        'forest_geometry.dart',
      },
    };
    const practiceImports = <String, Set<String>>{
      'lib/features/dashboard/presentation/dashboard.dart': {
        'application_reset_dialog.dart',
        '../../onboarding/application/onboarding_draft.dart',
        '../../../core/theme/reflection_visual.dart',
        '../../reflection/application/reflection_store.dart',
        '../../practice/application/practice_controller.dart',
        '../../practice/presentation/practice_manager.dart',
        '../../../core/artwork/practice_artwork.dart',
        '../../../core/theme/practice_visual.dart',
      },
      'lib/features/dashboard/presentation/application_reset_dialog.dart': {
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
      },
      'lib/features/practice/presentation/practice_manager.dart': {
        '../../../core/artwork/practice_artwork.dart',
        '../../../core/theme/practice_visual.dart',
        '../../../core/theme/presentation/hajnal_context_menu.dart',
        '../../../core/theme/presentation/hajnal_rename_dialog.dart',
        '../application/practice_controller.dart',
        '../application/practice_store.dart',
        'practice_editor.dart',
      },
      'lib/features/practice/presentation/practice_editor.dart': {
        'package:flutter_svg/flutter_svg.dart',
        '../../../core/artwork/practice_artwork.dart',
        '../application/practice_controller.dart',
        '../application/practice_store.dart',
        '../../../core/editor/presentation/starter_question_row.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
      },
      // Immutable card snapshots share the existing card artwork and theme.
      // Remove with the snapshot renderer; no live storage state is imported.
      'lib/features/practice/presentation/practice_snapshot_surface.dart': {
        '../../../core/artwork/practice_artwork.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
      },
    };
    const panicImports = <String, Set<String>>{
      'lib/features/panic/presentation/panic_page.dart': {
        '../application/panic_store.dart', // Immutable recovery view data only.
        '../../../core/editor/application/writing_focus_preferences.dart',
        'survival_v2_page.dart',
        'dart:async',
        '../application/panic_controller.dart',
        'panic_dialogs.dart',
        'relapse_page.dart',
        'survival_page.dart',
      },
      'lib/features/panic/presentation/panic_dialogs.dart': {
        '../application/panic_controller.dart',
        '../../sponsor/application/contact_actions.dart',
      },
      'lib/features/panic/presentation/relapse_page.dart': {
        '../application/panic_controller.dart',
      },
      'lib/features/panic/presentation/survival_page.dart': {
        'survival_breathing_circle.dart',
        '../application/panic_store.dart', // Typed conflict, no persistence.
        '../../../core/voice/presentation/voice_memos.dart',
        '../../../core/theme/presentation/hajnal_system_surface.dart',
        '../../../core/editor/domain/editor_document.dart',
        '../../../core/editor/presentation/hajnal_editor.dart',
        'dart:async',
        '../application/panic_controller.dart',
        '../application/survival_controller.dart',
        'panic_dialogs.dart',
      },
      // V2 renders the existing controller and shared editor/voice contracts.
      // Remove this exact owner when the four-stage renderer is retired.
      'lib/features/panic/presentation/survival_v2_page.dart': {
        'survival_breathing_circle.dart',
        // Existing contact result port only; remove with the contact action UI.
        '../../sponsor/application/contact_actions.dart',
        '../application/panic_store.dart', // Typed conflict, no persistence.
        'dart:async',
        '../../../core/artwork/survival_artwork.dart',
        '../../../core/editor/application/writing_focus_preferences.dart',
        '../../../core/editor/domain/editor_document.dart',
        '../../../core/editor/presentation/full_page_writing_shell.dart',
        '../../../core/editor/presentation/hajnal_editor.dart',
        '../../../core/editor/presentation/writing_editor_pane.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/reflection_visual.dart',
        '../../../core/voice/presentation/voice_memos.dart',
        '../../../core/voice/presentation/voice_recording_control.dart',
        '../application/panic_controller.dart',
        '../application/survival_controller.dart',
        'panic_dialogs.dart',
        '../../../core/editor/presentation/writing_pager.dart',
      },
      // One shared live breathing renderer; no session/storage workflow.
      'lib/features/panic/presentation/survival_breathing_circle.dart': {
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
      },
    };
    // History reads only the view contract and its own renderers; the visual
    // treatment is shared by the history hero and event-node renderers.
    const historyImports = <String, Set<String>>{
      // Shared presentation intent/voice resolution for menu and reader only.
      // Remove with the resolver; it cannot reach storage or feature engines.
      'lib/features/history/presentation/history_event_actions.dart': {
        'package:flutter/foundation.dart',
        '../../../core/voice/application/voice_ports.dart',
        '../application/history_store.dart',
        'history_event_menu.dart',
      },
      'lib/features/history/presentation/history_page.dart': {
        'history_event_reader.dart',
        'history_period_menu.dart',
        '../../../core/voice/application/voice_coordinator.dart',
        '../application/history_timeline_rows.dart',
        'history_timeline.dart',
        '../application/history_controller.dart',
        '../application/history_store.dart',
        '../../../core/theme/history_visual.dart',
        'history_calendar.dart',
        'history_event_appearance.dart',
        'history_event_list.dart',
        'history_switch.dart',
        'history_deletion_dialog.dart',
      },
      'lib/features/history/presentation/history_calendar.dart': {
        '../../../core/calendar/application/calendar_navigation.dart',
        '../../../core/calendar/presentation/calendar_month_navigator.dart',
        'history_event_menu.dart',
        '../application/history_controller.dart',
        '../../../core/voice/application/voice_coordinator.dart',
        '../application/history_store.dart',
        '../../../core/theme/history_visual.dart',
        'history_event_list.dart',
        'history_event_appearance.dart',
        'history_switch.dart',
      },
      'lib/features/history/presentation/history_event_list.dart': {
        'history_event_menu.dart',
        '../application/history_controller.dart',
        '../../../core/voice/application/voice_coordinator.dart',
        '../application/history_store.dart',
        '../application/history_timeline_rows.dart',
        '../../../core/theme/history_visual.dart',
        'history_event_tile.dart',
      },
      'lib/features/history/presentation/history_event_tile.dart': {
        'history_event_actions.dart',
        '../application/history_controller.dart',
        '../../../core/voice/application/voice_coordinator.dart',
        'history_event_reader.dart',
        'history_event_menu.dart',
        '../../../core/editor/presentation/hajnal_editor.dart',
        '../application/history_store.dart',
        '../../../core/theme/history_visual.dart',
        'history_event_appearance.dart',
        'history_deletion_dialog.dart',
      },
      // Single variable-height index viewport; remove the package permission
      // when Flutter supports equivalent logical-row jumps publicly.
      'lib/features/history/presentation/history_timeline.dart': {
        '../../../core/theme/presentation/hajnal_context_menu.dart',
        'history_event_menu.dart',
        '../application/history_controller.dart',
        '../../../core/voice/application/voice_coordinator.dart',
        'package:scrollable_positioned_list/scrollable_positioned_list.dart',
        'package:intl/intl.dart',
        '../application/history_store.dart',
        '../application/history_timeline_rows.dart',
        '../../../core/theme/history_visual.dart',
        'history_event_list.dart',
        'history_event_tile.dart',
        'history_month_index.dart',
      },
      'lib/features/history/presentation/history_month_index.dart': {
        'package:intl/intl.dart',
        '../../../core/theme/history_visual.dart',
      },
      'lib/features/history/presentation/history_event_appearance.dart': {
        '../../../core/editor/application/writing_title.dart',
        '../../../core/theme/history_visual.dart',
        '../application/history_store.dart',
      },
      'lib/features/history/presentation/history_switch.dart': {
        '../../../core/theme/history_visual.dart',
      },
      // List, calendar and reader delegate actions to this one intent menu.
      // Remove when the shared menu is removed; persistence stays in its port.
      'lib/features/history/presentation/history_event_menu.dart': {
        '../../../core/theme/presentation/hajnal_context_menu.dart',
        'history_rename_dialog.dart',
        'dart:async',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../application/history_store.dart',
        'history_deletion_dialog.dart',
        'history_event_appearance.dart',
      },
      // Period intents use controller contracts and the same neutral popup.
      // Remove these exact registrations when this renderer is retired.
      'lib/features/history/presentation/history_rename_dialog.dart': {
        '../../../core/theme/presentation/hajnal_rename_dialog.dart',
      },
      'lib/features/history/presentation/history_period_menu.dart': {
        '../../../core/editor/application/writing_title.dart',
        '../../../core/theme/presentation/hajnal_context_menu.dart',
        '../application/history_controller.dart',
        '../application/history_store.dart',
        'history_deletion_dialog.dart',
        'history_event_tile.dart',
        'history_rename_dialog.dart',
      },
      // Read-only immutable event data and the shared voice/editor renderers.
      // Remove with the reader; no feature repository or domain engine access.
      'lib/features/history/presentation/history_event_reader.dart': {
        'history_event_actions.dart',
        '../../../core/editor/presentation/hajnal_editor.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/history_visual.dart',
        '../../../core/voice/application/voice_coordinator.dart',
        '../../../core/voice/application/voice_ports.dart',
        '../../../core/voice/presentation/voice_memos.dart',
        '../application/history_controller.dart',
        '../application/history_store.dart',
        'history_event_appearance.dart',
        'history_event_menu.dart',
      },
    };
    // The reflection renderer consumes its controller; dashboard owns the module subscription.
    const reflectionImports = <String, Set<String>>{
      'lib/features/reflection/presentation/reflection_page.dart': {
        '../../../core/editor/application/daily_entry_conflict.dart',
        '../application/practice_entry_store.dart',
        '../../practice/presentation/practice_snapshot_surface.dart',
        '../../practice/application/practice_controller.dart',
        '../../practice/application/practice_store.dart',
        '../../practice/presentation/practice_manager.dart',
        '../../../core/editor/presentation/full_page_writing_shell.dart',
        '../../../core/editor/presentation/writing_editor_pane.dart',
        '../../../core/artwork/reflection_dawn.dart',
        'dart:async',
        '../../../core/editor/domain/editor_document.dart',
        '../../../core/editor/presentation/hajnal_editor.dart',
        '../application/reflection_controller.dart',
        'voice_memos.dart',
        '../../../core/theme/reflection_visual.dart',
        '../../../core/editor/presentation/writing_pager.dart',
      },
      'lib/features/reflection/presentation/voice_diagnostics.dart': {
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/voice/application/voice_coordinator.dart',
      },
      // Historical practice editing owns only a controller and immutable
      // source snapshot; title/text/focus reuse the canonical writing renderers.
      // Remove with this direct editor, never permit a concrete data adapter.
      'lib/features/reflection/presentation/practice_entry_page.dart': {
        'dart:async',
        '../../practice/presentation/practice_snapshot_surface.dart',
        '../../../core/artwork/reflection_dawn.dart',
        '../../../core/editor/application/writing_focus_preferences.dart',
        '../../../core/editor/domain/editor_document.dart',
        '../../../core/editor/presentation/full_page_writing_shell.dart',
        '../../../core/editor/presentation/hajnal_editor.dart',
        '../../../core/editor/presentation/writing_editor_pane.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/reflection_visual.dart',
        '../application/practice_entry_controller.dart',
      },
    };
    const voicePresentationImports = {
      'dart:async',
      'package:flutter/material.dart',
      '../../../core/theme/domain/style_roles.dart',
      '../../../core/theme/hajnal_theme.dart',
      '../../../core/voice/application/voice_ports.dart',
      '../../../core/voice/application/voice_coordinator.dart',
      '../../../core/voice/presentation/voice_memos.dart',
      '../../../core/voice/presentation/voice_recording_waveform.dart',
      '../../../core/voice/presentation/voice_recording_control.dart',
      '../application/reflection_controller.dart',
      'voice_diagnostics.dart',
    };
    // Each new presentation owner has only the dependencies it actually renders.
    const meetingAndSharedVoiceImports = <String, Set<String>>{
      // Neutral, guarded title input; no feature state/storage. Remove with dialog.
      'lib/core/theme/presentation/hajnal_rename_dialog.dart': {'dart:async'},
      // Passive memo popup renderer only; no feature state or I/O.
      'lib/core/theme/presentation/hajnal_context_menu.dart': {
        '../hajnal_theme.dart',
      },
      'lib/core/theme/presentation/hajnal_month_calendar.dart': {
        'package:flutter/material.dart',
        'package:intl/intl.dart',
        '../domain/style_roles.dart',
        '../hajnal_theme.dart',
        '../meeting_visual.dart',
      },
      'lib/core/theme/presentation/hajnal_view_switch.dart': {
        'package:flutter/material.dart',
        '../domain/style_roles.dart',
        '../hajnal_theme.dart',
        '../history_visual.dart',
      },
      'lib/features/sponsor/presentation/sponsor_appointments.dart': {
        '../application/time_picker.dart',
        'package:flutter/material.dart',
        'package:intl/intl.dart',
        '../../../core/artwork/artwork_catalog.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/history_visual.dart',
        '../../../core/theme/meeting_visual.dart',
        '../../../core/theme/presentation/hajnal_month_calendar.dart',
        '../../../core/theme/presentation/hajnal_view_switch.dart',
        '../application/sponsor_controller.dart',
        '../application/sponsor_store.dart',
      },
      'lib/features/sponsor/presentation/sponsor_page.dart': {
        '../../../core/theme/sponsor_visual.dart',
        '../../onboarding/application/date_picker.dart',
        '../application/time_picker.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../application/contact_picker.dart',
        '../application/sponsor_controller.dart',
        'sponsor_appointments.dart',
        'sponsor_backups.dart',
        'sponsor_details.dart',
        'sponsor_work.dart',
        'sponsor_shared.dart',
      },
      'lib/features/sponsor/presentation/sponsor_shared.dart': {
        '../../../core/theme/sponsor_visual.dart',
        'package:intl/intl.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/meeting_visual.dart',
        '../application/contact_actions.dart',
        '../application/sponsor_controller.dart',
      },
      'lib/features/sponsor/presentation/sponsor_details.dart': {
        '../../../core/theme/sponsor_visual.dart',
        '../../onboarding/application/date_picker.dart',
        '../application/time_picker.dart',
        'dart:async',
        'package:intl/intl.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../application/contact_picker.dart',
        '../application/sponsor_controller.dart',
        '../application/sponsor_store.dart',
      },
      'lib/features/sponsor/presentation/sponsor_backups.dart': {
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../application/contact_actions.dart',
        '../application/contact_picker.dart',
        '../application/sponsor_controller.dart',
        '../application/sponsor_store.dart',
      },
      'lib/features/sponsor/presentation/sponsor_work.dart': {
        '../../../core/theme/sponsor_visual.dart',
        '../../onboarding/application/date_picker.dart',
        '../application/time_picker.dart',
        '../../../core/editor/domain/editor_document.dart',
        '../../../core/editor/presentation/hajnal_editor.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../application/contact_picker.dart',
        '../application/sponsor_controller.dart',
        '../application/sponsor_store.dart',
        'sponsor_details.dart',
        'sponsor_shared.dart',
      },
      'lib/core/voice/presentation/voice_memos.dart': {
        '../../theme/presentation/hajnal_context_menu.dart',
        'dart:async',
        'package:flutter/material.dart',
        // Shared voice presentation owns the decorative motif; no feature state.
        '../../artwork/reflection_dawn.dart',
        '../../theme/domain/style_roles.dart',
        '../../theme/hajnal_theme.dart',
        '../application/voice_ports.dart',
        '../application/voice_coordinator.dart',
        'voice_diagnostics.dart',
        'voice_seek_track.dart',
        'voice_time.dart',
      },
      // Shared voice presentation owns seek geometry/preview and the sole time formatter.
      'lib/core/voice/presentation/voice_seek_track.dart': {
        'dart:async',
        'package:flutter/material.dart',
        '../application/voice_coordinator.dart',
        '../application/voice_diagnostics.dart',
        '../application/voice_ports.dart',
        'voice_time.dart',
      },
      // Recorder waveform renders the shared bounded model and theme; no I/O.
      'lib/core/voice/presentation/voice_recording_waveform.dart': {
        'package:flutter/material.dart',
        '../../theme/hajnal_theme.dart',
        '../application/voice_coordinator.dart',
        '../application/voice_recording_levels.dart',
      },
      // One recorder intent/wave renderer shared by reflection and panic;
      // remove this exact composition owner if the shared control is retired.
      'lib/core/voice/presentation/voice_recording_control.dart': {
        '../application/voice_coordinator.dart',
        'voice_memos.dart',
        'voice_recording_waveform.dart',
      },
      'lib/core/voice/presentation/voice_diagnostics.dart': {
        'package:flutter/material.dart',
        '../../theme/domain/style_roles.dart',
        '../../theme/hajnal_theme.dart',
        '../application/voice_coordinator.dart',
      },
      'lib/features/meetings/presentation/meetings_page.dart': {
        '../../../core/theme/presentation/hajnal_month_calendar.dart',
        '../../../core/theme/meeting_visual.dart', // Shared meeting markers and stripes.
        'dart:async',
        'package:flutter/material.dart',
        'package:intl/intl.dart',
        '../../../core/artwork/artwork_catalog.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/voice/application/voice_coordinator.dart',
        '../application/meeting_store.dart',
        '../application/meetings_controller.dart',
        'meeting_detail.dart',
        'meeting_form.dart',
      },
      'lib/features/meetings/presentation/meeting_detail.dart': {
        '../../../core/theme/meeting_visual.dart', // Shared meeting visual policy.
        'dart:async',
        'package:flutter/material.dart',
        'package:intl/intl.dart',
        '../../../core/artwork/artwork_catalog.dart',
        '../../../core/editor/domain/editor_document.dart',
        '../../../core/editor/presentation/hajnal_editor.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/voice/application/voice_coordinator.dart',
        '../../../core/voice/presentation/voice_memos.dart',
        '../application/meeting_store.dart',
        '../application/meeting_memory_controller.dart',
        '../application/meetings_controller.dart',
      },
      'lib/features/meetings/presentation/meeting_form.dart': {
        'package:flutter/material.dart',
        'package:intl/intl.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../application/meeting_store.dart',
      },
    };
    // Quill and IME events are confined to the shared editor adapter.
    const sharedEditorImports = {
      'dart:async',
      'dart:math',
      'package:flutter/material.dart',
      'package:flutter_quill/flutter_quill.dart',
      'package:flutter_quill/quill_delta.dart',
      '../../theme/domain/style_roles.dart',
      '../../theme/hajnal_theme.dart',
      '../domain/editor_document.dart',
      'ime_transition.dart', // Shared editor owns the measured IME snapshot.
    };
    // Closed renderer contracts around the one editor/IME owner. The pane reads
    // immutable EditorDocument values; Quill and IME events stay in that owner.
    // Remove a registration when its shared renderer is removed.
    const sharedWritingImports = {
      // Neutral presentation-only owners; remove registrations with these renderers.
      'lib/core/editor/presentation/starter_question_row.dart': {
        '../../theme/hajnal_theme.dart',
      },
      'lib/core/editor/presentation/writing_pager.dart': {
        'dart:async',
        'package:flutter/gestures.dart',
      },
      'lib/core/editor/presentation/writing_editor_pane.dart': {
        '../domain/editor_document.dart',
        '../application/writing_focus_preferences.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/domain/style_roles.dart',
        'hajnal_editor.dart',
        'full_page_writing_shell.dart',
        'starter_question_row.dart',
      },
      'lib/core/editor/presentation/full_page_writing_shell.dart': {
        '../../theme/presentation/hajnal_system_surface.dart',
        '../application/writing_focus_preferences.dart',
        '../../../core/theme/hajnal_theme.dart',
        '../../../core/theme/domain/style_roles.dart',
        '../../../core/theme/reflection_visual.dart',
        'hajnal_editor.dart',
      },
      // Passive AnnotatedRegion values only; dependency_graph_test rejects
      // global system controls and channels in this exact theme owner.
      'lib/core/theme/presentation/hajnal_system_surface.dart': {
        'package:flutter/services.dart',
        '../hajnal_theme.dart',
      },
    };
    // Shared local browsing and chooser owners; no feature data or persistence.
    const calendarImports = <String, Set<String>>{
      'lib/features/onboarding/presentation/onboarding_calendar.dart': {
        '../../../core/calendar/application/calendar_navigation.dart',
        '../../../core/calendar/presentation/calendar_month_navigator.dart',
        '../../../core/calendar/presentation/calendar_gesture_surface.dart',
      },
      'lib/core/calendar/presentation/calendar_month_navigator.dart': {
        '../../theme/domain/style_roles.dart',
        '../../theme/hajnal_components.dart',
        '../../theme/hajnal_theme.dart',
        '../application/calendar_navigation.dart',
        'calendar_gesture_surface.dart',
      },
      'lib/core/calendar/presentation/calendar_gesture_surface.dart': {
        'package:flutter/gestures.dart',
        '../application/calendar_navigation.dart',
      },
    };
    final imports = RegExp(r"""^import\s+['"]([^'"]+)['"]""", multiLine: true);
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'))
        .toList();
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final forbidden in [
        'package:firebase_',
        'package:http/',
        'package:dio/',
        'package:sqflite/',
        'exptv2/',
        '/legacy/',
      ]) {
        expect(source, isNot(contains(forbidden)), reason: file.path);
      }
      if (file.path.contains('/presentation/')) {
        for (final match in imports.allMatches(source)) {
          final uri = match.group(1);
          expect(
            presentationImports.contains(uri) ||
                (walkImports[file.path]?.contains(uri) ?? false) ||
                (file.path ==
                        'lib/features/reflection/presentation/voice_memos.dart' &&
                    voicePresentationImports.contains(uri)) ||
                (file.path ==
                        'lib/core/editor/presentation/hajnal_editor.dart' &&
                    sharedEditorImports.contains(uri)) ||
                (sharedWritingImports[file.path]?.contains(uri) ?? false) ||
                (calendarImports[file.path]?.contains(uri) ?? false) ||
                (meetingAndSharedVoiceImports[file.path]?.contains(uri) ??
                    false) ||
                (practiceImports[file.path]?.contains(uri) ?? false) ||
                (milestoneImports[file.path]?.contains(uri) ?? false) ||
                (panicImports[file.path]?.contains(uri) ?? false) ||
                (historyImports[file.path]?.contains(uri) ?? false) ||
                (reflectionImports[file.path]?.contains(uri) ?? false) ||
                // Backup UI renders controller view state only; remove with the feature page.
                (file.path ==
                        'lib/features/backup/presentation/backup_page.dart' &&
                    const {
                      'dart:async',
                      'package:flutter/services.dart',
                      '../../../core/theme/hajnal_theme.dart',
                      '../../../core/theme/domain/style_roles.dart',
                      '../application/backup_controller.dart',
                    }.contains(uri)) ||
                (uri == '../../../core/theme/panic_visual.dart' &&
                    (file.path ==
                            'lib/features/dashboard/presentation/dashboard.dart' ||
                        file.path ==
                            'lib/features/panic/presentation/panic_page.dart' ||
                        file.path ==
                            'lib/features/panic/presentation/panic_dialogs.dart' ||
                        file.path ==
                            'lib/features/panic/presentation/relapse_page.dart')) ||
                // Only the existing Welcome SVG selects this render strategy.
                (file.path ==
                        'lib/features/onboarding/presentation/onboarding.dart' &&
                    uri ==
                        'package:vector_graphics/vector_graphics_compat.dart') ||
                (themeConsumers.contains(file.path) &&
                    themeImports.contains(uri)) ||
                (file.path == 'lib/core/theme/presentation/style_editor.dart' &&
                    editorImports.contains(uri)),
            isTrue,
            reason: '${file.path}: $uri',
          );
        }
      }
      if (source.contains('.into(') ||
          source.contains('db.delete(') ||
          source.contains('_db.delete(')) {
        expect([
          'lib/core/voice/data/voice_repository.dart',
          'lib/features/recovery/data/recovery_repository.dart',
          'lib/features/history/data/history_deletion_repository.dart',
          'lib/features/meetings/data/meeting_repository.dart',
          'lib/features/milestones/data/water_board_repository.dart',
          'lib/features/panic/data/panic_repository.dart',
          'lib/features/practice/data/practice_repository.dart',
          'lib/features/reflection/data/reflection_repository.dart',
          'lib/features/reflection/data/practice_entry_repository.dart',
          'lib/features/onboarding/data/onboarding_repository.dart',
          'lib/features/sponsor/data/sponsor_repository.dart',
          'lib/features/app_lock/data/lock_repository.dart',
          'lib/core/artwork/drift_artwork_store.dart',
          'lib/core/theme/data/style_repository.dart',
          // Flagged test data only; remove when the scroll-test build is retired.
          'lib/core/database/history_scroll_fixture.dart',
        ], contains(file.path));
      }
    }
  });
}
