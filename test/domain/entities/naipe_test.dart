import 'package:cantae/domain/entities/naipe.dart';
import 'package:flutter_test/flutter_test.dart';

// Failure modes (NAI-01):
// - the new naipes shift the old enum indices, which the room protocol sends;
// - the display order is wrong or misses a standard naipe;
// - `custom` slips into the standard list.
void main() {
  test('the six standard naipes come in display order', () {
    expect(standardNaipes, [
      Naipe.soprano,
      Naipe.mezzoSoprano,
      Naipe.contralto,
      Naipe.tenor,
      Naipe.baritone,
      Naipe.bass,
    ]);
  });

  test('the old naipes keep their wire index', () {
    expect(Naipe.soprano.index, 0);
    expect(Naipe.contralto.index, 1);
    expect(Naipe.tenor.index, 2);
    expect(Naipe.bass.index, 3);
    expect(Naipe.custom.index, 4);
  });
}
