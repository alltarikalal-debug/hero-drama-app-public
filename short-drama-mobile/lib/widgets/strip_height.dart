import 'package:flutter/material.dart';

/// Height a horizontal strip of labels needs at the user's text scale.
///
/// One helper for the whole class of defect: a strip whose height is fixed at
/// a design value clips its labels as soon as the text scale grows. The four
/// places it was measured in - the search sort chips (4.2.h), the genre
/// results sort chips (4.6.h) and the caption size chips - all had the same
/// shape: a fixed height around a label that grows.
///
/// The result is never less than [design], so the 100% layout does not move,
/// and it follows the scale instead of clipping the ink. A strip is
/// horizontally scrollable by construction, so the width is never the
/// constraint here: the label gets one line and the height is what has to grow.
double stripHeightFor({
  required BuildContext context,
  required double design,
  required TextStyle labelStyle,
  int lines = 1,
  double verticalPadding = 16,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  final fontSize = scaler.scale(labelStyle.fontSize ?? 14);
  // 1.35 is the line box a chip's label uses; the padding is the chip's own
  // vertical padding plus its border. Both are floors, not guesses: if either
  // is wrong the label clips again, which is what the acceptance test checks.
  final needed = fontSize * 1.35 * lines + verticalPadding;
  return needed > design ? needed : design;
}
