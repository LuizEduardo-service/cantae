import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/cantae_spacing.dart';

/// Two footer buttons: side by side at 1:[secondFlex] while both labels
/// fit, else stacked full width with [second] below, in the thumb zone. A
/// one-word label cannot wrap, so at large font it would be cut. Put the
/// primary action in [second].
class FooterButtonPair extends MultiChildRenderObjectWidget {
  FooterButtonPair({
    super.key,
    required Widget first,
    required Widget second,
    this.secondFlex = 2,
  }) : super(children: [first, second]);

  /// The second button's share against the first's 1: 2 for secondary ·
  /// primary, 1 for two equal buttons.
  final int secondFlex;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFooterButtonPair(secondFlex);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderFooterButtonPair).secondFlex = secondFlex;
}

class _PairParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderFooterButtonPair extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PairParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PairParentData> {
  _RenderFooterButtonPair(this._secondFlex);

  static const _gap = CantaeSpacing.space2;

  int _secondFlex;
  set secondFlex(int value) {
    if (value == _secondFlex) return;
    _secondFlex = value;
    markNeedsLayout();
  }

  RenderBox get _secondary => firstChild!;
  RenderBox get _primary => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PairParentData) {
      child.parentData = _PairParentData();
    }
  }

  double _secondaryWidth(double width) => (width - _gap) / (1 + _secondFlex);

  bool _fits(double width) =>
      _secondary.getMinIntrinsicWidth(double.infinity) <=
          _secondaryWidth(width) &&
      _primary.getMinIntrinsicWidth(double.infinity) <=
          width - _gap - _secondaryWidth(width);

  /// Sizes both children for [width] with [layoutChild] and returns the
  /// pair's height and the two offsets.
  (double, Offset, Offset) _arrange(
    double width,
    Size Function(RenderBox child, BoxConstraints constraints) layoutChild,
  ) {
    if (_fits(width)) {
      final secondaryWidth = _secondaryWidth(width);
      final s = layoutChild(
          _secondary, BoxConstraints.tightFor(width: secondaryWidth));
      final p = layoutChild(_primary,
          BoxConstraints.tightFor(width: width - _gap - secondaryWidth));
      // Both at the taller one's height, so a wrapped label does not leave
      // the other button shorter.
      final height = math.max(s.height, p.height);
      if (s.height != p.height) {
        layoutChild(_secondary,
            BoxConstraints.tightFor(width: secondaryWidth, height: height));
        layoutChild(
            _primary,
            BoxConstraints.tightFor(
                width: width - _gap - secondaryWidth, height: height));
      }
      return (height, Offset.zero, Offset(secondaryWidth + _gap, 0));
    }
    final full = BoxConstraints.tightFor(width: width);
    final s = layoutChild(_secondary, full);
    final p = layoutChild(_primary, full);
    return (
      s.height + _gap + p.height,
      Offset.zero,
      Offset(0, s.height + _gap)
    );
  }

  static Size _layout(RenderBox child, BoxConstraints constraints) {
    child.layout(constraints, parentUsesSize: true);
    return child.size;
  }

  static Size _dry(RenderBox child, BoxConstraints constraints) =>
      child.getDryLayout(constraints);

  @override
  void performLayout() {
    assert(constraints.hasBoundedWidth,
        'FooterButtonPair needs a width'); // l10n-ignore
    final width = constraints.maxWidth;
    final (height, secondaryAt, primaryAt) = _arrange(width, _layout);
    (_secondary.parentData! as _PairParentData).offset = secondaryAt;
    (_primary.parentData! as _PairParentData).offset = primaryAt;
    size = constraints.constrain(Size(width, height));
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final width = constraints.maxWidth;
    return constraints.constrain(Size(width, _arrange(width, _dry).$1));
  }

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
        _secondary.getMinIntrinsicWidth(height),
        _primary.getMinIntrinsicWidth(height),
      );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _secondary.getMaxIntrinsicWidth(height) +
      _gap +
      _primary.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) => _arrange(
      width,
      (child, c) =>
          Size(c.maxWidth, child.getMinIntrinsicHeight(c.maxWidth))).$1;

  @override
  double computeMaxIntrinsicHeight(double width) => _arrange(
      width,
      (child, c) =>
          Size(c.maxWidth, child.getMaxIntrinsicHeight(c.maxWidth))).$1;

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
