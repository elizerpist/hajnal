#!/usr/bin/env bash
set -euo pipefail
for file in voice-list.png voice-recording.png voice-diagnostics.png editor-reflection.png editor-panic.png practice-manager.png practice-editor.png boarding-welcome-1.png boarding-welcome-2.png boarding-welcome-3.png boarding-date.png boarding-motivation.png boarding-modules.png boarding-sponsor.png boarding-sponsor-expanded.png html-closed.png html-open.png onboarding.png dashboard-closed.png dashboard-open.png picker-open.png picker-night.png picker-before-upgrade.png picker-after-upgrade.png picker-water-upgrade-preview.png picker-water-upgrade-placed.png picker-water-upgrade-reset.png picker-water-upgrade-cinema.png picker-water-upgrade-reward.png picker-water-upgrade-reward-reopen.png picker-water-upgrade-v3-1x1-2D-locked.png picker-water-upgrade-v3-1x1-2D-reached.png picker-water-upgrade-v3-1x1-3D-locked.png picker-water-upgrade-v3-1x1-3D-reached.png picker-water-upgrade-v3-2x2-2D-locked.png picker-water-upgrade-v3-2x2-2D-reached.png picker-water-upgrade-v3-2x2-3D-locked.png picker-water-upgrade-v3-2x2-3D-reached.png picker-water-upgrade-v4-1x1-Basic-2D-locked.png picker-water-upgrade-v4-1x1-Basic-2D-reached.png picker-water-upgrade-v4-1x1-Basic-3D-locked.png picker-water-upgrade-v4-1x1-Basic-3D-reached.png picker-water-upgrade-v4-1x1-Extended-2D-locked.png picker-water-upgrade-v4-1x1-Extended-2D-reached.png picker-water-upgrade-v4-1x1-Extended-3D-locked.png picker-water-upgrade-v4-1x1-Extended-3D-reached.png picker-water-upgrade-v4-2x2-Basic-2D-locked.png picker-water-upgrade-v4-2x2-Basic-2D-reached.png picker-water-upgrade-v4-2x2-Basic-3D-locked.png picker-water-upgrade-v4-2x2-Basic-3D-reached.png picker-water-upgrade-v4-2x2-Extended-2D-locked.png picker-water-upgrade-v4-2x2-Extended-2D-reached.png picker-water-upgrade-v4-2x2-Extended-3D-locked.png picker-water-upgrade-v4-2x2-Extended-3D-reached.png v4-forest-test.log v4-camera-test.log v4-fixture-provenance.txt v4-load-fixture-test.log v4-load-fixture.json v4-load-fixture.sha256 v4-load-device-profile.txt v4-load-Basic-test.log v4-load-Basic-framestats.txt v4-load-Extended-test.log v4-load-Extended-framestats.txt v4-device-profile.txt v4-frame-profile.txt v4-camera.mp4 picker-before-upgrade-theme.txt picker-after-upgrade-theme.txt previous-apk-badging.txt new-apk-badging.txt previous-merged-manifest.txt new-merged-manifest.txt previous-resources.txt new-resources.txt flutter-test.log android-test.log android-night-test.log artwork-test.log signed-upgrade-test.log v3-frame-profile.txt lock-logo-status.txt lock-settings-status.txt lock-visual-test.log lock-native-test.log lock-launcher-test.log lock-real-setup.png lock-launcher.png lock-settings.png lock-pin-setup.png lock-biometric-step.png lock-settings-comparison.png lock-pin-setup-comparison.png lock-biometric-step-comparison.png calendar-years.png calendar-months.png calendar-today-outline.png style-editor.png style-preview-card.png style-onboarding.png style-lock.png launcher-mask-circle.png launcher-mask-rounded.png calendar-density160.png calendar-density240.png; do
  test -s "evidence/$file"
done
tag="hajnal-s0-${GITHUB_SHA:0:12}"
if ! gh release view "$tag" --json tagName >/dev/null 2>&1; then
  gh release create "$tag" --target "$GITHUB_SHA" --draft --title "Hajnal S0 ${GITHUB_SHA:0:12}" --notes "Evidence draft for commit $GITHUB_SHA. Run: $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
