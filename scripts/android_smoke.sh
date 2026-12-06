#!/usr/bin/env bash
set -euo pipefail
adb_binary="$(type -P adb)"
adb() { timeout --kill-after=2s 30s "$adb_binary" "$@"; }
mkdir -p evidence
adb shell wm size 412x892
adb shell wm density 160
test_apk="$(find build/app/outputs/apk/androidTest -name '*.apk' -print -quit)"
test -n "$test_apk"
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb install -r -t "$test_apk"
capture_android_failure() {
  adb exec-out screencap -p > evidence/android-failure.png || true
  adb logcat -d -s 'flutter:*' 'System.err:*' 'AndroidRuntime:E' 'ActivityManager:I' > evidence/android-failure-logcat.txt || true
  adb logcat -d -s 'flutter:*' > evidence/water-recovery-logcat.txt || true
  adb shell uiautomator dump /sdcard/hajnal-failure.xml >/dev/null 2>&1 || true
  adb exec-out cat /sdcard/hajnal-failure.xml > evidence/android-failure-ui.xml || true
  for name in picker-water-upgrade-preview.png picker-water-upgrade-placement.txt \
      picker-water-upgrade-placement-before.png picker-water-upgrade-placement-before-ui.xml \
      picker-water-upgrade-placement-after.png picker-water-upgrade-placement-after-ui.xml \
      water-reset-before.png water-reset-before-ui.xml water-reset-after.png \
      water-reset-after-ui.xml water-reset.txt water-recovery-after.png water-recovery-after-ui.xml; do
    if adb shell test -s "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name"; then
      adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name" || true
    fi
  done
  while IFS= read -r path; do
    name="${path##*/}"
    case "$name" in
      water-placement-c*-r*.txt|water-placement-c*-r*.png|water-placement-c*-r*.xml)
        adb exec-out cat "$path" > "evidence/$name" || true;;
    esac
  done < <(adb shell 'ls -1 /sdcard/Android/data/hu.elizerpist.hajnal/files/water-placement-c*-r* 2>/dev/null' | tr -d '\r' || true)
  for stage in dashboard-missing reopen-missing cinema-missing native-failure; do
    for suffix in .png -ui.xml; do
      name="picker-water-upgrade-${stage}${suffix}"
      if adb shell test -s "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name"; then
        adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name" || true
      fi
    done
  done
  for name in v3-frame-profile.txt v4-frame-profile.txt v4-load-Basic-framestats.txt v4-load-Extended-framestats.txt; do
    if adb shell test -s "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name"; then
      adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/failed-$name" || true
    fi
  done
  for name in v6-valid-v17-water-before.txt v6-valid-v17-water-after.txt v7-valid-v18-water-before.txt v7-valid-v18-water-after.txt; do
    if adb shell test -s "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name"; then
      adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name" || true
    fi
  done
  for key in lookout garden_cinema holdsteg fenyszovo vampirkastely; do
    for size in 1 2 3; do
      for suffix in .txt -before.png -before-ui.xml -after.png -after-ui.xml; do
        name="water-station-${key}-size-${size}${suffix}"
        if adb shell test -s "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name"; then
          adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name" || true
        fi
      done
    done
  done
  for state in castle-1x1-photo-second castle-2x2-photo-second castle-3x3-photo-second castle-fullscreen-zoom castle-after-reset; do
    for suffix in .png -ui.xml; do
      name="picker-water-upgrade-v6-$state$suffix"
      if adb shell test -s "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name"; then
        adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name" || true
      fi
    done
  done
  for name in water-increment.txt water-increment-ui.xml water-increment-before-ui.xml water-increment.png picker-water-upgrade-button-timeout.png picker-water-upgrade-button-timeout-ui.xml picker-water-upgrade-reset.png picker-water-upgrade-cinema-before.png picker-water-upgrade-cinema-before-ui.xml picker-water-upgrade-cinema.png picker-water-upgrade-cinema-ui.xml picker-water-upgrade-reward.png picker-water-upgrade-v3-1x1-2D-locked.png picker-water-upgrade-v3-1x1-2D-reached.png picker-water-upgrade-v3-1x1-3D-locked.png picker-water-upgrade-v3-1x1-3D-reached.png picker-water-upgrade-v3-2x2-2D-locked.png picker-water-upgrade-v3-2x2-2D-reached.png picker-water-upgrade-v3-2x2-3D-locked.png picker-water-upgrade-v3-2x2-3D-reached.png; do
    if adb shell test -s "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name"; then
      adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name" || true
    fi
  done
  for state in compact fullscreen-2d fullscreen-3d reward-titleless cards-hidden cards-hidden-relaunch cards-restored cards-shown-relaunch load-Basic-before load-Basic-after load-Extended-before load-Extended-after; do
    for suffix in .png -ui.xml; do
      name="picker-water-upgrade-v5-$state$suffix"
      if adb shell test -s "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name"; then
        adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name" || true
      fi
    done
  done
  for size in 1 2; do
    for engine in Basic Extended; do
      for camera in 2D 3D; do
        for state in locked reached; do
          name="picker-water-upgrade-v4-${size}x${size}-${engine}-${camera}-${state}.png"
          if adb shell test -s "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name"; then
            adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name" || true
          fi
        done
      done
    done
  done
}
# Read only the sample written by the same live instrumented target process.
pullLiveFrameStats() {
  local name="$1" path="evidence/$1" pid
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "$path"
  pid="$(sed -n 's/^HAJNAL_TARGET package=hu[.]elizerpist[.]hajnal pid=\([0-9][0-9]*\)$/\1/p' "$path")"
  [[ "$pid" =~ ^[1-9][0-9]*$ ]]
  grep -Fxq "** Graphics info for pid $pid [hu.elizerpist.hajnal] **" "$path"
  grep -Eq '^Total frames rendered: [1-9][0-9]*[[:space:]]*$' "$path"
  grep -Fq -- '---PROFILEDATA---' "$path"
  grep -Eq '^[0-9]+,[0-9]+,[0-9]+,[0-9]+,-?[0-9]+(,[0-9]+)*,?[[:space:]]*$' "$path"
}
run_test() {
  local method="$1"
  local log="$2"
  local expected_version=()
  if [ -n "${3:-}" ]; then expected_version=(-e expectedWaterVersion "$3"); fi
  if [ -n "${4:-}" ]; then expected_version+=(-e castleSize "$4"); fi
  local deadline=6m
  if [ "$method" = verifyResetAndReward ]; then deadline=12m; fi
  if [ "$method" = verifyForestMilestones ]; then deadline=25m; fi
  if [ "$method" = verifyV6CastleSizesRewardsAndCamera ]; then deadline=25m; fi
  if [ "$method" = verifyV7Stations ]; then deadline=25m; fi
  if ! timeout --kill-after=2s "$deadline" "$adb_binary" shell am instrument -w \
    -e class "hu.elizerpist.hajnal.StarterSmokeTest#$method" \
    "${expected_version[@]}" \
    hu.elizerpist.hajnal.test/androidx.test.runner.AndroidJUnitRunner | tee "$log" ||
    ! grep -Eq '^OK \(1 test\)' "$log"; then
    capture_android_failure
    return 1
  fi
}
run_test nativePickerPersistenceAndNavigation evidence/android-first-test.log
adb shell am force-stop hu.elizerpist.hajnal
adb shell am start -n hu.elizerpist.hajnal/.MainActivity
run_test verifyRelaunch evidence/android-relaunch-test.log
cat evidence/android-first-test.log evidence/android-relaunch-test.log > evidence/android-test.log
adb shell cmd uimode night yes
adb shell am force-stop hu.elizerpist.hajnal
run_test nightPicker evidence/android-night-test.log
adb shell cmd uimode night no
run_test calendarDensity160 evidence/calendar-density160-test.log
adb exec-out run-as hu.elizerpist.hajnal cat files/calendar-density160.png > evidence/calendar-density160.png
python3 scripts/validate_png.py evidence/calendar-density160.png
adb shell wm size 618x1338
adb shell wm density 240
run_test calendarDensity240 evidence/calendar-density240-test.log
adb exec-out run-as hu.elizerpist.hajnal cat files/calendar-density240.png > evidence/calendar-density240.png
python3 scripts/validate_png.py evidence/calendar-density240.png
adb shell wm size 412x892
adb shell wm density 160
run_test appLockPinAndBackground evidence/lock-native-test.log
run_test launcherIcon evidence/lock-launcher-test.log
run_test prepareSponsorContactPicker evidence/contact-picker-prepare.log
adb shell am force-stop hu.elizerpist.hajnal
run_test nativeSponsorContactPickerCancel evidence/contact-picker-cancel.log
for name in onboarding dashboard-closed dashboard-open picker-open picker-night lock-real-setup lock-launcher; do
  adb exec-out run-as hu.elizerpist.hajnal cat "files/$name.png" > "evidence/$name.png"
  python3 scripts/validate_png.py "evidence/$name.png"
