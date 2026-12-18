// The one placement rule both overlays go through: an overlay may only occupy
// a rect that clears every registered zone and the chrome.
import 'package:drama_now/widgets/bubble_keepout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget zone(Rect rect) => BubbleKeepOutZone(
      child: SizedBox.fromSize(size: rect.size),
    );

void main() {
  setUp(BubbleKeepOut.clear);

  test('a rect in empty space clears', () {
    expect(BubbleKeepOut.clears(const Rect.fromLTWH(10, 10, 40, 20)), isTrue);
  });

  testWidgets('a rect over a registered zone does not clear', (t) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Align(alignment: Alignment.topLeft, child: zone(const Rect.fromLTWH(0, 0, 100, 50))),
    ));
    await t.pump();
    final z = BubbleKeepOut.zones.single;
    expect(BubbleKeepOut.clears(z.deflate(1)), isFalse);
    expect(BubbleKeepOut.clears(z.shift(const Offset(0, 200))), isTrue);
  });

  testWidgets('chrome is never a valid place for an overlay', (t) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: ChromeKeepOut(child: SizedBox.fromSize(size: const Size(200, 60))),
      ),
    ));
    await t.pump();
    final bar = BubbleKeepOut.chrome.single;
    // No pad: chrome is exact, so a peek standing just above the bar still
    // counts as clear.
    expect(BubbleKeepOut.clears(bar.deflate(1)), isFalse);
    expect(
        BubbleKeepOut.clears(bar.shift(Offset(0, -bar.height - 6))),
        isTrue);
  });
}
