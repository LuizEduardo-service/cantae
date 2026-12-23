// Failure modes (written before the code, CLAUDE.md rule 3):
// parse (STU-12, STU-17)
// 1. A malformed text accepted (empty, `5:3` without padding, seconds 60+,
//    two decimals, letters, a minus sign, spaces): the handle would move to a
//    time the person did not type, instead of "Tempo inválido.".
// 2. A valid text converted to the wrong ms (tenths read as hundredths, or
//    minutes not multiplied by 60 000).
// 3. A failure without the `time.format` code: the UI could not map it.
// format (STU-03, STU-21)
// 4. Not zero-padded to `mm:ss.s`, or rounding up (1 999 ms shown as
//    `00:02.0`) so the shown time is later than the real one.
// 5. format and parse not round-tripping on a tenth-aligned value.

import 'package:cantae/domain/core/failures.dart';
import 'package:cantae/domain/studio/time_code.dart';
import 'package:flutter_test/flutter_test.dart';

int? _ms(String text) =>
    TimeCode.parse(text).when(success: (ms) => ms, failure: (_) => null);

String? _code(String text) => TimeCode.parse(text)
    .when(success: (_) => null, failure: (ValidationFailure f) => f.code);

void main() {
  group('TimeCode.parse', () {
    test('05:23.5 is 323 500 ms', () => expect(_ms('05:23.5'), 323500));
    test('00:00.0 is 0 ms', () => expect(_ms('00:00.0'), 0));
    test('60:00.0 is 3 600 000 ms', () => expect(_ms('60:00.0'), 3600000));
    // TCF-13: one or two minute digits.
    test('1:05.4 is 65 400 ms', () => expect(_ms('1:05.4'), 65400));
    test('01:05.4 is 65 400 ms', () => expect(_ms('01:05.4'), 65400));

    for (final text in [
      '',
      '5:3',
      '05:60.0',
      '05:23.55',
      'ab:cd.e',
      '-05:23.5',
      ' 05:23.5',
      '05:23.5 ',
      '05: 23.5',
      '00:60.0',
      '5:00',
      '123:00.0',
    ]) {
      test('"$text" fails with time.format', () {
        expect(_code(text), 'time.format');
      });
    }
  });

  group('TimeCode.format', () {
    test('323 500 ms is 05:23.5', () {
      expect(TimeCode.format(323500), '05:23.5');
    });
    test('1 200 000 ms is 20:00.0', () {
      expect(TimeCode.format(1200000), '20:00.0');
    });
    test('0 ms is 00:00.0', () => expect(TimeCode.format(0), '00:00.0'));
    test('1 999 ms rounds down to 00:01.9', () {
      expect(TimeCode.format(1999), '00:01.9');
    });
    test('format and parse round-trip', () {
      expect(_ms(TimeCode.format(323500)), 323500);
    });
  });
}