done
# Collect screenshots before flutter test removes the integration app.
# Platform authentication is simulated; the actual app widgets are rendered.
adb shell settings put global animator_duration_scale 1
adb shell settings put global window_animation_scale 1
adb shell settings put global transition_animation_scale 1
adb shell pm grant hu.elizerpist.hajnal android.permission.RECORD_AUDIO
(timeout 5m flutter test --no-pub integration_test/ci_integration_test.dart | tee evidence/artwork-test.log evidence/lock-visual-test.log) &
visual_pid=$!
for name in reflection panic; do
  ready=false
  for attempt in $(seq 1 90); do
    if adb shell run-as hu.elizerpist.hajnal test -f "files/editor-$name-ready" 2>/dev/null; then
      ready=true
      break
    fi
    if ! kill -0 "$visual_pid" 2>/dev/null; then
      wait "$visual_pid" || true
      capture_android_failure
      exit 1
    fi
    sleep 1
  done
  if [ "$ready" != true ]; then
    kill "$visual_pid" 2>/dev/null || true
    capture_android_failure
    exit 1
  fi
  adb exec-out screencap -p > "evidence/editor-$name.png"
  python3 scripts/validate_png.py "evidence/editor-$name.png"
  adb shell run-as hu.elizerpist.hajnal touch "files/editor-$name-copied"
