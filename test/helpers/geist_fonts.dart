import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the real Geist and Geist Mono files, so text is measured as on a phone instead of
/// with the square test glyphs. Call from `setUpAll`.
///
/// [mono] false leaves Geist Mono on the square test glyphs: textContrast
/// reads the most frequent dark pixel, and the thin 14 px mono digits
/// rasterize as gray antialias on Linux (3.14:1 for #1B1B1B ink on CI).
Future<void> loadGeistFonts({bool mono = true}) async {
  final loader = FontLoader('Geist');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    final bytes =
        File('assets/fonts/geist/Geist-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
  if (!mono) return;
  final monoLoader = FontLoader('Geist Mono');
  for (final weight in ['Regular', 'Medium']) {
    final bytes =
        File('assets/fonts/geist_mono/GeistMono-$weight.ttf').readAsBytesSync();
    monoLoader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await monoLoader.load();
}