fi
draft="$(gh release view "$tag" --json isDraft --jq '.isDraft')"
target="$(gh release view "$tag" --json targetCommitish --jq '.targetCommitish')"
tag_sha="$(git ls-remote origin "refs/tags/$tag" "refs/tags/$tag^{}" | awk '/\^\{\}$/{peeled=$1} !/\^\{\}$/{tag=$1} END {print peeled ? peeled : tag}')"
if [ -n "$tag_sha" ]; then
  test "$tag_sha" = "$GITHUB_SHA"
else
  test "$draft" = true
  test "$target" = "$GITHUB_SHA"
fi
existing="$(gh release view "$tag" --json assets --jq '.assets[].name')"
for file in evidence/voice-list.png evidence/voice-recording.png evidence/voice-diagnostics.png evidence/editor-reflection.png evidence/editor-panic.png evidence/practice-manager.png evidence/practice-editor.png evidence/boarding-welcome-1.png evidence/boarding-welcome-2.png evidence/boarding-welcome-3.png evidence/boarding-date.png evidence/boarding-motivation.png evidence/boarding-modules.png evidence/boarding-sponsor.png evidence/boarding-sponsor-expanded.png evidence/html-closed.png evidence/html-open.png evidence/onboarding.png evidence/dashboard-closed.png evidence/dashboard-open.png evidence/picker-open.png evidence/picker-night.png evidence/picker-before-upgrade.png evidence/picker-after-upgrade.png evidence/picker-water-upgrade-preview.png evidence/picker-water-upgrade-placed.png evidence/picker-water-upgrade-reset.png evidence/picker-water-upgrade-cinema.png evidence/picker-water-upgrade-reward.png evidence/picker-water-upgrade-reward-reopen.png evidence/picker-water-upgrade-v3-1x1-2D-locked.png evidence/picker-water-upgrade-v3-1x1-2D-reached.png evidence/picker-water-upgrade-v3-1x1-3D-locked.png evidence/picker-water-upgrade-v3-1x1-3D-reached.png evidence/picker-water-upgrade-v3-2x2-2D-locked.png evidence/picker-water-upgrade-v3-2x2-2D-reached.png evidence/picker-water-upgrade-v3-2x2-3D-locked.png evidence/picker-water-upgrade-v3-2x2-3D-reached.png evidence/picker-water-upgrade-v4-1x1-Basic-2D-locked.png evidence/picker-water-upgrade-v4-1x1-Basic-2D-reached.png evidence/picker-water-upgrade-v4-1x1-Basic-3D-locked.png evidence/picker-water-upgrade-v4-1x1-Basic-3D-reached.png evidence/picker-water-upgrade-v4-1x1-Extended-2D-locked.png evidence/picker-water-upgrade-v4-1x1-Extended-2D-reached.png evidence/picker-water-upgrade-v4-1x1-Extended-3D-locked.png evidence/picker-water-upgrade-v4-1x1-Extended-3D-reached.png evidence/picker-water-upgrade-v4-2x2-Basic-2D-locked.png evidence/picker-water-upgrade-v4-2x2-Basic-2D-reached.png evidence/picker-water-upgrade-v4-2x2-Basic-3D-locked.png evidence/picker-water-upgrade-v4-2x2-Basic-3D-reached.png evidence/picker-water-upgrade-v4-2x2-Extended-2D-locked.png evidence/picker-water-upgrade-v4-2x2-Extended-2D-reached.png evidence/picker-water-upgrade-v4-2x2-Extended-3D-locked.png evidence/picker-water-upgrade-v4-2x2-Extended-3D-reached.png evidence/v4-forest-test.log evidence/v4-camera-test.log evidence/v4-fixture-provenance.txt evidence/v4-load-fixture-test.log evidence/v4-load-fixture.json evidence/v4-load-fixture.sha256 evidence/v4-load-device-profile.txt evidence/v4-load-Basic-test.log evidence/v4-load-Basic-framestats.txt evidence/v4-load-Extended-test.log evidence/v4-load-Extended-framestats.txt evidence/v4-device-profile.txt evidence/v4-frame-profile.txt evidence/v4-camera.mp4 evidence/picker-before-upgrade-theme.txt evidence/picker-after-upgrade-theme.txt evidence/previous-apk-badging.txt evidence/new-apk-badging.txt evidence/previous-merged-manifest.txt evidence/new-merged-manifest.txt evidence/previous-resources.txt evidence/new-resources.txt evidence/flutter-test.log evidence/android-test.log evidence/android-night-test.log evidence/artwork-test.log evidence/signed-upgrade-test.log evidence/v3-frame-profile.txt evidence/lock-logo-status.txt evidence/lock-settings-status.txt evidence/lock-visual-test.log evidence/lock-native-test.log evidence/lock-launcher-test.log evidence/lock-real-setup.png evidence/lock-launcher.png evidence/lock-settings.png evidence/lock-pin-setup.png evidence/lock-biometric-step.png evidence/lock-settings-comparison.png evidence/lock-pin-setup-comparison.png evidence/lock-biometric-step-comparison.png evidence/calendar-years.png evidence/calendar-months.png evidence/calendar-today-outline.png evidence/style-editor.png evidence/style-preview-card.png evidence/style-onboarding.png evidence/style-lock.png evidence/launcher-mask-circle.png evidence/launcher-mask-rounded.png evidence/calendar-density160.png evidence/calendar-density240.png; do
  if ! printf '%s\n' "$existing" | grep -Fxq "$(basename "$file")"; then
    test "$draft" = true
    gh release upload "$tag" "$file"
  fi
