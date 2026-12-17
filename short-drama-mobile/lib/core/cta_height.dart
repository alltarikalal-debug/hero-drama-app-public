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
  // Two lines by default: a CTA label that needs a third line is a copy
  // problem. A caller whose label is built from data (an opponent name, a
  // price) passes null so the measurement is the label's real height rather
  // than a cap the widget below does not share.
  int? maxLines = 2,
}) {
  final width = availableWidth > 0
      ? availableWidth
      : MediaQuery.sizeOf(context).width - horizontalPadding;
  final painter = TextPainter(
    text: TextSpan(text: label, style: style),
    textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: maxLines,
  )..layout(maxWidth: width);
  // The label's line box is not what it paints. A font whose ascent and
  // descent run past the line height - Cinzel on the arena CTA, 73.9 dp of ink
  // in a 68 dp box - hangs out of a height derived from painter.height, and
  // the fix for that is not more padding: padding is a guess that happens to
  // cover the overhang at one size. The glyph boxes are where the text really
  // is, so the height is built from them.
  var painted = painter.height;
  final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: label.length));
  if (boxes.isNotEmpty) {
    var r = boxes.first.toRect();
    for (final b in boxes.skip(1)) {
      r = r.expandToInclude(b.toRect());
    }
    painted = math.max(painted, r.bottom) - math.min(0.0, r.top);
  }
  final content = math.max(painted, iconHeight);
  return math.max(fraction, content + verticalPadding);
}

/// The largest label size at which every word of [labels] fits [availableWidth]
/// on one line, so a button label wraps between words instead of breaking one
/// in half.
///
/// The consent row was the case: at 320/200% "Deny Non-Essential" was painted
/// as "Deny Non-Essen / tial" and "Accept All" as "Acce / pt All", because a
/// word wider than the button's content box has nowhere to go. Wrapping cannot
/// fix a single word; only a size that lets the word fit can. Floored, because
/// below the floor a label stops being readable and the honest answer is a
/// shorter label or a stacked layout, which is a product decision.
double ctaLabelSize({
  required BuildContext context,
  required List<String> labels,
  required TextStyle style,
  required double availableWidth,
  double floor = 9,
}) {
  final scaler = MediaQuery.textScalerOf(context);
  final base = style.fontSize ?? 14;
  var size = base;
  while (size > floor) {
    var widest = 0.0;
    for (final label in labels) {
      for (final word in label.split(' ')) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style.copyWith(fontSize: size)),
          textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        if (painter.width > widest) widest = painter.width;
        painter.dispose();
      }
    }
    if (widest <= availableWidth) return size;
    size -= 0.5;
  }
  return floor;
}