done
ready=false
for attempt in $(seq 1 90); do
  if adb shell run-as hu.elizerpist.hajnal test -f files/editor-complete-ready 2>/dev/null; then
    ready=true
    break
  fi
  if ! kill -0 "$visual_pid" 2>/dev/null; then
    wait "$visual_pid" || true
    capture_android_failure
    exit 1
  fi
  sleep 1
done
if [ "$ready" != true ]; then
  kill "$visual_pid" 2>/dev/null || true
  capture_android_failure
  exit 1
fi
adb shell settings put global animator_duration_scale 0
adb shell settings put global window_animation_scale 0
adb shell settings put global transition_animation_scale 0
adb shell run-as hu.elizerpist.hajnal touch files/editor-complete-copied
# The two list rows are fixtures; recording and playback use the Android adapter.
# Disable both emulator network transports until the microphone flow completes.
adb shell svc wifi disable
adb shell svc data disable
for name in list recording diagnostics; do
  ready=false
  for attempt in $(seq 1 90); do
    if adb shell run-as hu.elizerpist.hajnal test -f "files/voice-$name-ready" 2>/dev/null; then
      ready=true
      break
    fi
    if ! kill -0 "$visual_pid" 2>/dev/null; then
      wait "$visual_pid" || true
      capture_android_failure
      exit 1
    fi
    sleep 1
  done
  if [ "$ready" != true ]; then
    kill "$visual_pid" 2>/dev/null || true
    capture_android_failure
    exit 1
  fi
  adb exec-out screencap -p > "evidence/voice-$name.png"
  python3 scripts/validate_png.py "evidence/voice-$name.png"
  adb shell run-as hu.elizerpist.hajnal touch "files/voice-$name-copied"
