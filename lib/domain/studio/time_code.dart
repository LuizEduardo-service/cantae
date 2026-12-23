import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/core/result.dart';

/// `mm:ss.s` ↔ milliseconds (STU-12, STU-21).
abstract final class TimeCode {
  static final _pattern = RegExp(r'^(\d{1,2}):([0-5]\d)\.(\d)$');

  /// `time.format` when [text] is not `m:ss.s` or `mm:ss.s` (TCF-13).
  static Result<int, ValidationFailure> parse(String text) {
    final match = _pattern.firstMatch(text);
    if (match == null) {
      return Result.failure(ValidationFailure(code: 'time.format'));
    }
    final minutes = int.parse(match[1]!);
    final seconds = int.parse(match[2]!);
    final tenths = int.parse(match[3]!);
    return Result.success(minutes * 60000 + seconds * 1000 + tenths * 100);
  }

  /// One decimal, rounded down to 100 ms.
  static String format(int ms) {
    final minutes = (ms ~/ 60000).toString().padLeft(2, '0');
    final seconds = (ms % 60000 ~/ 1000).toString().padLeft(2, '0');
    return '$minutes:$seconds.${ms % 1000 ~/ 100}';
  }
}
