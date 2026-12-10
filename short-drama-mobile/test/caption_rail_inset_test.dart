import 'package:drama_now/presentation/drama/widgets/player/caption_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// D3, the measurable half: the caption pill has to stop short of the action
/// rail, and the rail's labels grow with the text scale. The 200% sweep frame
/// has the pill running under the "Next" label because the inset was a fixed
/// 84 px while the label was twice as wide as at 100%.
///
/// The surface is set to 360 x 800 here rather than left at the harness's
/// 800 x 600. The first version of this file asserted against 360 while the
/// layout ran at 800, so it reported a pill at 524 that was nowhere near the
/// rail, and the CI failure was the measurement, not the widget: the inset was
/// already scaling. A width in an assertion has to be the width the widget was
/// laid out in.
void main() {
  const surface = Size(360, 800);

  Future<Rect> mount(WidgetTester t, double scale, String text) async {
    t.view.physicalSize = surface;
    t.view.devicePixelRatio = 1.0;
    await t.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
            size: surface, textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Stack(children: [
            const Positioned.fill(child: ColoredBox(color: Colors.black)),
            Positioned.fill(child: CaptionOverlay(text: text, fontSize: 18)),
          ]),
        ),
      ),
    ));
    await t.pump();
    return t.getRect(find
        .ancestor(of: find.text(text), matching: find.byType(Container))
        .first);
  }

  testWidgets('the pill stops short of the action rail at every scale',
      (t) async {
    final at100 = await mount(t, 1.0, 'Stop denying it!');
    final at200 = await mount(t, 2.0, 'Stop denying it!');
    // The rail is 84 px wide at 100% and grows with the type, capped at 1.6.
    expect(at100.right, lessThanOrEqualTo(surface.width - 84 + 0.5),
        reason: 'the pill runs into the rail at 100%');
    expect(at200.right, lessThanOrEqualTo(surface.width - 84 * 1.6 + 0.5),
        reason: 'at 200% the inset has to grow with the rail, or the pill ends '
            'up under the Next label');
    expect(at200.right, lessThan(at100.right),
        reason: 'the inset did not move with the text scale');
    expect(t.takeException(), isNull);
  });

  testWidgets('a long cue wraps instead of running off the screen', (t) async {
    final rect = await mount(
        t, 2.0, 'You have no idea what he did to keep this quiet');
    expect(rect.right, lessThanOrEqualTo(surface.width - 84 * 1.6 + 0.5),
        reason: 'a wrapped cue still has to clear the rail at 200%');
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(t.takeException(), isNull);
  });
}