done
ready=false
for attempt in $(seq 1 90); do
  if adb shell run-as hu.elizerpist.hajnal test -f files/voice-complete-ready 2>/dev/null; then
    ready=true
    break
  fi
  if ! kill -0 "$visual_pid" 2>/dev/null; then
    wait "$visual_pid" || true
    capture_android_failure
    exit 1
  fi
  sleep 1
done
if [ "$ready" != true ]; then
  kill "$visual_pid" 2>/dev/null || true
  capture_android_failure
  exit 1
fi
adb shell svc wifi enable
adb shell svc data enable
adb shell run-as hu.elizerpist.hajnal touch files/voice-complete-copied
ready=false
for attempt in $(seq 1 300); do
  if adb shell run-as hu.elizerpist.hajnal test -f files/lock-visual-ready 2>/dev/null; then
    ready=true
    break
  fi
  if ! kill -0 "$visual_pid" 2>/dev/null; then
    wait "$visual_pid" || true
    capture_android_failure
    exit 1
  fi
  sleep 1
done
if [ "$ready" != true ]; then
  kill "$visual_pid" 2>/dev/null || true
  wait "$visual_pid" || true
  capture_android_failure
  exit 1
fi
missing=false
for name in practice-manager practice-editor boarding-welcome-1 boarding-welcome-2 boarding-welcome-3 boarding-date boarding-motivation boarding-modules boarding-sponsor boarding-sponsor-expanded calendar-years calendar-months calendar-today-outline style-editor style-preview-card style-onboarding style-lock lock-settings lock-pin-setup lock-biometric-step; do
  if ! adb shell run-as hu.elizerpist.hajnal test -s "files/$name.png" ||
     ! adb exec-out run-as hu.elizerpist.hajnal cat "files/$name.png" > "evidence/$name.png" ||
     ! python3 scripts/validate_png.py "evidence/$name.png"; then
    echo "Missing or invalid screenshot: $name" >&2
    missing=true
  fi
done
adb shell run-as hu.elizerpist.hajnal touch files/lock-visual-copied
visual_result=0
wait "$visual_pid" || visual_result=$?
if [ "$visual_result" -ne 0 ] || [ "$missing" = true ]; then
  capture_android_failure
  exit 1
fi
# The deterministic UI screenshot fixture relocates each station by SQL after
# actual deployment. Its exact coordinates must first be selected from the real
# D=3 candidate set in the on-device integration test; this does not assert
# that the UI's random selection returned those particular coordinates.
for size in 1 2; do
  grep -Fq "V4_D3_PROOF size=$size cinema=(8,5) dock=(9,10) chosen-from-valid-candidates" evidence/artwork-test.log
done
{
  printf '%s\n' 'The native screenshot test relocates already-deployed stations using SQL; the random UI choice is not asserted to select these anchors.'
  grep -o 'V4_D3_PROOF size=[12] cinema=(8,5) dock=(9,10) chosen-from-valid-candidates' evidence/artwork-test.log
} > evidence/v4-fixture-provenance.txt

# This emulator contains only test data. Remove the debug-signed package before
# testing the separately signed, normal profile APK and its upgrade path.
if adb shell pm path hu.elizerpist.hajnal | grep -q '^package:'; then
  adb uninstall hu.elizerpist.hajnal
fi
if adb shell pm path hu.elizerpist.hajnal.test | grep -q '^package:'; then
  adb uninstall hu.elizerpist.hajnal.test
