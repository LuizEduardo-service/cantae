import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Goldens here are compared pixel by pixel with a small per-channel
/// tolerance: Windows and Linux antialias the same edges a few levels apart
/// (1.4 % of pixels on the first CI run, QR-10), while a token change moves
/// whole shapes far beyond it. A pixel-count threshold would not do: one
/// naipe color changed is only 0.9 % of the badge sheet.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final local = goldenFileComparator as LocalFileComparator;
  goldenFileComparator =
      TolerantGoldenComparator(local.basedir.resolve('golden_test.dart'));
  await testMain();
}

class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(super.testFile);

  /// Largest difference, per RGBA channel (0-255), still read as equal.
  static const channelTolerance = 24;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final goldenBytes = Uint8List.fromList(await getGoldenBytes(golden));
    final (actual, actualWidth) = await _rgba(imageBytes);
    final (expected, expectedWidth) = await _rgba(goldenBytes);
    var beyond = 0;
    var maxDelta = 0;
    if (actualWidth == expectedWidth && actual.length == expected.length) {
      for (var i = 0; i < actual.length; i++) {
        final delta = (actual[i] - expected[i]).abs();
        if (delta > maxDelta) maxDelta = delta;
        if (delta > channelTolerance) beyond++;
      }
      // Logged so CI shows how far the platforms drift (picks the tolerance).
      debugPrint('golden ${golden.path}: largest channel difference '
          '$maxDelta, $beyond beyond $channelTolerance');
      if (beyond == 0) return true;
    }
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      goldenBytes,
    );
    final error = await generateFailureOutput(result, golden, basedir);
    throw FlutterError(
      '$error\n$beyond channel values differ by more than '
      '$channelTolerance (largest difference $maxDelta).',
    );
  }

  static Future<(Uint8List, int)> _rgba(Uint8List png) async {
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    final data = await image.toByteData();
    final width = image.width;
    image.dispose();
    codec.dispose();
    return (data!.buffer.asUint8List(), width);
  }
}
