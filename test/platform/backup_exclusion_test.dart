import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The system backup must not copy Cantaê's data off the phone (PRD §11.2,
/// quality-release QR-01..QR-03). Failure modes: the attribute removed or
/// set to "true", or moved off `<application>` onto another element.
void main() {
  test('the Android manifest turns system backup off (QR-01, QR-03)', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final application =
        RegExp(r'<application\b[^>]*>', dotAll: true).firstMatch(manifest);

    expect(application, isNotNull, reason: 'no <application> element');
    expect(
      application!.group(0),
      contains('android:allowBackup="false"'),
      reason: 'Auto Backup copies the database and library to Google Drive',
    );
  });

  // Failure modes: the exclusion helper deleted, no longer called at launch,
  // or setting the flag to false. The Swift itself compiles in the iOS CI
  // job; the effect is checked on a phone (docs/device-test-backup-exclusion).
  test('the iOS app keeps Documents out of the iCloud backup (QR-02, QR-03)',
      () {
    final delegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    final launch = RegExp(r'didFinishLaunchingWithOptions[\s\S]*?\n  \}')
        .firstMatch(delegate);

    expect(launch, isNotNull, reason: 'no didFinishLaunching in AppDelegate');
    expect(launch!.group(0), contains('excludeDocumentsFromBackup()'),
        reason: 'the exclusion must be reapplied at every launch');
    expect(delegate, contains('func excludeDocumentsFromBackup()'));
    expect(delegate, contains('.documentDirectory'));
    expect(delegate, contains('contentsOfDirectory'));
    expect(delegate, contains('for var url in [documents] + items'),
        reason: 'each item in Documents is marked, not only the folder');
    expect(delegate, contains('isExcludedFromBackup = true'));
  });
}