fi
# Recovery cases: signed v14/v15 drafts and the failed-HUMAN v16 draft.
for fixture in d50b06a4d368:14 4b6f240775ce:15 b4e34d40c295:16; do
  short="${fixture%:*}"
  version="${fixture#*:}"
  adb install -r "$RUNNER_TEMP/hajnal_S0_HUMAN_${short}.apk"
  adb install -r -t "$RUNNER_TEMP/hajnal-signed-test.apk"
  run_test prepareUpgrade "evidence/v4-upgrade-$short-before.log" "$version"
  adb install -r build/app/outputs/flutter-apk/app-profile.apk
  adb shell am force-stop hu.elizerpist.hajnal
  run_test verifyUpgradeAndCorrect "evidence/v4-upgrade-$short-after.log"
  adb shell am force-stop hu.elizerpist.hajnal
  run_test verifyCorrectedRelaunch "evidence/v4-upgrade-$short-relaunch.log"
  adb uninstall hu.elizerpist.hajnal.test
  adb uninstall hu.elizerpist.hajnal
done
# Independent VALID v16 save, from the pinned signed draft candidate.
# No uninstall/data clear between the source and V5 install; this is a real upgrade.
adb install -r "$RUNNER_TEMP/hajnal_S0_HUMAN_b4e34d40c295.apk"
adb install -r -t "$RUNNER_TEMP/hajnal-signed-test.apk"
run_test prepareValidV16Upgrade evidence/v5-valid-v16-before.log 16
adb install -r build/app/outputs/flutter-apk/app-profile.apk
adb shell am force-stop hu.elizerpist.hajnal
run_test verifyValidV16Upgrade evidence/v5-valid-v16-after.log
adb shell am force-stop hu.elizerpist.hajnal
run_test verifyValidV16RelaunchAndReset evidence/v5-valid-v16-relaunch-reset.log
for name in v5-valid-v16-upgrade v5-valid-v16-upgrade-reset-root; do
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name.png" > "evidence/$name.png"
  python3 scripts/validate_png.py "evidence/$name.png"
done
adb uninstall hu.elizerpist.hajnal.test
adb uninstall hu.elizerpist.hajnal
# Signed, unpublished V17 draft: retain its full valid board through V18.
# This is separate from the published-release upgrade below.
adb install -r "$RUNNER_TEMP/hajnal_S0_HUMAN_23f7636b0619.apk"
adb install -r -t "$RUNNER_TEMP/hajnal-signed-test.apk"
run_test prepareV17Onboarding evidence/v6-valid-v17-onboarding.log 17
adb shell am force-stop hu.elizerpist.hajnal
run_test prepareValidV17Upgrade evidence/v6-valid-v17-before.log 17
run_test finishV17UpgradePreparation evidence/v6-valid-v17-finish.log 17
adb install -r build/app/outputs/flutter-apk/app-profile.apk
adb shell am force-stop hu.elizerpist.hajnal
run_test verifyValidV17Upgrade evidence/v6-valid-v17-after.log
for phase in before after; do
  name="v6-valid-v17-water-$phase.txt"
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name"
  test -s "evidence/$name"
done
cmp evidence/v6-valid-v17-water-before.txt evidence/v6-valid-v17-water-after.txt
adb exec-out cat /sdcard/Android/data/hu.elizerpist.hajnal/files/picker-water-upgrade-v6-valid-v17.png > evidence/picker-water-upgrade-v6-valid-v17.png
python3 scripts/validate_png.py evidence/picker-water-upgrade-v6-valid-v17.png
for size in 1 2 3; do
  for method in prepareV6CastleSize clearV6CastleRewards deployV6Lookout relocateV6Lookout deployV6Castle relocateV6Castle verifyV6CastleSizesRewardsAndCamera; do
    # Each separate instrumentation starts only after the prior app process exits.
    # The DB-only steps never launch an Activity, preventing competing SQLite opens.
    adb shell am force-stop hu.elizerpist.hajnal
    run_test "$method" "evidence/v6-castle-${size}-${method}.log" "" "$size"
    if [ "$method" = deployV6Castle ]; then
      for suffix in .txt -before.png -before-ui.xml -after.png -after-ui.xml; do
        name="water-station-vampirkastely-size-${size}${suffix}"
        adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name"
        test -s "evidence/$name"
        case "$suffix" in *.png) python3 scripts/validate_png.py "evidence/$name";; esac
      done
    fi
  done
