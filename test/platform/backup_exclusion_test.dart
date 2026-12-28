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
}
