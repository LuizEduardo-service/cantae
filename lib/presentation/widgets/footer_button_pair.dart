import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../theme/cantae_spacing.dart';

/// A footer's secondary and primary buttons: side by side at 1:2 while both
/// labels fit, else stacked full width with the primary below, in the thumb
/// zone. A one-word label cannot wrap, so at large font it would be cut.
class FooterButtonPair extends MultiChildRenderObjectWidget {
  FooterButtonPair({
    super.key,
    required Widget secondary,
    required Widget primary,
  }) : super(children: [secondary, primary]);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFooterButtonPair();
}

class _PairParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderFooterButtonPair extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PairParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PairParentData> {
  static const _gap = CantaeSpacing.space2;

  RenderBox get _secondary => firstChild!;
  RenderBox get _primary => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PairParentData) {
      child.parentData = _PairParentData();
    }
  }

  double _secondaryWidth(double width) => (width - _gap) / 3;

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
      final height = math.max(s.height, p.height);
      return (
        height,
        Offset(0, (height - s.height) / 2),
        Offset(secondaryWidth + _gap, (height - p.height) / 2),
      );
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
