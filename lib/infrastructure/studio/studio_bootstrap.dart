import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

bool _licenseAdded = false;

/// Studio work at app start: deletes `<temp>/studio/`, where an extraction
/// the app was closed in the middle of left its files (STU-60), and adds the
/// FFmpegKit LGPL notice to the licenses page (AD-023).
///
/// Never throws: a folder that cannot be deleted now is tried again on the
/// next start.
Future<void> bootstrapStudio({
  Future<Directory> Function() tempDir = getTemporaryDirectory,
}) async {
  if (!_licenseAdded) {
    _licenseAdded = true;
    LicenseRegistry.addLicense(() => Stream.value(
          const LicenseEntryWithLineBreaks(
            ['ffmpeg_kit_flutter_new_audio'],
            'FFmpegKit Audio (ffmpeg_kit_flutter_new_audio) is used under the '
            'GNU Lesser General Public License, version 3 (LGPL-3.0), '
            'and is linked dynamically. Source: '
            'https://github.com/sk3llo/ffmpeg_kit_flutter',
          ),
        ));
  }
  try {
    final studio = Directory(p.join((await tempDir()).path, 'studio'));
    if (await studio.exists()) await studio.delete(recursive: true);
  } catch (_) {
    // Left for the next start.
  }
}
