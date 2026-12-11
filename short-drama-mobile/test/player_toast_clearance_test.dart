import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// D2's layout half. The companion's line is a toast that sits above the
/// scrubber, and the caption sits 96 px up from the bottom and grows with the
/// text scale. At 200% the toast is twice as tall while the gap above the
/// scrubber never moved, so the two land on each other. The clearance now
/// includes the caption band whenever a caption is on screen.
void main() {
  test('clearing the scrubber alone is not enough with a caption up', () {
    const screen = 800.0;
    const seekTop = 700.0;
    final scrubberOnly =
        playerToastBottomOffset(seekRowTop: seekTop, screenHeight: screen);
    expect(scrubberOnly, kPlayerToastGap + 100,
        reason: 'the base offset is the distance to the scrubber plus the gap');

    // 18 px caption type at 2.0, the same arithmetic the player uses.
    const captionBand = 2.0 * 18 * 2.4;
    final withCaption = playerToastBottomOffset(
        seekRowTop: seekTop,
        screenHeight: screen,
        gap: kPlayerToastGap + captionBand);
    expect(withCaption, greaterThan(scrubberOnly),
        reason: 'a caption on screen has to push the toast further up');
    expect(withCaption - scrubberOnly, closeTo(captionBand, 0.01));

    // The caption's own top edge, for the reader: 96 up from the bottom plus
    // its height. The toast's bottom edge now sits above that line.
    final captionTop = screen - 96 - 2.0 * 18 * 1.3;
    final toastBottom = screen - withCaption;
    expect(toastBottom, lessThan(captionTop),
        reason: 'the toast bottom is still inside the caption band');
  });

  test('a huge offset can never push the toast off the top', () {
    final v = playerToastBottomOffset(
        seekRowTop: 10, screenHeight: 800, gap: 5000);
    expect(v, 800, reason: 'the clamp has to hold');
  });
}