done
for method in prepareV7Frontier deployV7FrontierCastle relocateV7FrontierCastle verifyV7FrontierTap verifyV7Stations; do
  adb shell am force-stop hu.elizerpist.hajnal
  run_test "$method" "evidence/v7-$method.log"
done
for state in frontier leghajokikoto viharkertesz castle-cards castle-tukor castle-hajnal castle-bastya lookout-photo weaver-picker weaver-2d weaver-3d; do
  name="picker-water-upgrade-v7-$state"
  for suffix in .png -ui.xml; do
    adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name$suffix" > "evidence/$name$suffix"
    test -s "evidence/$name$suffix"
    case "$suffix" in *.png) python3 scripts/validate_png.py "evidence/$name$suffix";; esac
  done
done
for state in castle-1x1-photo-second castle-2x2-photo-second castle-3x3-photo-second castle-fullscreen-zoom castle-after-reset; do
  name="picker-water-upgrade-v6-$state"
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name.png" > "evidence/$name.png"
  python3 scripts/validate_png.py "evidence/$name.png"
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name-ui.xml" > "evidence/$name-ui.xml"
  test -s "evidence/$name-ui.xml"
done
adb uninstall hu.elizerpist.hajnal.test
adb uninstall hu.elizerpist.hajnal
# Upgrade the exact signed V18 build previously delivered to the phone.
adb install -r "$RUNNER_TEMP/hajnal_S0_HUMAN_eccb54df2c4c.apk"
adb install -r -t "$RUNNER_TEMP/hajnal-signed-test.apk"
run_test prepareV17Onboarding evidence/v7-valid-v18-onboarding.log 18
adb shell am force-stop hu.elizerpist.hajnal
run_test prepareValidV18Upgrade evidence/v7-valid-v18-before.log 18
run_test finishV17UpgradePreparation evidence/v7-valid-v18-finish.log 18
adb install -r build/app/outputs/flutter-apk/app-profile.apk
adb shell am force-stop hu.elizerpist.hajnal
run_test verifyValidV18Upgrade evidence/v7-valid-v18-after.log
for phase in before after; do
  name="v7-valid-v18-water-$phase.txt"
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name" > "evidence/$name"
  test -s "evidence/$name"
done
cmp evidence/v7-valid-v18-water-before.txt evidence/v7-valid-v18-water-after.txt
adb uninstall hu.elizerpist.hajnal.test
adb uninstall hu.elizerpist.hajnal
test -s "$RUNNER_TEMP/hajnal-previous.apk"
adb install -r "$RUNNER_TEMP/hajnal-previous.apk"
adb install -r -t "$RUNNER_TEMP/hajnal-signed-test.apk"
run_test prepareUpgrade evidence/signed-before-upgrade.log
adb exec-out cat /sdcard/Android/data/hu.elizerpist.hajnal/files/picker-before-upgrade.png > evidence/picker-before-upgrade.png
adb exec-out cat /sdcard/Android/data/hu.elizerpist.hajnal/files/picker-before-upgrade-theme.txt > evidence/picker-before-upgrade-theme.txt
adb install -r build/app/outputs/flutter-apk/app-profile.apk
adb shell am force-stop hu.elizerpist.hajnal
run_test verifyUpgradeAndCorrect evidence/signed-after-upgrade.log
for name in picker-water-upgrade-preview picker-water-upgrade-placed; do
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name.png" > "evidence/$name.png"
  python3 scripts/validate_png.py "evidence/$name.png"
done
adb exec-out cat /sdcard/Android/data/hu.elizerpist.hajnal/files/picker-after-upgrade.png > evidence/picker-after-upgrade.png
adb exec-out cat /sdcard/Android/data/hu.elizerpist.hajnal/files/picker-after-upgrade-theme.txt > evidence/picker-after-upgrade-theme.txt
adb shell am force-stop hu.elizerpist.hajnal
run_test verifyCorrectedRelaunch evidence/signed-relaunch.log
adb shell am force-stop hu.elizerpist.hajnal
adb shell rm -f /sdcard/Android/data/hu.elizerpist.hajnal/files/v3-frame-profile.txt
run_test verifyResetAndReward evidence/signed-reset-reward.log
for name in picker-water-upgrade-reset picker-water-upgrade-cinema picker-water-upgrade-reward; do
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name.png" > "evidence/$name.png"
  python3 scripts/validate_png.py "evidence/$name.png"
