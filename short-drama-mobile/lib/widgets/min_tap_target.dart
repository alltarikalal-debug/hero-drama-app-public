import 'package:flutter/material.dart';

/// Grows a control's tap area to at least [minSize] on both axes without
/// growing what it draws.
///
/// The visual stays at its own size, centred (or placed by [alignment]) in a
/// box that is at least [minSize]. The gesture handler has to sit *outside*
/// this widget for the extra area to receive the tap: a hit test never leaves
/// the box that owns it, so a control that only draws 24 dp cannot be tapped
/// outside 24 dp unless its layout box is bigger.
///
/// The cost is real and has to be measured, not assumed: the box takes
/// [minSize] in the parent's layout, so a row of these takes [minSize] per
/// control. Where that cannot be paid, the call site keeps the smaller box and
/// the shortfall is reported rather than hidden.
class MinTapTarget extends StatelessWidget {
  const MinTapTarget({
    super.key,
    required this.child,
    this.minSize = kMinInteractiveDimension,
    this.alignment = Alignment.center,
  });

  final Widget child;
  final double minSize;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: minSize, minHeight: minSize),
      // widthFactor/heightFactor 1: the Align takes its child's size, then the
      // incoming minimums raise it to minSize, and the child is placed by
      // [alignment] inside that. Without the factors the Align would expand to
      // the parent's maximum, which is not what a header row wants.
      child: Align(
        alignment: alignment,
        widthFactor: 1,
        heightFactor: 1,
        child: child,
      ),
    );
  }
}