done
for state in compact fullscreen-2d fullscreen-3d reward-titleless cards-hidden cards-hidden-relaunch cards-restored cards-shown-relaunch; do
  for suffix in .png -ui.xml; do
    file="evidence/picker-water-upgrade-v5-$state$suffix"
    test -s "$file"
    if ! printf '%s\n' "$existing" | grep -Fxq "$(basename "$file")"; then
      test "$draft" = true
      gh release upload "$tag" "$file"
    fi
  done
done
for engine in Basic Extended; do
  for phase in before after; do
    for suffix in .png -ui.xml; do
      file="evidence/picker-water-upgrade-v5-load-$engine-$phase$suffix"
      test -s "$file"
      if ! printf '%s\n' "$existing" | grep -Fxq "$(basename "$file")"; then
        test "$draft" = true
        gh release upload "$tag" "$file"
      fi
    done
  done
done
for file in \
  evidence/v6-valid-v17-water-before.txt \
  evidence/v6-valid-v17-water-after.txt \
  evidence/v7-valid-v18-water-before.txt \
  evidence/v7-valid-v18-water-after.txt \
  evidence/picker-water-upgrade-v6-valid-v17.png; do
  test -s "$file"
  if ! printf '%s\n' "$existing" | grep -Fxq "$(basename "$file")"; then
    test "$draft" = true
    gh release upload "$tag" "$file"
  fi
done
for state in castle-1x1-photo-second castle-2x2-photo-second castle-3x3-photo-second castle-fullscreen-zoom castle-after-reset; do
  for suffix in .png -ui.xml; do
    file="evidence/picker-water-upgrade-v6-$state$suffix"
    test -s "$file"
    if ! printf '%s\n' "$existing" | grep -Fxq "$(basename "$file")"; then
      test "$draft" = true
      gh release upload "$tag" "$file"
    fi
  done
done
for state in frontier leghajokikoto viharkertesz castle-cards castle-tukor castle-hajnal castle-bastya lookout-photo weaver-picker weaver-2d weaver-3d; do
  for suffix in .png -ui.xml; do
    file="evidence/picker-water-upgrade-v7-$state$suffix"
    test -s "$file"
    if ! printf '%s\n' "$existing" | grep -Fxq "$(basename "$file")"; then
      test "$draft" = true
      gh release upload "$tag" "$file"
    fi
  done
done
