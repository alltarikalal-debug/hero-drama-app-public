import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Height floor for a call-to-action button whose height was written as a
/// fraction of screen height (`N.h` from Sizer) while its label is fixed
/// pixels.
///
/// Items 133/134/135: on a 320x568 screen `6.2.h` is 35 px and `7.h` is 40 px,
/// but the content inside (a 16 px label with its line height, or a 22 px
/// chevron) plus the button's own vertical padding does not fit, so the label
/// and the chevron were sliced by the button's edge on the first screen every
/// new viewer sees.
///
/// The fix keeps the design's proportion as a *minimum* and lets the label
/// decide when it needs more: the returned value is
/// `max(fraction, labelHeight + verticalPadding)`. The label is measured with
/// the same style, text scaler and width the button will give it, so a long
/// translation or a large accessibility text size raises the button instead of
/// being clipped.
double ctaMinHeight(
  BuildContext context, {
  required double fraction,
  required String label,
  required TextStyle style,
  double iconHeight = 0,
  double availableWidth = 0,
  double horizontalPadding = 0,
  // The button's own vertical padding in this app is 24 (12 above and below
  // the label: Material 3's default padding for these styles), so the floor
  // has to leave that much plus a little air. A smaller number here would
  // hand the label a content box shorter than the label and clip it again.
  double verticalPadding = 28,
}) {
  final width = availableWidth > 0
      ? availableWidth
      : MediaQuery.sizeOf(context).width - horizontalPadding;
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 2,
  )..layout(maxWidth: width);
  final content = math.max(painter.height, iconHeight);
  return math.max(fraction, content + verticalPadding);
}
