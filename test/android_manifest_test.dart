import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // Debug and profile builds get INTERNET from their own manifests, so only
  // the release APK breaks when the main manifest leaves it out. Releases
  // 1.0.1 to 1.0.4 shipped that way and couldn't reach any server.
  test('release builds may use the network', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:name="android.permission.INTERNET"'));
  });
}
