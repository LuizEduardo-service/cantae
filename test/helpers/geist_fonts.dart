import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the real Geist files, so text is measured as on a phone instead of
/// with the square test glyphs. Call from `setUpAll`.
Future<void> loadGeistFonts() async {
  final loader = FontLoader('Geist');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes =
        File('assets/fonts/geist/Geist-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
