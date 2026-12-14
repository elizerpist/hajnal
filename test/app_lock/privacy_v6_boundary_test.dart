import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _kotlin = 'android/app/src/main/kotlin/hu/elizerpist/hajnal';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('Recents branding only supplies an opaque public task background', () {
    final source = _read('$_kotlin/RecentsPrivacy.kt');
    expect(
      source,
      contains('Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU'),
    );
    expect(source, contains('ActivityManager.TaskDescription.Builder()'));
    expect(source, contains('setBackgroundColor(background or Color.BLACK)'));
    expect(
      source,
      contains('setLabel(info.loadLabel(activity.packageManager).toString())'),
    );
    expect(source, contains('setIcon(info.icon)'));
    for (final forbidden in [
      'privacy_eye',
      'FLAG_SECURE',
      'clearFlags',
      'setRecentsScreenshotEnabled',
      'getDeclared',
      'reflection',
      'excludeFromRecents',
      'Thread.sleep',
    ]) {
      expect(source, isNot(contains(forbidden)), reason: forbidden);
    }
    final main = _read('$_kotlin/MainActivity.kt');
    expect(
      main,
      contains(
        'RecentsPrivacy.apply(this, getColor(R.color.privacy_background))',
      ),
    );
    expect(main, contains('call.argument<Number>("background")'));
    expect(main, contains('RecentsPrivacy.apply(this, background.toInt())'));
  });

  test(
    'A/B/C probe is synthetic and absent from production/profile manifest',
    () {
      final debug = _read('android/app/src/debug/AndroidManifest.xml');
      expect(debug, contains('.RecentsPrivacyProbeActivity'));
      for (final variant in ['main', 'profile']) {
        expect(
          _read('android/app/src/$variant/AndroidManifest.xml'),
          isNot(contains('RecentsPrivacyProbe')),
        );
      }
      final probe = _read(
        'android/app/src/debug/kotlin/hu/elizerpist/hajnal/RecentsPrivacyProbeActivity.kt',
      );
      expect(probe, contains('setRecentsScreenshotEnabled(false)'));
      expect(
        probe,
        contains('window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)'),
      );
      expect(probe, contains('RecentsPrivacy.apply(this, BACKGROUND_A)'));
      expect(probe, contains('C: LIVE SYNTHETIC COVER'));
      expect(
        probe,
        contains('override fun onWindowFocusChanged(hasFocus: Boolean)'),
      );
      expect(probe, contains('if (!hasFocus) cover()'));
      for (final forbidden in [
        'SQLite',
        'sharedPreferences',
        'clearApplicationUserData',
        'setRecentsScreenshotEnabled(true)',
        'clearFlags',
      ]) {
        expect(probe, isNot(contains(forbidden)), reason: forbidden);
      }
      final script = _read('scripts/reflection_v6_privacy_control.sh');
      expect(script, contains('am kill hu.elizerpist.hajnal'));
      expect(script, isNot(contains('pm clear')));
      expect(script, isNot(contains('force-stop')));
      expect(script, contains('process-gone'));
    },
  );
}
