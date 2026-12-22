/// A vocal part. New values go at the end: the room protocol sends
/// `index` (NAI-17), so the order here is not the display order.
enum Naipe {
  soprano,
  contralto,
  tenor,
  bass,
  custom,
  mezzoSoprano,
  baritone,
}

/// The standard naipes in display order (NAI-01).
const standardNaipes = [
  Naipe.soprano,
  Naipe.mezzoSoprano,
  Naipe.contralto,
  Naipe.tenor,
  Naipe.baritone,
  Naipe.bass,
];
