import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('native snapshot protection remains bound to active lifecycle', () {
    final android = File(
      'android/app/src/main/kotlin/hu/elizerpist/hajnal/MainActivity.kt',
    ).readAsStringSync();
    expect(android, contains('setRecentsScreenshotEnabled(false)'));
    expect(android, contains('FLAG_SECURE'));
    expect(android, contains('if (privacyResumed)'));
    final scene = File('ios/Runner/SceneDelegate.swift').readAsStringSync();
    expect(scene, contains('sceneWillResignActive'));
    expect(scene, contains('windowScene.windows'));
    expect(scene, contains('eye.slash'));
    expect(scene, contains('cover.backgroundColor = Self.privacyBackground'));
    expect(scene, contains('icon.tintColor = Self.privacyAccent'));
    final delegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(delegate, contains('scene.activationState == .foregroundActive'));
    expect(delegate, contains('SceneDelegate.setPrivacyColors'));
    final adapter = File(
      'lib/core/platform/lock_guard.dart',
    ).readAsStringSync();
    expect(adapter, contains("'privacyColors'"));
  });
}
