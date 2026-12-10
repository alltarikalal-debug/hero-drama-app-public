import 'package:flutter/material.dart';

/// The most a piece of chrome grows at large text sizes.
///
/// Main's rule, in his words: no Latin word breaks mid-word anywhere in the app;
/// where a box cannot fit the word at the current scale, chrome caps the scale
/// and content ellipsizes. A bar title has one line to live in and the back
/// control, the chips and the icons around it do not shrink, so at 200% the only
/// thing that can give is the type itself.
const double kChromeMaxTextScale = 1.3;

/// One line of chrome text: scale capped, ellipsised, never wrapped.
///
/// At 200% the player's title grew until it filled the bar and pushed into the
/// controls beside it. Capping it here means the title stays the same size as
/// the episode line under it, and the part that does not fit ends in an ellipsis
/// instead of running under the next control.
class ChromeTitle extends StatelessWidget {
  const ChromeTitle(
    this.text, {
    super.key,
    this.style,
    this.maxLines = 1,
    this.textDirection,
  });

  final String text;
  final TextStyle? style;
  final int maxLines;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: kChromeMaxTextScale,
      child: Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        textDirection: textDirection,
        style: style,
      ),
    );
  }
}
