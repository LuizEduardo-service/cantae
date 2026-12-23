/// Spacing scale from `docs/design/DESIGN_SYSTEM.md` §4. Base unit: 4 pt.
abstract final class CantaeSpacing {
  static const double space1 = 4;
  static const double space2 = 8;
  static const double space3 = 12;
  static const double space4 = 16;
  static const double space5 = 20;
  static const double space6 = 24;

  /// Smallest touch target, width and height (DESIGN_SYSTEM: 48 × 48 dp).
  static const double minTouchTarget = 48;

  /// Widest the content gets; from here on it is centered (UI_GUIDELINES §2.1).
  static const double maxContentWidth = 600;
  static const double safeTop = 52;
  static const double safeBottom = 28;

  /// A naipe option in a room: the singer's most frequent choice (SAL-06).
  static const double roomOptionHeight = 56;

  /// The primary action and "Silenciar" in a room footer (COMPONENTS.md).
  static const double roomActionHeight = 56;

  /// An icon inside a button, before its label.
  static const double buttonIcon = 20;

  /// Below this screen height a room uses its compact layout (UI_SPEC §6.10
  /// "Telas baixas").
  static const double compactScreenHeight = 700;

  /// The narrowest a `TimeCodeField` shows `00:00.0` whole at 100 % font
  /// (mono text plus padding); scale it with the system font.
  static const double timeFieldWidth = 100;
}

/// Corner radii from `docs/design/DESIGN_SYSTEM.md` §5.
abstract final class CantaeRadii {
  static const double radiusXs = 6;
  static const double radiusSegment = 9;
  static const double radiusSm = 12;
  static const double radiusMd = 14;
  static const double radiusLg = 16;
  static const double radiusXl = 20;
  static const double radiusSheet = 28;

  /// §5: "altura ÷ 2" — pill radius is relational to the control's own height,
  /// not a fixed value, so it is a function rather than a constant.
  static double radiusPill(double height) => height / 2;
}
