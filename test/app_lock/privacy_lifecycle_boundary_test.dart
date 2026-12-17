import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hajnal/core/theme/domain/style_definitions.dart';

const _resources = 'android/app/src/main/res';

String _read(String path) => File(path).readAsStringSync();

String _body(String source, String start, String end) {
  final from = source.indexOf(start);
  expect(from, greaterThanOrEqualTo(0), reason: 'Missing $start');
  final to = source.indexOf(end, from + start.length);
  expect(to, greaterThan(from), reason: 'Missing $end after $start');
  return source.substring(from, to);
}

void main() {
  test('foreground focus loss does not own the visual background cover', () {
    final controller = _read(
      'lib/features/app_lock/application/lock_controller.dart',
    );
    final gate = _read('lib/features/app_lock/presentation/lock_gate.dart');
    final app = _read('lib/app/hajnal_app.dart');
    final inactive = _body(controller, 'void inactive()', 'void background()');
    expect(inactive, isNot(contains('_backgrounded =')));
    expect(controller, contains('bool get backgrounded => _backgrounded'));
    expect(gate, contains('controller.locked || controller.backgrounded'));
    expect(gate, isNot(contains('controller.obscured')));
    expect(
      _body(
        app,
        'void didChangeAppLifecycleState(',
        'void _voiceLockChanged()',
      ),
      contains('state == AppLifecycleState.hidden'),
    );
    for (final forbidden in [
      'Timer(',
      'Future.delayed',
      'screenshotCallback',
    ]) {
      expect(inactive, isNot(contains(forbidden)));
    }
  });

  test('native snapshot protection remains bound to active lifecycle', () {
    final android = _read(
      'android/app/src/main/kotlin/hu/elizerpist/hajnal/MainActivity.kt',
    );
    expect(android, contains('setRecentsScreenshotEnabled(false)'));
    expect(android, isNot(contains('setRecentsScreenshotEnabled(true)')));
    expect(
      _body(
        android,
        'override fun onCreate(',
        'override fun configureFlutterEngine',
      ),
      contains('Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU'),
    );
    final pause = _body(
      android,
      'override fun onPause()',
      'private fun finishTimePicker',
    );
    expect(pause, contains('privacyResumed = false'));
    expect(
      pause,
      contains('window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)'),
    );
    expect(pause, contains('super.onPause()'));
    expect(
      pause.indexOf('privacyResumed = false'),
      lessThan(pause.indexOf('FLAG_SECURE')),
    );
    expect(
      pause.indexOf('FLAG_SECURE'),
      lessThan(pause.indexOf('super.onPause()')),
    );
    final reveal = _body(android, '"reveal" ->', '"privacyColors" ->');
    expect(
      reveal,
      contains(
        'if (privacyResumed) window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)',
      ),
    );
    expect(RegExp(r'clearFlags\(').allMatches(android), hasLength(1));
    expect(
      _body(android, 'override fun onResume()', 'override fun onPause()'),
      isNot(contains('clearFlags')),
    );
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    expect(manifest, isNot(contains('android:excludeFromRecents="true"')));
    expect(manifest, contains('android:theme="@style/LaunchTheme"'));
    expect(manifest, contains('android:resource="@style/NormalTheme"'));

    final scene = _read('ios/Runner/SceneDelegate.swift');
    expect(scene, contains('sceneWillResignActive'));
    expect(
      scene,
      contains('windowScene.windows where window.viewWithTag(880032) == nil'),
    );
    expect(scene, contains('eye.slash'));
    expect(scene, contains('cover.backgroundColor = Self.privacyBackground'));
    expect(scene, contains('icon.tintColor = Self.privacyAccent'));
    expect(scene, contains('window.addSubview(cover)'));
    expect(scene, contains('super.sceneWillResignActive(scene)'));
    expect(
      scene.indexOf('window.addSubview(cover)'),
      lessThan(scene.indexOf('super.sceneWillResignActive(scene)')),
    );
    expect(scene, isNot(contains('removeFromSuperview')));
    final delegate = _read('ios/Runner/AppDelegate.swift');
    final iosReveal = _body(
      delegate,
      'case "reveal":',
      'case "privacyColors":',
    );
    expect(iosReveal, contains('scene.activationState == .foregroundActive'));
    expect(
      iosReveal,
      contains('window.viewWithTag(880032)?.removeFromSuperview()'),
    );
    expect(delegate, contains('SceneDelegate.setPrivacyColors'));
    expect(
      _read('lib/core/platform/lock_guard.dart'),
      contains("'privacyColors'"),
    );
  });

  test('all native window themes use the same safe opaque fallback', () {
    final styleFiles = Directory(_resources)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('/styles.xml'))
        .toList();
    for (final qualifier in [
      'values',
      'values-night',
      'values-v31',
      'values-night-v31',
    ]) {
      expect(
        styleFiles.map((file) => file.path),
        contains('$_resources/$qualifier/styles.xml'),
      );
    }
    for (final file in styleFiles) {
      final styles = RegExp(
        r'<style\s+name="(LaunchTheme|NormalTheme)"[^>]*>([\s\S]*?)</style>',
      ).allMatches(file.readAsStringSync());
      expect(styles, isNotEmpty, reason: file.path);
      for (final style in styles) {
        expect(
          style.group(2),
          contains(
            '<item name="android:windowBackground">@drawable/launch_background</item>',
          ),
          reason: '${file.path}: ${style.group(1)}',
        );
        expect(
          style.group(2),
          contains(
            '<item name="android:colorBackground">@color/privacy_background</item>',
          ),
          reason: '${file.path}: ${style.group(1)}',
        );
      }
    }
    // An obsolete API override must not silently replace the canonical cover.
    final backgrounds = Directory(_resources)
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('/launch_background.xml'));
    expect(backgrounds.map((file) => file.path), [
      '$_resources/drawable/launch_background.xml',
    ]);
    final background = _read('$_resources/drawable/launch_background.xml');
    expect(
      background,
      contains('android:drawable="@color/privacy_background"'),
    );
    expect(background, contains('android:drawable="@drawable/privacy_eye"'));
    expect(background, contains('android:gravity="center"'));
    expect(background, contains('android:width="48dp"'));
    expect(background, contains('android:height="48dp"'));
    final colors = _read('$_resources/values/privacy_colors.xml');
    final palette = StyleDefinitions.defaults().palette;
    for (final role in ['background', 'accent']) {
      final rgb = (palette[role]! & 0xffffff).toRadixString(16).padLeft(6, '0');
      expect(colors, contains('<color name="privacy_$role">#$rgb</color>'));
    }
    final eye = _read('$_resources/drawable/privacy_eye.xml');
    expect(eye, contains('<vector'));
    expect(eye, contains('@color/privacy_accent'));
    expect(eye, contains('android:pathData="M3,3 L21,21"'));
    expect(background, isNot(contains('<bitmap')));
  });

  test('Android 31 splash explicitly uses the same safe background and eye', () {
    for (final qualifier in ['values-v31', 'values-night-v31']) {
      final style = _read('$_resources/$qualifier/styles.xml');
      expect(
        style,
        contains(
          '<item name="android:windowSplashScreenBackground">@color/privacy_background</item>',
        ),
      );
      expect(
        style,
        contains(
          '<item name="android:windowSplashScreenAnimatedIcon">@drawable/privacy_splash_icon</item>',
        ),
      );
    }
    final splashIcon = _read('$_resources/drawable/privacy_splash_icon.xml');
    expect(splashIcon, contains('android:drawable="@drawable/privacy_eye"'));
    for (final edge in ['Left', 'Top', 'Right', 'Bottom']) {
      expect(splashIcon, contains('android:inset$edge="120dp"'));
    }
    expect(
      _read('$_resources/drawable/privacy_eye.xml'),
      contains('android:width="48dp"'),
    );
  });
}