done
for size in 1 2; do
  for camera in 2D 3D; do
    for state in locked reached; do
      name="picker-water-upgrade-v3-${size}x${size}-${camera}-${state}"
      adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name.png" > "evidence/$name.png"
      python3 scripts/validate_png.py "evidence/$name.png"
    done
  done
done
pullLiveFrameStats v3-frame-profile.txt
# N1: normal signed HUMAN candidate, not an integration-test entrypoint.
# Record the exact tested bytes and installed package identity beside the UI evidence.
sha256sum build/app/outputs/flutter-apk/app-profile.apk > evidence/v5-native-apk-sha256.txt
cp candidate/candidate.json evidence/v5-native-candidate.json
cp "$RUNNER_TEMP/hajnal-signature.txt" evidence/v5-native-signature.txt
python3 scripts/signing_certificate.py evidence/v5-native-signature.txt scripts/hajnal_signer.sha256
adb shell dumpsys package hu.elizerpist.hajnal > evidence/v5-native-package.txt
for method in captureV5NativeStatesAndHideCards verifyV5HiddenCardsRelaunch verifyV5ShownCardsRelaunch; do
  adb shell am force-stop hu.elizerpist.hajnal
  run_test "$method" "evidence/v5-native-$method.log"
done
for state in compact fullscreen-2d fullscreen-3d reward-titleless cards-hidden cards-hidden-relaunch cards-restored cards-shown-relaunch; do
  name="picker-water-upgrade-v5-$state"
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name.png" > "evidence/$name.png"
  python3 scripts/validate_png.py "evidence/$name.png"
  adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name-ui.xml" > "evidence/$name-ui.xml"
  test -s "evidence/$name-ui.xml"
done
adb shell am force-stop hu.elizerpist.hajnal
run_test verifyRewardRelaunch evidence/signed-reward-relaunch.log
adb exec-out cat /sdcard/Android/data/hu.elizerpist.hajnal/files/picker-water-upgrade-reward-reopen.png > evidence/picker-water-upgrade-reward-reopen.png
python3 scripts/validate_png.py evidence/picker-water-upgrade-reward-reopen.png
adb exec-out cat /sdcard/Android/data/hu.elizerpist.hajnal/files/picker-water-upgrade-reward-reopen-ui.xml > evidence/picker-water-upgrade-reward-reopen-ui.xml
test -s evidence/picker-water-upgrade-reward-reopen-ui.xml
cat evidence/signed-before-upgrade.log evidence/signed-after-upgrade.log evidence/signed-relaunch.log evidence/signed-reset-reward.log evidence/signed-reward-relaunch.log > evidence/signed-upgrade-test.log
for short in d50b06a4d368 4b6f240775ce b4e34d40c295; do
  for phase in before after relaunch; do
    printf '\nV4 signed upgrade %s %s\n' "$short" "$phase" >> evidence/signed-upgrade-test.log
    cat "evidence/v4-upgrade-$short-$phase.log" >> evidence/signed-upgrade-test.log
  done
done

cat evidence/v5-valid-v16-before.log evidence/v5-valid-v16-after.log evidence/v5-valid-v16-relaunch-reset.log >> evidence/signed-upgrade-test.log
cat evidence/v6-valid-v17-onboarding.log evidence/v6-valid-v17-before.log evidence/v6-valid-v17-finish.log evidence/v6-valid-v17-after.log evidence/v6-castle-[123]-*.log evidence/v7-*.log >> evidence/signed-upgrade-test.log
cat evidence/v5-native-captureV5NativeStatesAndHideCards.log evidence/v5-native-verifyV5HiddenCardsRelaunch.log evidence/v5-native-verifyV5ShownCardsRelaunch.log >> evidence/signed-upgrade-test.log

