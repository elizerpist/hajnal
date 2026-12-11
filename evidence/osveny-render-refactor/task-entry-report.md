# Entry, camera and preparation work

Status: implementation in review; this report is not an acceptance claim. The containing commit is the entry task commit (see `git log -- evidence/osveny-render-refactor/task-entry-report.md`). Overall acceptance, real-device/profile evidence and remaining work belong to the parent task.

## Implementation

- Main-menu diagnostics can be armed explicitly and select old/new rendering. The real button's pointer down/up, open handler, route and shell use one capture and operation. No trace starts merely by idling. The old route starts its controller immediately; the new route paints the shell before starting it.
- `WorldScene` holds full-world requirements and a viewport/halo initial subset without a camera in the world key. The preparation coordinator owns generation, deduplication, stale completion and shell/loading/usable/complete/error states. The preparer schedules templates and artwork sequentially in the new mode and retains the original concurrent mode for A/B.
- The first viewport publishes before remote artwork preparation finishes. A previous board subtree is retained while an incompatible revision loads; its controls are disabled. Matching target taps are held with their camera, world, theme and edit snapshot and are replayed only while those still match. A changed world with the same revision invalidates stale preparation. Remaining non-card resources finish before full geometry becomes active; pending thumbnails do not stop the visible world.
- `water-world-complete` is present when the current scene's requested extras have finished, and absent during preparation and errors. Theme requests invalidate it. It is an instrumentation hook, not a physical-frame timing claim.
- The route catalog retains 128 SVG pictures. The checked catalog has 31 distinct artwork grounds and three shore sprites; adding three basic roads, sand and both cinema sizes gives a conservative upper bound of 40 per theme, 80 for a two-theme handoff. The capacity test will fail if the catalog exceeds that bound.
- `usePreparedTerrain` defaults true and selects the legacy route, cache and concurrent picture scheduling when false. It is independent of the classic/dusk theme.

## Verification

All Flutter commands ran through Ubuntu proot and `/home/flutteruser/flutter/bin/flutter`, with no local APK build.

- RED: real menu route test reported `No element` for `pointer_up`; after wiring the existing pointer trace primitive it passed and asserts pointer-up, open begin and shell share the operation.
- RED: `v6_scene_asset_readiness_test.dart` found that a refresh with a pending thumbnail blocked or dropped interaction; after stale generation invalidation and retaining the previous scene, its three cases passed. The new scene is checked as absent until usable and then present while the thumbnail is still pending.
- RED: parallel initial picture reads and stale-result behavior were covered before the scheduler changes; the `render_entry_picture_scheduling_test.dart` exercises sequential new and concurrent legacy preparation.
- The coordinator, lifecycle boundary, event-turn yield, initial viewport and v6 readiness group: 14 passed. This includes retained-image timing, queued target replay, stale camera cancellation, and complete-key publication after a pending thumbnail resolves.
- `flutter test --no-pub test/milestones/render_entry_* test/milestones/alkony_iii_cold_theme_test.dart`: 24 passed after the scheduler and coordinator changes.
- Targeted `flutter analyze --no-pub` of 27 owned source/test paths: no issues.
- RED: synchronous serial jobs ran back-to-back and ignored cancellation scheduled on the next event turn; `render_entry_serial_yield_test.dart` captures both failures. The helper now yields an event turn between jobs and rechecks the ticket. An initial fake-async timer implementation blocked widget tests; the root-zone event-turn adapter restored those tests.

## Open review items and constraints

- The screen still contains substantial preparation orchestration and scene assembly despite the extracted lifecycle/preparer. `water_board_view.dart` is 2,440 lines and `water_page.dart` is 2,654 lines; they mix presentation and lifecycle concerns and need a focused responsibility split. `board_diagnostics.dart` is 1,597 lines; `hajnal_app.dart` 737 and dashboard 739. The new world coordinator is 79 lines, preparer 112, world scene 183, and picture catalog 281.
- Widget coverage checks queued target replay and stale-camera cancellation. Dedicated stale theme/edit cancellation and full retained image and hit parity are still needed. The current retained-subtree and target matching implementation is not by itself proof of pixel parity or every input path. Review its interaction with theme changes, pending cards, and navigation before acceptance.
- The coordinator's deferred complete status is now advanced only after the remaining requested extras finish; the `water-world-complete` hook mirrors that milestone. Final end-to-end stale theme and resource-error coverage is still required.
- Initial/full preparation and conservative draw behavior require final integration with the terrain worker. The parent must run complete boundary and relevant full suites, visual comparison, real profile A/B matrix, and assess trace evidence and physical timing. No n=10 or physical display result is claimed here.
