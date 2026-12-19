import 'package:flutter/material.dart';

/// An AppBar title at the text scale the user actually set.
///
/// Flutter clamps a bar's title: AppBar wraps it in
/// `MediaQuery.withClampedTextScaling(maxScaleFactor: _kMaxTitleTextScaleFactor)`
/// (app_bar.dart:1095-1096, and :2299-2300 for the SliverAppBar path) and that
/// constant is 1.34. Every title in this app therefore laid out at 1.34x while
/// the setting was 2.0x and the body on the same screen was at 2.0x - measured
/// on all ten screens that carry a bar, 40 of 40 cells (design lane,
/// appbar-titles-200). The framework's own comment at :1091 says the way out is
/// to give the title a MediaQuery with a different TextScaler, which is what
/// this does: it reads the scale in force where the screen builds, above the
/// bar, and re-asserts it inside.
///
/// It is a function rather than a widget on purpose. A widget's build runs
/// inside the bar, where MediaQuery.textScalerOf already answers 1.34, so it
/// could not recover the real value. The call site's context still can.
Widget appBarTitle(BuildContext context, Widget title, {double minWidth = 0}) {
  final scaler = MediaQuery.textScalerOf(context);
  final media = MediaQuery.of(context);
  return MediaQuery(
    data: media.copyWith(textScaler: scaler),
    // The bar's own default gives a title one line and an ellipsis. With the
    // real scale in force a long title needs two, and appBarTitleHeight below
    // already reserves the room for them: at 320 and 2.0x "Arena - Social"
    // needs 309.1 px of a 240 px row, "Purchase History" 297.1 of 232, and
    // "Recap - Gallery" 288.8 of 288. Wrapping is what makes the reserved
    // height useful; without it the second line is simply cut.
    //
    // Both branches of the old version went through here, so this is one path:
    // the early return for "already unclamped" skipped the wrapper and left
    // every title on one ellipsised line while the bar grew around it.
    // A floor the actions cannot take. The notifications bar had a text action
    // in it and the two-character title 通知 broke to 通 above 知, and English
    // "Notifications" rendered N above o - one character per line, below the
    // visible bar. That is not a title that wrapped; it is a title with almost
    // no width. An action of any length can take the bar, so the guard belongs
    // in the bar title itself rather than in the one screen that hit it.
    child: ConstrainedBox(
      constraints: BoxConstraints(minWidth: minWidth),
      child: DefaultTextStyle.merge(
        softWrap: true,
        maxLines: 2,
        overflow: TextOverflow.visible,
        child: title,
      ),
    ),
  );
}

/// The size a bar title in the display face paints at.
///
/// Above 1.5 the display face's width is what decides whether a long title
/// still takes two lines inside the bar at 320. Instrument Serif is wider than
/// the face it replaced, and a title that needs a third line is cut, because
/// the bar reserves two - and a three-line bar on a 320 screen eats the screen.
/// So the title sizes down instead: two lines stays the requirement.
double appBarTitleSize(BuildContext context, double base) {
  final scale = MediaQuery.textScalerOf(context).scale(1.0);
  return scale > 1.5 ? base * 0.85 : base;
}

/// The bar height that holds a title at the scale the user set.
///
/// The clamp existed to stop a bar title overflowing a fixed 56 dp bar. With
/// the real scale re-asserted the title needs the room, so the bar grows with
/// it: at 2.0x the title is two 20 dp lines, and 56 x scale + 16 holds both
/// without cutting the second one. Below 1.5x nothing changes.
double? appBarTitleHeight(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1.0);
  return scale > 1.5 ? 56.0 * scale + 16.0 : null;
}