# V4 uses the same signed application after the previous-release upgrade.
adb shell am force-stop hu.elizerpist.hajnal
run_test verifyForestMilestones evidence/v4-forest-test.log
for size in 1 2; do
  for engine in Basic Extended; do
    for camera in 2D 3D; do
      for state in locked reached; do
        name="picker-water-upgrade-v4-${size}x${size}-${engine}-${camera}-${state}"
        adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name.png" > "evidence/$name.png"
        python3 scripts/validate_png.py "evidence/$name.png"
      done
    done
  done
done
{
  printf 'Android version: '; adb shell getprop ro.build.version.release
  printf 'Android SDK: '; adb shell getprop ro.build.version.sdk
  printf 'Model: '; adb shell getprop ro.product.model
  printf 'Hardware: '; adb shell getprop ro.hardware
  printf 'Graphics: '; adb shell getprop ro.hardware.egl
  printf 'Vulkan: '; adb shell getprop ro.hardware.vulkan
  printf 'Emulator: '; adb shell getprop ro.kernel.qemu
  adb shell dumpsys SurfaceFlinger | grep -m 1 -E 'GLES|RenderEngine|OpenGL' || true
} > evidence/v4-device-profile.txt
adb shell rm -f /sdcard/hajnal-v4-camera.mp4
(timeout --kill-after=2s 120s "$adb_binary" shell screenrecord --time-limit 120 /sdcard/hajnal-v4-camera.mp4) &
record_pid=$!
adb shell am force-stop hu.elizerpist.hajnal
camera_result=0
adb shell rm -f /sdcard/Android/data/hu.elizerpist.hajnal/files/v4-frame-profile.txt
run_test verifyForestCameraFrames evidence/v4-camera-test.log || camera_result=$?
adb shell killall -2 screenrecord || true
wait "$record_pid" || true
adb exec-out cat /sdcard/hajnal-v4-camera.mp4 > evidence/v4-camera.mp4
test -s evidence/v4-camera.mp4
test "$camera_result" -eq 0
pullLiveFrameStats v4-frame-profile.txt
cat evidence/v4-forest-test.log evidence/v4-camera-test.log >> evidence/signed-upgrade-test.log

# The recorded five-tile bug sequence above is separate from this load profile.
# Kotlin and test/milestones/v4_load_fixture_test.dart read this same fixture.
adb shell am force-stop hu.elizerpist.hajnal
run_test verifyForestLoadFixture evidence/v4-load-fixture-test.log
cp android/app/src/androidTest/assets/v4_load_fixture.json evidence/v4-load-fixture.json
sha256sum evidence/v4-load-fixture.json > evidence/v4-load-fixture.sha256
cp evidence/v4-device-profile.txt evidence/v4-load-device-profile.txt
for engine in Basic Extended; do
  adb shell am force-stop hu.elizerpist.hajnal
  adb shell rm -f "/sdcard/Android/data/hu.elizerpist.hajnal/files/v4-load-$engine-framestats.txt"
  run_test "profileForest$engine" "evidence/v4-load-$engine-test.log"
  # Fetch both states before validating either, so a failed assertion keeps
  # the other already-captured screenshot and UI tree for diagnosis.
  for phase in before after; do
    name="picker-water-upgrade-v5-load-$engine-$phase"
    adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name.png" > "evidence/$name.png"
    adb exec-out cat "/sdcard/Android/data/hu.elizerpist.hajnal/files/$name-ui.xml" > "evidence/$name-ui.xml"
  done
  for phase in before after; do
    name="picker-water-upgrade-v5-load-$engine-$phase"
    python3 scripts/validate_png.py "evidence/$name.png"
    test -s "evidence/$name-ui.xml"
  done
  pullLiveFrameStats "v4-load-$engine-framestats.txt"
done
