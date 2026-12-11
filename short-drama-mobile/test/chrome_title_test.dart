import 'package:drama_now/widgets/chrome_title.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Chrome caps its scale, content ellipsises. The player's title at 200% grew
/// until it filled the bar, so this pins the two things that make the bar
/// survivable: the type stops growing at the cap, and the line ends in an
/// ellipsis instead of running under the controls beside it.
void main() {
  const long = "I Returned with the Wolf King's Twins";

  Future<RenderParagraph> mount(WidgetTester t, Widget child, double scale) async {
    await t.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
            size: const Size(360, 800), textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: Center(
            child: SizedBox(width: 160, child: child),
          ),
        ),
      ),
    ));
    await t.pump();
    return t.renderObject<RenderParagraph>(find.byType(RichText).first);
  }

  testWidgets('the title stops growing at the cap', (t) async {
    final at200 = await mount(
        t,
        const ChromeTitle(long,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        2.0);
    final atCap = await mount(
        t,
        const ChromeTitle(long,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        kChromeMaxTextScale);
    final uncapped = await mount(
        t,
        const Text(long,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        2.0);
    expect(at200.size.height, atCap.size.height,
        reason: 'at 200% the chrome title must render at the capped scale, '
            'not at 200%');
    expect(at200.size.height, lessThan(uncapped.size.height),
        reason: 'the cap did nothing: the title grew as far as a bare Text');
  });

  testWidgets('one line at every scale, and the overflow is an ellipsis',
      (t) async {
    for (final scale in [1.0, 1.5, 2.0]) {
      final one = await mount(t, const ChromeTitle('I'),
          1.0);
      final many = await mount(t, const ChromeTitle(long), scale);
      expect(many.size.height, closeTo(one.size.height, 0.5),
          reason: 'the title wrapped to more than one line at ${scale}x');
      expect(many.didExceedMaxLines, isTrue,
          reason: 'a 160 px bar cannot hold this title at ${scale}x, so it '
              'has to end in an ellipsis');
    }
  });
}
